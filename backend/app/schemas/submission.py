from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class SubmissionCreate(BaseModel):
    title: str = Field(min_length=3, max_length=200)
    submission_type: str = Field(
        default="event_proposal",
        pattern="^(event_proposal|club_activity|achievement|notice_request)$",
    )
    category: str = Field(default="Technical", max_length=64)
    description: str = Field(min_length=10)
    proposed_date: Optional[datetime] = None
    proposed_venue: Optional[str] = Field(default=None, max_length=160)
    attachment_url: Optional[str] = Field(default=None, max_length=512)


class SubmissionReviewRequest(BaseModel):
    status: str = Field(pattern="^(approved|rejected)$")
    review_comment: Optional[str] = Field(default=None, max_length=500)


class SubmissionResponse(BaseModel):
    id: str
    student_id: str
    student_name: Optional[str] = None
    student_roll_no: Optional[str] = None
    title: str
    submission_type: str
    category: str
    description: str
    proposed_date: Optional[datetime] = None
    proposed_venue: Optional[str] = None
    attachment_url: Optional[str] = None
    status: str
    reviewer_id: Optional[str] = None
    review_comment: Optional[str] = None
    reviewed_at: Optional[datetime] = None
    created_at: datetime

    model_config = {"from_attributes": True}
