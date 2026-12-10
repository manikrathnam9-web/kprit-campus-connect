from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class AnnouncementCreate(BaseModel):
    title: str = Field(min_length=3, max_length=200)
    content: str = Field(min_length=10)
    topic: str = Field(default="Academic", min_length=2, max_length=64)
    priority: str = Field(default="general", pattern="^(urgent|important|general)$")
    issuer_name: str = Field(min_length=2, max_length=120)
    attachment_url: Optional[str] = Field(default=None, max_length=512)
    is_pinned: bool = False


class AnnouncementUpdate(BaseModel):
    title: Optional[str] = Field(default=None, min_length=3, max_length=200)
    content: Optional[str] = Field(default=None, min_length=10)
    topic: Optional[str] = Field(default=None, min_length=2, max_length=64)
    priority: Optional[str] = Field(default=None, pattern="^(urgent|important|general)$")
    issuer_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    attachment_url: Optional[str] = Field(default=None, max_length=512)
    is_pinned: Optional[bool] = None


class AnnouncementModerateRequest(BaseModel):
    moderation_status: str = Field(pattern="^(approved|pending|rejected)$")
    moderation_note: Optional[str] = Field(default=None, max_length=300)


class AnnouncementResponse(BaseModel):
    id: str
    title: str
    content: str
    topic: str
    priority: str
    issuer_name: str
    attachment_url: Optional[str] = None
    moderation_status: str
    moderation_note: Optional[str] = None
    is_pinned: bool
    author_id: str
    is_saved: bool = False
    published_at: datetime
    created_at: datetime

    model_config = {"from_attributes": True}
