from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class EventCreate(BaseModel):
    title: str = Field(min_length=3, max_length=200)
    description: str = Field(min_length=10)
    category: str = Field(min_length=2, max_length=64)
    venue: str = Field(min_length=2, max_length=200)
    organizer_name: str = Field(min_length=2, max_length=120)
    coordinator_info: Optional[str] = Field(default=None, max_length=160)
    club_id: Optional[str] = None
    banner_url: Optional[str] = Field(default=None, max_length=512)
    start_at: datetime
    end_at: datetime
    registration_deadline: Optional[datetime] = None
    max_seats: int = Field(default=200, ge=1, le=10000)
    status: str = Field(default="open", pattern="^(open|closing_soon|closed|cancelled|draft)$")
    is_featured: bool = False


class EventUpdate(BaseModel):
    title: Optional[str] = Field(default=None, min_length=3, max_length=200)
    description: Optional[str] = Field(default=None, min_length=10)
    category: Optional[str] = Field(default=None, min_length=2, max_length=64)
    venue: Optional[str] = Field(default=None, min_length=2, max_length=200)
    organizer_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    coordinator_info: Optional[str] = Field(default=None, max_length=160)
    club_id: Optional[str] = None
    banner_url: Optional[str] = Field(default=None, max_length=512)
    start_at: Optional[datetime] = None
    end_at: Optional[datetime] = None
    registration_deadline: Optional[datetime] = None
    max_seats: Optional[int] = Field(default=None, ge=1, le=10000)
    status: Optional[str] = Field(default=None, pattern="^(open|closing_soon|closed|cancelled|draft)$")
    is_featured: Optional[bool] = None
    is_approved: Optional[bool] = None


class EventResponse(BaseModel):
    id: str
    title: str
    description: str
    category: str
    venue: str
    organizer_name: str
    coordinator_info: Optional[str] = None
    club_id: Optional[str] = None
    banner_url: Optional[str] = None
    start_at: datetime
    end_at: datetime
    registration_deadline: Optional[datetime] = None
    max_seats: int
    registered_count: int = 0
    status: str
    is_featured: bool
    is_approved: bool
    created_by_id: str
    is_registered: bool = False
    is_saved: bool = False
    my_pass_code: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class EventRegistrationResponse(BaseModel):
    id: str
    event_id: str
    event_title: Optional[str] = None
    user_id: str
    user_name: Optional[str] = None
    student_id: Optional[str] = None
    pass_code: str
    status: str
    registered_at: datetime

    model_config = {"from_attributes": True}
