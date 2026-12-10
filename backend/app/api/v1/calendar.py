from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.session import get_db
from app.models.calendar import CalendarEntry
from app.models.user import User, UserRole
from app.schemas.calendar import CalendarEntryCreate, CalendarEntryResponse
from app.services.audit_service import record_audit_log

router = APIRouter(prefix="/calendar", tags=["Academic Calendar"])


@router.get("", response_model=list[CalendarEntryResponse])
def list_calendar_entries(
    year: Optional[int] = Query(default=None, ge=2020, le=2035),
    month: Optional[int] = Query(default=None, ge=1, le=12),
    entry_type: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(CalendarEntry)
    if entry_type and entry_type.lower() != "all":
        q = q.filter(CalendarEntry.entry_type == entry_type.lower())

    if year and month:
        start = datetime(year, month, 1, tzinfo=timezone.utc)
        if month == 12:
            end = datetime(year + 1, 1, 1, tzinfo=timezone.utc)
        else:
            end = datetime(year, month + 1, 1, tzinfo=timezone.utc)
        q = q.filter(CalendarEntry.start_at >= start, CalendarEntry.start_at < end)

    return q.order_by(CalendarEntry.start_at.asc()).all()


@router.post("", response_model=CalendarEntryResponse, status_code=status.HTTP_201_CREATED)
def create_calendar_entry(
    payload: CalendarEntryCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    entry = CalendarEntry(**payload.model_dump(), created_by_id=current_user.id)
    db.add(entry)
    db.flush()
    record_audit_log(
        db,
        action="CALENDAR_ENTRY_CREATED",
        target_type="calendar_entry",
        target_id=entry.id,
        actor=current_user,
        details={"title": entry.title, "entry_type": entry.entry_type},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(entry)
    return entry


@router.delete("/{entry_id}")
def delete_calendar_entry(
    entry_id: str,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    entry = db.query(CalendarEntry).filter(CalendarEntry.id == entry_id).first()
    if not entry:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Calendar entry not found.")
    if current_user.role == UserRole.FACULTY.value and entry.created_by_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot delete another faculty member's entry.")
    db.delete(entry)
    record_audit_log(
        db,
        action="CALENDAR_ENTRY_DELETED",
        target_type="calendar_entry",
        target_id=entry_id,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"message": "Calendar entry deleted."}
