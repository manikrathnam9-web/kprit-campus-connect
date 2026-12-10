from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class UserProfileUpdate(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    department: Optional[str] = Field(default=None, min_length=2, max_length=64)
    year_semester: Optional[str] = Field(default=None, max_length=64)
    phone: Optional[str] = Field(default=None, max_length=24)
    bio: Optional[str] = Field(default=None, max_length=500)
    avatar_url: Optional[str] = Field(default=None, max_length=512)


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(min_length=1)
    new_password: str = Field(min_length=8, max_length=128)


class NotificationPreferenceSchema(BaseModel):
    exam_alerts: bool = True
    event_reminders: bool = True
    placement_updates: bool = True
    club_updates: bool = True
    push_enabled: bool = True
    email_digest: bool = False

    model_config = {"from_attributes": True}


class DeviceTokenRegisterRequest(BaseModel):
    token: str = Field(min_length=10, max_length=512)
    platform: str = Field(pattern="^(android|ios|web)$")


class UserDetailResponse(BaseModel):
    id: str
    email: str
    full_name: str
    student_id: Optional[str] = None
    employee_id: Optional[str] = None
    department: str
    year_semester: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    bio: Optional[str] = None
    role: str
    is_active: bool
    is_email_verified: bool
    is_student_id_verified: bool
    created_at: datetime
    preferences: Optional[NotificationPreferenceSchema] = None

    model_config = {"from_attributes": True}
