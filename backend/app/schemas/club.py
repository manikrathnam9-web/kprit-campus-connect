from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class CategoryCreate(BaseModel):
    name: str = Field(min_length=2, max_length=64)
    slug: Optional[str] = Field(default=None, max_length=64)
    scope: str = Field(default="both", pattern="^(event|announcement|both)$")
    color_hex: str = Field(default="#1D4ED8", max_length=16)
    icon_name: str = Field(default="category", max_length=48)


class CategoryResponse(BaseModel):
    id: str
    name: str
    slug: str
    scope: str
    color_hex: str
    icon_name: str
    is_active: bool

    model_config = {"from_attributes": True}


class ClubCreate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    short_code: str = Field(min_length=2, max_length=12)
    description: str = Field(min_length=10)
    category: str = Field(default="Technical", max_length=64)
    department: str = Field(default="CSE", max_length=64)
    coordinator_name: str = Field(min_length=2, max_length=120)
    faculty_advisor_id: Optional[str] = None
    meeting_schedule: Optional[str] = Field(default=None, max_length=160)


class ClubUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    short_code: Optional[str] = Field(default=None, min_length=2, max_length=12)
    description: Optional[str] = Field(default=None, min_length=10)
    category: Optional[str] = Field(default=None, max_length=64)
    department: Optional[str] = Field(default=None, max_length=64)
    coordinator_name: Optional[str] = Field(default=None, max_length=120)
    meeting_schedule: Optional[str] = Field(default=None, max_length=160)
    is_verified: Optional[bool] = None
    is_active: Optional[bool] = None


class ClubResponse(BaseModel):
    id: str
    name: str
    short_code: str
    description: str
    category: str
    department: str
    coordinator_name: str
    faculty_advisor_id: Optional[str] = None
    meeting_schedule: Optional[str] = None
    is_verified: bool
    is_active: bool
    member_count: int = 0
    is_member: bool = False
    created_at: datetime

    model_config = {"from_attributes": True}
