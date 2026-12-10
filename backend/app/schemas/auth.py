from datetime import datetime
from typing import Optional

from pydantic import BaseModel, EmailStr, Field, field_validator


class RegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    student_id: str = Field(min_length=6, max_length=32, description="KPRIT Student Roll/ID e.g. 22K91A0542")
    department: str = Field(default="CSE", min_length=2, max_length=64)
    year_semester: Optional[str] = Field(default="1st Year, Sem I", max_length=64)
    password: str = Field(min_length=8, max_length=128)
    # Kept optional solely to detect & audit privilege escalation attempts (must never be faculty/admin)
    role: Optional[str] = Field(default=None)

    @field_validator("student_id")
    @classmethod
    def normalize_student_id(cls, v: str) -> str:
        cleaned = v.strip().upper()
        if not cleaned.isalnum():
            raise ValueError("Student ID must contain only letters and numbers (e.g., 22K91A0542)")
        return cleaned

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: EmailStr) -> str:
        return str(v).strip().lower()


class LoginRequest(BaseModel):
    identifier: str = Field(min_length=3, max_length=255, description="Email or Student/Employee ID")
    password: str = Field(min_length=1, max_length=128)
    device_info: Optional[str] = Field(default="KPRIT Mobile/Web Client", max_length=255)


class VerifyEmailOtpRequest(BaseModel):
    email: EmailStr
    otp_code: str = Field(min_length=6, max_length=6)


class ResendVerificationRequest(BaseModel):
    email: EmailStr


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp_or_token: str = Field(min_length=6, max_length=128)
    new_password: str = Field(min_length=8, max_length=128)


class RefreshTokenRequest(BaseModel):
    refresh_token: str = Field(min_length=16)


class LogoutRequest(BaseModel):
    refresh_token: Optional[str] = None


class TokenPairResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    session_id: str


class AuthUserSummary(BaseModel):
    id: str
    email: str
    full_name: str
    student_id: Optional[str] = None
    employee_id: Optional[str] = None
    department: str
    year_semester: Optional[str] = None
    role: str
    is_active: bool
    is_email_verified: bool
    is_student_id_verified: bool
    avatar_url: Optional[str] = None
    bio: Optional[str] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class AuthResponse(BaseModel):
    user: AuthUserSummary
    tokens: TokenPairResponse
    verification_required: bool = False
    dev_verification_otp: Optional[str] = None
    message: str = "Authenticated"


class RegisterResponse(BaseModel):
    user: AuthUserSummary
    verification_required: bool = True
    roster_verification_mode: str
    email_provider: str
    dev_verification_otp: Optional[str] = None
    dev_verification_link: Optional[str] = None
    message: str


class SessionResponse(BaseModel):
    id: str
    device_info: str
    ip_address: Optional[str] = None
    created_at: datetime
    last_used_at: datetime
    expires_at: datetime
    is_current: bool = False

    model_config = {"from_attributes": True}
