from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, EmailStr, Field


class AdminCreateStaffRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    employee_id: str = Field(min_length=3, max_length=32)
    department: str = Field(default="CSE", max_length=64)
    role: str = Field(pattern="^(faculty|admin)$")
    password: str = Field(min_length=8, max_length=128)


class AdminRoleUpdateRequest(BaseModel):
    role: str = Field(pattern="^(student|faculty|admin)$")
    reason: Optional[str] = Field(default=None, max_length=240)


class AdminUserStatusRequest(BaseModel):
    is_active: bool
    reason: Optional[str] = Field(default=None, max_length=240)


class RosterEntryCreate(BaseModel):
    student_id: str = Field(min_length=6, max_length=32)
    full_name: str = Field(min_length=2, max_length=120)
    department: str = Field(min_length=2, max_length=64)
    admission_year: int = Field(default=2024, ge=2015, le=2035)
    official_email: Optional[EmailStr] = None
    is_active: bool = True


class RosterBulkImportRequest(BaseModel):
    entries: List[RosterEntryCreate]


class RosterEntryResponse(BaseModel):
    id: str
    student_id: str
    full_name: str
    department: str
    admission_year: int
    official_email: Optional[str] = None
    is_active: bool
    is_demo: bool
    created_at: datetime

    model_config = {"from_attributes": True}


class AuditLogResponse(BaseModel):
    id: str
    actor_id: Optional[str] = None
    actor_email: Optional[str] = None
    actor_role: Optional[str] = None
    action: str
    target_type: str
    target_id: Optional[str] = None
    details_json: Optional[str] = None
    ip_address: Optional[str] = None
    status: str
    created_at: datetime

    model_config = {"from_attributes": True}


class SystemSettingUpdate(BaseModel):
    value: str
    description: Optional[str] = None


class SystemSettingResponse(BaseModel):
    key: str
    value: str
    description: Optional[str] = None
    updated_at: datetime

    model_config = {"from_attributes": True}


class DashboardStatsResponse(BaseModel):
    total_users: int
    total_students: int
    total_faculty: int
    total_events: int
    total_registrations: int
    pending_announcements: int
    pending_submissions: int
    total_clubs: int
    unread_notifications: int = 0
