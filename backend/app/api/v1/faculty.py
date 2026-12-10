from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import require_roles
from app.db.session import get_db
from app.models.announcement import Announcement
from app.models.event import Event, EventRegistration
from app.models.submission import StudentSubmission
from app.models.user import User, UserRole

router = APIRouter(prefix="/faculty", tags=["Faculty Portal"])


@router.get("/dashboard")
def faculty_dashboard(
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    my_events = db.query(Event).filter(Event.created_by_id == current_user.id).all()
    my_event_ids = [e.id for e in my_events]
    total_attendees = 0
    event_breakdown = []
    for ev in my_events:
        count = (
            db.query(EventRegistration)
            .filter(EventRegistration.event_id == ev.id, EventRegistration.status == "confirmed")
            .count()
        )
        total_attendees += count
        event_breakdown.append(
            {
                "event_id": ev.id,
                "title": ev.title,
                "category": ev.category,
                "registered": count,
                "max_seats": ev.max_seats,
                "status": ev.status,
            }
        )

    my_announcements = db.query(Announcement).filter(Announcement.author_id == current_user.id).count()
    pending_submissions = db.query(StudentSubmission).filter(StudentSubmission.status == "pending").count()
    dept_students = (
        db.query(User)
        .filter(User.role == UserRole.STUDENT.value, User.department == current_user.department)
        .count()
    )

    return {
        "my_events_count": len(my_event_ids),
        "total_event_registrations": total_attendees,
        "my_announcements_count": my_announcements,
        "pending_submissions_count": pending_submissions,
        "department_students_count": dept_students,
        "event_engagement": event_breakdown,
    }
