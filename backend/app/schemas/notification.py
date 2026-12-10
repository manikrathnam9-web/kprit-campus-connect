from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class NotificationResponse(BaseModel):
    id: str
    user_id: str
    title: str
    body: str
    category: str
    priority: str
    reference_type: Optional[str] = None
    reference_id: Optional[str] = None
    is_read: bool
    created_at: datetime

    model_config = {"from_attributes": True}


class NotificationBroadcastRequest(BaseModel):
    title: str = Field(min_length=3, max_length=160)
    body: str = Field(min_length=5)
    category: str = Field(default="system", pattern="^(announcement|event_reminder|registration|academic|submission|system)$")
    priority: str = Field(default="important", pattern="^(urgent|important|normal)$")
    target_role: Optional[str] = Field(default=None, pattern="^(student|faculty|admin)$")
    target_department: Optional[str] = None
    send_push: bool = True


class NotificationListResponse(BaseModel):
    items: list[NotificationResponse]
    unread_count: int
