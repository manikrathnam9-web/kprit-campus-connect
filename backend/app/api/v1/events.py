import secrets
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.session import get_db
from app.models.calendar import CalendarEntry
from app.models.event import Event, EventRegistration, SavedEvent
from app.models.notification import Notification
from app.models.user import User, UserRole
from app.schemas.event import EventCreate, EventRegistrationResponse, EventResponse, EventUpdate
from app.services.audit_service import record_audit_log

router = APIRouter(prefix="/events", tags=["Events"])


def _serialize_event(db: Session, ev: Event, user: User) -> EventResponse:
    reg_count = (
        db.query(EventRegistration)
        .filter(EventRegistration.event_id == ev.id, EventRegistration.status == "confirmed")
        .count()
    )
    my_reg = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == ev.id,
            EventRegistration.user_id == user.id,
            EventRegistration.status == "confirmed",
        )
        .first()
    )
    is_saved = (
        db.query(SavedEvent)
        .filter(SavedEvent.event_id == ev.id, SavedEvent.user_id == user.id)
        .first()
        is not None
    )
    return EventResponse(
        id=ev.id,
        title=ev.title,
        description=ev.description,
        category=ev.category,
        venue=ev.venue,
        organizer_name=ev.organizer_name,
        coordinator_info=ev.coordinator_info,
        club_id=ev.club_id,
        banner_url=ev.banner_url,
        start_at=ev.start_at,
        end_at=ev.end_at,
        registration_deadline=ev.registration_deadline,
        max_seats=ev.max_seats,
        registered_count=reg_count,
        status=ev.status,
        is_featured=ev.is_featured,
        is_approved=ev.is_approved,
        created_by_id=ev.created_by_id,
        is_registered=my_reg is not None,
        is_saved=is_saved,
        my_pass_code=my_reg.pass_code if my_reg else None,
        created_at=ev.created_at,
    )


@router.get("", response_model=list[EventResponse])
def list_events(
    category: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    saved_only: bool = Query(default=False),
    registered_only: bool = Query(default=False),
    featured_only: bool = Query(default=False),
    include_drafts: bool = Query(default=False),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Event)
    if not include_drafts or current_user.role == UserRole.STUDENT.value:
        q = q.filter(Event.is_approved.is_(True), Event.status != "draft")

    if category and category.lower() != "all":
        q = q.filter(Event.category.ilike(category.strip()))

    if featured_only:
        q = q.filter(Event.is_featured.is_(True))

    if search and search.strip():
        term = f"%{search.strip()}%"
        q = q.filter(
            or_(
                Event.title.ilike(term),
                Event.description.ilike(term),
                Event.venue.ilike(term),
                Event.organizer_name.ilike(term),
                Event.category.ilike(term),
            )
        )

    if saved_only:
        saved_ids = [s.event_id for s in db.query(SavedEvent).filter(SavedEvent.user_id == current_user.id).all()]
        if not saved_ids:
            return []
        q = q.filter(Event.id.in_(saved_ids))

    if registered_only:
        reg_ids = [
            r.event_id
            for r in db.query(EventRegistration)
            .filter(EventRegistration.user_id == current_user.id, EventRegistration.status == "confirmed")
            .all()
        ]
        if not reg_ids:
            return []
        q = q.filter(Event.id.in_(reg_ids))

    events = q.order_by(Event.is_featured.desc(), Event.start_at.asc()).all()
    return [_serialize_event(db, ev, current_user) for ev in events]


@router.get("/my/registrations", response_model=list[EventRegistrationResponse])
def my_registrations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    regs = (
        db.query(EventRegistration)
        .filter(EventRegistration.user_id == current_user.id, EventRegistration.status == "confirmed")
        .order_by(EventRegistration.registered_at.desc())
        .all()
    )
    out = []
    for r in regs:
        out.append(
            EventRegistrationResponse(
                id=r.id,
                event_id=r.event_id,
                event_title=r.event.title if r.event else None,
                user_id=r.user_id,
                user_name=current_user.full_name,
                student_id=current_user.student_id,
                pass_code=r.pass_code,
                status=r.status,
                registered_at=r.registered_at,
            )
        )
    return out


