from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, require_roles
from app.core.security import hash_password
from app.db.base import utcnow
from app.db.session import get_db
from app.models.announcement import Announcement
from app.models.audit import AuditLog, SystemSetting
from app.models.club import Club
from app.models.event import Event, EventRegistration
from app.models.notification import NotificationPreference
from app.models.roster import InstitutionalRosterEntry
from app.models.submission import StudentSubmission
from app.models.user import RefreshToken, User, UserRole
from app.schemas.admin import (
    AdminCreateStaffRequest,
    AdminRoleUpdateRequest,
    AdminUserStatusRequest,
    AuditLogResponse,
    DashboardStatsResponse,
    RosterBulkImportRequest,
    RosterEntryCreate,
    RosterEntryResponse,
    SystemSettingResponse,
    SystemSettingUpdate,
)
from app.schemas.auth import AuthUserSummary
from app.services.audit_service import record_audit_log
from app.services.email_service import email_service
from app.services.fcm_service import fcm_service
from app.services.roster_service import roster_service

router = APIRouter(prefix="/admin", tags=["Admin Console"])


@router.get("/dashboard", response_model=DashboardStatsResponse)
def admin_dashboard_stats(
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    return DashboardStatsResponse(
        total_users=db.query(User).count(),
        total_students=db.query(User).filter(User.role == UserRole.STUDENT.value).count(),
        total_faculty=db.query(User).filter(User.role == UserRole.FACULTY.value).count(),
        total_events=db.query(Event).count(),
        total_registrations=db.query(EventRegistration).filter(EventRegistration.status == "confirmed").count(),
        pending_announcements=db.query(Announcement).filter(Announcement.moderation_status == "pending").count(),
        pending_submissions=db.query(StudentSubmission).filter(StudentSubmission.status == "pending").count(),
        total_clubs=db.query(Club).filter(Club.is_active.is_(True)).count(),
    )


@router.get("/integrations-status")
def system_integrations_status(
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    return {
        "roster": roster_service.integration_status(db),
        "email": email_service.integration_status(),
        "fcm": fcm_service.integration_status(),
    }


@router.get("/users", response_model=list[AuthUserSummary])
def list_users(
    role: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    q = db.query(User)
    if role and role.lower() != "all":
        q = q.filter(User.role == role.lower())
    if search and search.strip():
        term = f"%{search.strip()}%"
        q = q.filter(
            User.full_name.ilike(term)
            | User.email.ilike(term)
            | User.student_id.ilike(term)
            | User.employee_id.ilike(term)
        )
    return q.order_by(User.created_at.desc()).all()


@router.post("/users/staff", response_model=AuthUserSummary, status_code=status.HTTP_201_CREATED)
def create_faculty_or_admin(
    payload: AdminCreateStaffRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    email = str(payload.email).strip().lower()
    emp_id = payload.employee_id.strip().upper()
    if db.query(User).filter(User.email == email).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already registered.")
    if db.query(User).filter(User.employee_id == emp_id).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Employee ID already registered.")

    staff = User(
        email=email,
        full_name=payload.full_name.strip(),
        employee_id=emp_id,
        department=payload.department.strip(),
        role=payload.role,
        password_hash=hash_password(payload.password),
        is_active=True,
        is_email_verified=True,
        is_student_id_verified=True,
    )
    db.add(staff)
    db.flush()
    db.add(NotificationPreference(user_id=staff.id))
    record_audit_log(
        db,
        action="STAFF_ACCOUNT_CREATED",
        target_type="user",
        target_id=staff.id,
        actor=current_user,
        details={"email": staff.email, "role": staff.role, "employee_id": staff.employee_id},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(staff)
    return staff


@router.patch("/users/{user_id}/role", response_model=AuthUserSummary)
def update_user_role(
    user_id: str,
    payload: AdminRoleUpdateRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")
    if user.id == current_user.id and payload.role != UserRole.ADMIN.value:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Admins cannot demote themselves.")

    old_role = user.role
    user.role = payload.role
    record_audit_log(
        db,
        action="USER_ROLE_CHANGED",
        target_type="user",
        target_id=user.id,
        actor=current_user,
        details={"old_role": old_role, "new_role": payload.role, "reason": payload.reason},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(user)
    return user


@router.patch("/users/{user_id}/status", response_model=AuthUserSummary)
def update_user_status(
    user_id: str,
    payload: AdminUserStatusRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")
    if user.id == current_user.id and not payload.is_active:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot deactivate your own admin account.")

    user.is_active = payload.is_active
    if not payload.is_active:
        db.query(RefreshToken).filter(
            RefreshToken.user_id == user.id, RefreshToken.revoked_at.is_(None)
        ).update({"revoked_at": utcnow()})

    record_audit_log(
        db,
        action="USER_STATUS_CHANGED",
        target_type="user",
        target_id=user.id,
        actor=current_user,
        details={"is_active": payload.is_active, "reason": payload.reason},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(user)
    return user


@router.get("/roster", response_model=list[RosterEntryResponse])
def list_roster_entries(
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    return db.query(InstitutionalRosterEntry).order_by(InstitutionalRosterEntry.student_id.asc()).all()


@router.post("/roster", response_model=RosterEntryResponse, status_code=status.HTTP_201_CREATED)
def add_roster_entry(
    payload: RosterEntryCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    sid = payload.student_id.strip().upper()
    if db.query(InstitutionalRosterEntry).filter(InstitutionalRosterEntry.student_id == sid).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Student ID already exists in roster.")
    entry = InstitutionalRosterEntry(
        student_id=sid,
        full_name=payload.full_name.strip(),
        department=payload.department.strip(),
        admission_year=payload.admission_year,
        official_email=str(payload.official_email).lower() if payload.official_email else None,
        is_active=payload.is_active,
        is_demo=False,
    )
    db.add(entry)
    record_audit_log(
        db,
        action="ROSTER_ENTRY_ADDED",
        target_type="roster",
        target_id=sid,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(entry)
    return entry


@router.post("/roster/import")
def bulk_import_roster(
    payload: RosterBulkImportRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    added = 0
    updated = 0
    for item in payload.entries:
        sid = item.student_id.strip().upper()
        existing = db.query(InstitutionalRosterEntry).filter(InstitutionalRosterEntry.student_id == sid).first()
        if existing:
            existing.full_name = item.full_name.strip()
            existing.department = item.department.strip()
            existing.admission_year = item.admission_year
            existing.official_email = str(item.official_email).lower() if item.official_email else None
            existing.is_active = item.is_active
            existing.is_demo = False
            updated += 1
        else:
            db.add(
                InstitutionalRosterEntry(
                    student_id=sid,
                    full_name=item.full_name.strip(),
                    department=item.department.strip(),
                    admission_year=item.admission_year,
                    official_email=str(item.official_email).lower() if item.official_email else None,
                    is_active=item.is_active,
                    is_demo=False,
                )
            )
            added += 1

    record_audit_log(
        db,
        action="ROSTER_BULK_IMPORTED",
        target_type="roster",
        actor=current_user,
        details={"added": added, "updated": updated},
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"added": added, "updated": updated}


@router.get("/audit-logs", response_model=list[AuditLogResponse])
def list_audit_logs(
    limit: int = Query(default=100, ge=1, le=500),
    action: Optional[str] = Query(default=None),
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    q = db.query(AuditLog)
    if action:
        q = q.filter(AuditLog.action.ilike(f"%{action.strip()}%"))
    return q.order_by(AuditLog.created_at.desc()).limit(limit).all()


@router.get("/settings", response_model=list[SystemSettingResponse])
def list_system_settings(
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    return db.query(SystemSetting).order_by(SystemSetting.key.asc()).all()


@router.put("/settings/{key}", response_model=SystemSettingResponse)
def update_system_setting(
    key: str,
    payload: SystemSettingUpdate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    setting = db.query(SystemSetting).filter(SystemSetting.key == key).first()
    if not setting:
        setting = SystemSetting(
            key=key,
            value=payload.value,
            description=payload.description,
            updated_by_id=current_user.id,
        )
        db.add(setting)
    else:
        setting.value = payload.value
        if payload.description is not None:
            setting.description = payload.description
        setting.updated_by_id = current_user.id

    record_audit_log(
        db,
        action="SYSTEM_SETTING_UPDATED",
        target_type="system_setting",
        target_id=key,
        actor=current_user,
        details={"value": payload.value},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(setting)
    return setting
