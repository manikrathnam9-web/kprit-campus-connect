from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.session import get_db
from app.models.announcement import Announcement, SavedAnnouncement
from app.models.notification import Notification
from app.models.user import User, UserRole
from app.schemas.announcement import (
    AnnouncementCreate,
    AnnouncementModerateRequest,
    AnnouncementResponse,
    AnnouncementUpdate,
)
from app.services.audit_service import record_audit_log

router = APIRouter(prefix="/announcements", tags=["Announcements"])


def _serialize_announcement(db: Session, ann: Announcement, user: User) -> AnnouncementResponse:
    is_saved = (
        db.query(SavedAnnouncement)
        .filter(SavedAnnouncement.announcement_id == ann.id, SavedAnnouncement.user_id == user.id)
        .first()
        is not None
    )
    return AnnouncementResponse(
        id=ann.id,
        title=ann.title,
        content=ann.content,
        topic=ann.topic,
        priority=ann.priority,
        issuer_name=ann.issuer_name,
        attachment_url=ann.attachment_url,
        moderation_status=ann.moderation_status,
        moderation_note=ann.moderation_note,
        is_pinned=ann.is_pinned,
        author_id=ann.author_id,
        is_saved=is_saved,
        published_at=ann.published_at,
        created_at=ann.created_at,
    )


@router.get("", response_model=list[AnnouncementResponse])
def list_announcements(
    topic: Optional[str] = Query(default=None),
    priority: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    saved_only: bool = Query(default=False),
    moderation_status: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Announcement)

    # Students only see approved announcements; Faculty see approved + own; Admin sees all/filtered
    if current_user.role == UserRole.STUDENT.value:
        q = q.filter(Announcement.moderation_status == "approved")
    elif current_user.role == UserRole.FACULTY.value:
        if moderation_status:
            q = q.filter(Announcement.moderation_status == moderation_status, Announcement.author_id == current_user.id)
        else:
            q = q.filter(
                or_(
                    Announcement.moderation_status == "approved",
                    Announcement.author_id == current_user.id,
                )
            )
    else:
        if moderation_status:
            q = q.filter(Announcement.moderation_status == moderation_status)

    if topic and topic.lower() != "all":
        q = q.filter(Announcement.topic.ilike(topic.strip()))
    if priority and priority.lower() != "all":
        q = q.filter(Announcement.priority.ilike(priority.strip()))

    if search and search.strip():
        term = f"%{search.strip()}%"
        q = q.filter(
            or_(
                Announcement.title.ilike(term),
                Announcement.content.ilike(term),
                Announcement.issuer_name.ilike(term),
                Announcement.topic.ilike(term),
            )
        )

    if saved_only:
        saved_ids = [
            s.announcement_id
            for s in db.query(SavedAnnouncement).filter(SavedAnnouncement.user_id == current_user.id).all()
        ]
        if not saved_ids:
            return []
        q = q.filter(Announcement.id.in_(saved_ids))

    items = q.order_by(Announcement.is_pinned.desc(), Announcement.published_at.desc()).all()
    return [_serialize_announcement(db, item, current_user) for item in items]


@router.post("", response_model=AnnouncementResponse, status_code=status.HTTP_201_CREATED)
def create_announcement(
    payload: AnnouncementCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ann = Announcement(
        **payload.model_dump(),
        moderation_status="approved",
        author_id=current_user.id,
    )
    db.add(ann)
    db.flush()

    # Notify active students of urgent/important notices
    if ann.priority in {"urgent", "important"}:
        student_ids = [
            u.id for u in db.query(User.id).filter(User.is_active.is_(True), User.role == UserRole.STUDENT.value).all()
        ]
        for uid in student_ids:
            db.add(
                Notification(
                    user_id=uid,
                    title=f"{ann.priority.capitalize()} Notice: {ann.title[:80]}",
                    body=ann.content[:180],
                    category="announcement",
                    priority=ann.priority if ann.priority == "urgent" else "important",
                    reference_type="announcement",
                    reference_id=ann.id,
                )
            )

    record_audit_log(
        db,
        action="ANNOUNCEMENT_PUBLISHED",
        target_type="announcement",
        target_id=ann.id,
        actor=current_user,
        details={"title": ann.title, "priority": ann.priority},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(ann)
    return _serialize_announcement(db, ann, current_user)


@router.patch("/{announcement_id}", response_model=AnnouncementResponse)
def update_announcement(
    announcement_id: str,
    payload: AnnouncementUpdate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ann = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not ann:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found.")
    if current_user.role == UserRole.FACULTY.value and ann.author_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Faculty can only edit their own announcements.")

    for field, val in payload.model_dump(exclude_unset=True).items():
        setattr(ann, field, val)
    record_audit_log(
        db,
        action="ANNOUNCEMENT_UPDATED",
        target_type="announcement",
        target_id=ann.id,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(ann)
    return _serialize_announcement(db, ann, current_user)


@router.post("/{announcement_id}/moderate", response_model=AnnouncementResponse)
def moderate_announcement(
    announcement_id: str,
    payload: AnnouncementModerateRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ann = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not ann:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found.")

    ann.moderation_status = payload.moderation_status
    ann.moderation_note = payload.moderation_note
    ann.moderated_by_id = current_user.id

    record_audit_log(
        db,
        action="ANNOUNCEMENT_MODERATED",
        target_type="announcement",
        target_id=ann.id,
        actor=current_user,
        details={"status": payload.moderation_status, "note": payload.moderation_note},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(ann)
    return _serialize_announcement(db, ann, current_user)


@router.delete("/{announcement_id}")
def delete_announcement(
    announcement_id: str,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ann = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not ann:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found.")
    if current_user.role == UserRole.FACULTY.value and ann.author_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Faculty can only delete their own announcements.")

    record_audit_log(
        db,
        action="ANNOUNCEMENT_DELETED",
        target_type="announcement",
        target_id=ann.id,
        actor=current_user,
        details={"title": ann.title},
        ip_address=get_client_ip(request),
    )
    db.delete(ann)
    db.commit()
    return {"message": "Announcement deleted."}


@router.post("/{announcement_id}/save")
def toggle_save_announcement(
    announcement_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    ann = db.query(Announcement).filter(Announcement.id == announcement_id).first()
    if not ann:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Announcement not found.")
    existing = (
        db.query(SavedAnnouncement)
        .filter(
            SavedAnnouncement.announcement_id == announcement_id,
            SavedAnnouncement.user_id == current_user.id,
        )
        .first()
    )
    if existing:
        db.delete(existing)
        db.commit()
        return {"saved": False, "message": "Removed from saved notices."}
    db.add(SavedAnnouncement(announcement_id=announcement_id, user_id=current_user.id))
    db.commit()
    return {"saved": True, "message": "Saved to your notices."}
