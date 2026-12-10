from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.session import get_db
from app.models.notification import Notification
from app.models.user import User, UserRole
from app.schemas.notification import (
    NotificationBroadcastRequest,
    NotificationListResponse,
    NotificationResponse,
)
from app.services.audit_service import record_audit_log
from app.services.fcm_service import fcm_service

router = APIRouter(prefix="/notifications", tags=["Notifications"])


@router.get("", response_model=NotificationListResponse)
def list_notifications(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    items = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id)
        .order_by(Notification.created_at.desc())
        .limit(100)
        .all()
    )
    unread_count = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id, Notification.is_read.is_(False))
        .count()
    )
    return NotificationListResponse(
        items=[NotificationResponse.model_validate(i) for i in items],
        unread_count=unread_count,
    )


@router.post("/{notification_id}/read", response_model=NotificationResponse)
def mark_notification_read(
    notification_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    notif = (
        db.query(Notification)
        .filter(Notification.id == notification_id, Notification.user_id == current_user.id)
        .first()
    )
    if not notif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found.")
    notif.is_read = True
    db.commit()
    db.refresh(notif)
    return notif


@router.post("/read-all")
def mark_all_notifications_read(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    updated = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id, Notification.is_read.is_(False))
        .update({"is_read": True})
    )
    db.commit()
    return {"marked_read": updated}


@router.post("/broadcast")
def broadcast_notification(
    payload: NotificationBroadcastRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value, UserRole.FACULTY.value)),
    db: Session = Depends(get_db),
):
    q = db.query(User).filter(User.is_active.is_(True))
    if payload.target_role:
        q = q.filter(User.role == payload.target_role)
    if payload.target_department:
        q = q.filter(User.department == payload.target_department)
    recipients = q.all()

    for user in recipients:
        db.add(
            Notification(
                user_id=user.id,
                title=payload.title,
                body=payload.body,
                category=payload.category,
                priority=payload.priority,
            )
        )

    push_result = {"sent": 0, "configured": False}
    if payload.send_push:
        push_result = fcm_service.send_push_to_users(
            db,
            [u.id for u in recipients],
            title=payload.title,
            body=payload.body,
            data={"category": payload.category, "priority": payload.priority},
        )

    record_audit_log(
        db,
        action="NOTIFICATION_BROADCAST",
        target_type="notification",
        actor=current_user,
        details={
            "recipient_count": len(recipients),
            "target_role": payload.target_role,
            "target_department": payload.target_department,
            "push_result": push_result,
        },
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {
        "recipients": len(recipients),
        "push": push_result,
        "message": f"Notification dispatched to {len(recipients)} user(s).",
    }