@router.get("/{event_id}", response_model=EventResponse)
def get_event_detail(
    event_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")
    return _serialize_event(db, ev, current_user)


@router.post("", response_model=EventResponse, status_code=status.HTTP_201_CREATED)
def create_event(
    payload: EventCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    if payload.end_at <= payload.start_at:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Event end time must be after start time.")

    ev = Event(
        **payload.model_dump(),
        is_approved=True,
        created_by_id=current_user.id,
    )
    db.add(ev)
    db.flush()

    # Sync to academic calendar if not draft
    if ev.status != "draft":
        db.add(
            CalendarEntry(
                title=ev.title,
                description=ev.description[:250],
                entry_type="event",
                start_at=ev.start_at,
                end_at=ev.end_at,
                location=ev.venue,
                linked_event_id=ev.id,
                created_by_id=current_user.id,
            )
        )

    record_audit_log(
        db,
        action="EVENT_CREATED",
        target_type="event",
        target_id=ev.id,
        actor=current_user,
        details={"title": ev.title, "category": ev.category},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(ev)
    return _serialize_event(db, ev, current_user)


@router.patch("/{event_id}", response_model=EventResponse)
def update_event(
    event_id: str,
    payload: EventUpdate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")

    if current_user.role == UserRole.FACULTY.value and ev.created_by_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Faculty can only edit events they created.")

    for field, val in payload.model_dump(exclude_unset=True).items():
        setattr(ev, field, val)

    record_audit_log(
        db,
        action="EVENT_UPDATED",
        target_type="event",
        target_id=ev.id,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(ev)
    return _serialize_event(db, ev, current_user)


@router.delete("/{event_id}")
def delete_event(
    event_id: str,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")
    if current_user.role == UserRole.FACULTY.value and ev.created_by_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Faculty can only delete events they created.")

    record_audit_log(
        db,
        action="EVENT_DELETED",
        target_type="event",
        target_id=ev.id,
        actor=current_user,
        details={"title": ev.title},
        ip_address=get_client_ip(request),
    )
    db.delete(ev)
    db.commit()
    return {"message": "Event deleted."}


@router.post("/{event_id}/register", response_model=EventRegistrationResponse, status_code=status.HTTP_201_CREATED)
def register_for_event(
    event_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev or not ev.is_approved:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")
    if ev.status in {"closed", "cancelled", "draft"}:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Event registration is closed.")

    existing = (
        db.query(EventRegistration)
        .filter(EventRegistration.event_id == event_id, EventRegistration.user_id == current_user.id)
        .first()
    )
    if existing and existing.status == "confirmed":
        return EventRegistrationResponse(
            id=existing.id,
            event_id=ev.id,
            event_title=ev.title,
            user_id=current_user.id,
            user_name=current_user.full_name,
            student_id=current_user.student_id,
            pass_code=existing.pass_code,
            status=existing.status,
            registered_at=existing.registered_at,
        )

    confirmed_count = (
        db.query(EventRegistration)
        .filter(EventRegistration.event_id == event_id, EventRegistration.status == "confirmed")
        .count()
    )
    if confirmed_count >= ev.max_seats:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Event has reached maximum capacity.")

    pass_code = f"KPR-{secrets.randbelow(9000) + 1000}"
    while db.query(EventRegistration).filter(EventRegistration.pass_code == pass_code).first():
        pass_code = f"KPR-{secrets.randbelow(9000) + 1000}"

    if existing:
        existing.status = "confirmed"
        existing.pass_code = pass_code
        reg = existing
    else:
        reg = EventRegistration(
            event_id=event_id,
            user_id=current_user.id,
            pass_code=pass_code,
            status="confirmed",
        )
        db.add(reg)

    db.add(
        Notification(
            user_id=current_user.id,
            title="Registration Confirmed",
            body=f"Your seat for {ev.title} (Pass #{pass_code}) is confirmed.",
            category="registration",
            priority="normal",
            reference_type="event",
            reference_id=ev.id,
        )
    )
    db.commit()
    db.refresh(reg)

    return EventRegistrationResponse(
        id=reg.id,
        event_id=ev.id,
        event_title=ev.title,
        user_id=current_user.id,
        user_name=current_user.full_name,
        student_id=current_user.student_id,
        pass_code=reg.pass_code,
        status=reg.status,
        registered_at=reg.registered_at,
    )


@router.delete("/{event_id}/register")
def cancel_event_registration(
    event_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    reg = (
        db.query(EventRegistration)
        .filter(
            EventRegistration.event_id == event_id,
            EventRegistration.user_id == current_user.id,
            EventRegistration.status == "confirmed",
        )
        .first()
    )
    if not reg:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Active registration not found.")
    reg.status = "cancelled"
    db.commit()
    return {"message": "Registration cancelled."}


@router.post("/{event_id}/save")
def toggle_save_event(
    event_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")
    existing = (
        db.query(SavedEvent)
        .filter(SavedEvent.event_id == event_id, SavedEvent.user_id == current_user.id)
        .first()
    )
    if existing:
        db.delete(existing)
        db.commit()
        return {"saved": False, "message": "Removed from saved events."}
    db.add(SavedEvent(event_id=event_id, user_id=current_user.id))
    db.commit()
    return {"saved": True, "message": "Saved to your events."}


@router.get("/{event_id}/registrations", response_model=list[EventRegistrationResponse])
def list_event_attendees(
    event_id: str,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    ev = db.query(Event).filter(Event.id == event_id).first()
    if not ev:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Event not found.")
    regs = (
        db.query(EventRegistration)
        .filter(EventRegistration.event_id == event_id, EventRegistration.status == "confirmed")
        .order_by(EventRegistration.registered_at.desc())
        .all()
    )
    out = []
    for r in regs:
        u = db.query(User).filter(User.id == r.user_id).first()
        out.append(
            EventRegistrationResponse(
                id=r.id,
                event_id=r.event_id,
                event_title=ev.title,
                user_id=r.user_id,
                user_name=u.full_name if u else None,
                student_id=u.student_id if u else None,
                pass_code=r.pass_code,
                status=r.status,
                registered_at=r.registered_at,
            )
        )
    return out
