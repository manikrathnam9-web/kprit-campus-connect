from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class CalendarEntryCreate(BaseModel):
    title: str = Field(min_length=3, max_length=200)
    description: Optional[str] = None
    entry_type: str = Field(default="academic", pattern="^(event|placement|exam|holiday|academic)$")
    start_at: datetime
    end_at: Optional[datetime] = None
    is_all_day: bool = False
    location: Optional[str] = Field(default=None, max_length=160)
    linked_event_id: Optional[str] = None


class CalendarEntryResponse(BaseModel):
    id: str
    title: str
    description: Optional[str] = None
    entry_type: str
    start_at: datetime
    end_at: Optional[datetime] = None
    is_all_day: bool
    location: Optional[str] = None
    linked_event_id: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}
