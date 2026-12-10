from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.base import utcnow
from app.db.session import get_db
from app.models.notification import Notification
from app.models.submission import StudentSubmission
from app.models.user import User, UserRole
from app.schemas.submission import SubmissionCreate, SubmissionResponse, SubmissionReviewRequest
from app.services.audit_service import record_audit_log

router = APIRouter(prefix="/submissions", tags=["Student Submissions"])


def _serialize_submission(db: Session, sub: StudentSubmission) -> SubmissionResponse:
    student = db.query(User).filter(User.id == sub.student_id).first()
    return SubmissionResponse(
        id=sub.id,
        student_id=sub.student_id,
        student_name=student.full_name if student else None,
        student_roll_no=student.student_id if student else None,
        title=sub.title,
        submission_type=sub.submission_type,
        category=sub.category,
        description=sub.description,
        proposed_date=sub.proposed_date,
        proposed_venue=sub.proposed_venue,
        attachment_url=sub.attachment_url,
        status=sub.status,
        reviewer_id=sub.reviewer_id,
        review_comment=sub.review_comment,
        reviewed_at=sub.reviewed_at,
        created_at=sub.created_at,
    )


@router.get("", response_model=list[SubmissionResponse])
def list_submissions(
    status_filter: Optional[str] = Query(default=None, alias="status"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(StudentSubmission)
    # Students only see their own submissions; Faculty & Admin see all
    if current_user.role == UserRole.STUDENT.value:
        q = q.filter(StudentSubmission.student_id == current_user.id)
    if status_filter and status_filter.lower() != "all":
        q = q.filter(StudentSubmission.status == status_filter.lower())
    items = q.order_by(StudentSubmission.created_at.desc()).all()
    return [_serialize_submission(db, item) for item in items]


@router.post("", response_model=SubmissionResponse, status_code=status.HTTP_201_CREATED)
def create_submission(
    payload: SubmissionCreate,
    request: Request,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    sub = StudentSubmission(
        student_id=current_user.id,
        **payload.model_dump(),
        status="pending",
    )
    db.add(sub)
    db.flush()
    record_audit_log(
        db,
        action="SUBMISSION_CREATED",
        target_type="submission",
        target_id=sub.id,
        actor=current_user,
        details={"title": sub.title, "type": sub.submission_type},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(sub)
    return _serialize_submission(db, sub)


@router.post("/{submission_id}/review", response_model=SubmissionResponse)
def review_submission(
    submission_id: str,
    payload: SubmissionReviewRequest,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.FACULTY.value, UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    sub = db.query(StudentSubmission).filter(StudentSubmission.id == submission_id).first()
    if not sub:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found.")

    sub.status = payload.status
    sub.review_comment = payload.review_comment
    sub.reviewer_id = current_user.id
    sub.reviewed_at = utcnow()

    db.add(
        Notification(
            user_id=sub.student_id,
            title=f"Submission {payload.status.capitalize()}",
            body=f"Your submission '{sub.title}' was {payload.status}."
            + (f" Note: {payload.review_comment}" if payload.review_comment else ""),
            category="submission",
            priority="important",
            reference_type="submission",
            reference_id=sub.id,
        )
    )

    record_audit_log(
        db,
        action="SUBMISSION_REVIEWED",
        target_type="submission",
        target_id=sub.id,
        actor=current_user,
        details={"status": payload.status, "comment": payload.review_comment},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(sub)
    return _serialize_submission(db, sub)
