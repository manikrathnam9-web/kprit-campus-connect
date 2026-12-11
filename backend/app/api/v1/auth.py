from datetime import datetime, timedelta, timezone
import uuid

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.deps import get_client_ip, get_current_user
from app.core.rate_limit import enforce_auth_rate_limit
from app.core.security import (
    create_access_token,
    generate_opaque_token,
    generate_otp_code,
    hash_password,
    hash_token,
    verify_password,
)
from app.db.base import utcnow
from app.db.session import get_db
from app.models.notification import NotificationPreference
from app.models.user import RefreshToken, User, UserRole, VerificationToken
from app.schemas.auth import (
    AuthResponse,
    AuthUserSummary,
    ForgotPasswordRequest,
    LoginRequest,
    LogoutRequest,
    RefreshTokenRequest,
    RegisterRequest,
    RegisterResponse,
    ResetPasswordRequest,
    ResendVerificationRequest,
    SessionResponse,
    TokenPairResponse,
    VerifyEmailOtpRequest,
)
from app.services.audit_service import record_audit_log
from app.services.email_service import email_service
from app.services.roster_service import RosterIntegrationNotConfiguredError, roster_service

router = APIRouter(prefix="/auth", tags=["Authentication & Sessions"])


def _ensure_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def _issue_verification_token(db: Session, user: User, purpose: str, ttl_minutes: int) -> tuple[str, str]:
    # Invalidate prior unconsumed tokens of same purpose
    db.query(VerificationToken).filter(
        VerificationToken.user_id == user.id,
        VerificationToken.purpose == purpose,
        VerificationToken.consumed_at.is_(None),
    ).update({"consumed_at": utcnow()})

    otp = generate_otp_code(6)
    link_token = generate_opaque_token(32)
    record = VerificationToken(
        user_id=user.id,
        purpose=purpose,
        otp_hash=hash_token(otp),
        link_token_hash=hash_token(link_token),
        expires_at=utcnow() + timedelta(minutes=ttl_minutes),
    )
    db.add(record)
    return otp, link_token


def _create_session_tokens(
    db: Session,
    user: User,
    *,
    device_info: str,
    ip_address: str,
    family_id: str | None = None,
) -> TokenPairResponse:
    settings = get_settings()
    raw_refresh = generate_opaque_token(48)
    session_id = str(uuid.uuid4())
    fam = family_id or str(uuid.uuid4())
    refresh_row = RefreshToken(
        id=session_id,
        user_id=user.id,
        family_id=fam,
        token_hash=hash_token(raw_refresh),
        device_info=device_info[:255],
        ip_address=ip_address,
        expires_at=utcnow() + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
    )
    db.add(refresh_row)
    db.flush()

    access = create_access_token(subject=user.id, role=user.role, session_id=session_id)
    return TokenPairResponse(
        access_token=access,
        refresh_token=raw_refresh,
        expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
        session_id=session_id,
    )


@router.get("/integrations-status")
def auth_integrations_status(db: Session = Depends(get_db)):
    """Report real configuration status of Student ID roster & email verification providers."""
    return {
        "roster_verification": roster_service.integration_status(db),
        "email_provider": email_service.integration_status(),
    }


@router.post("/register", response_model=RegisterResponse, status_code=status.HTTP_201_CREATED, dependencies=[Depends(enforce_auth_rate_limit)])
def register_student(
    payload: RegisterRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = get_client_ip(request)
    settings = get_settings()

    # Security rule: prevent students from assigning themselves Faculty or Admin permissions
    if payload.role is not None and payload.role.lower() != UserRole.STUDENT.value:
        record_audit_log(
            db,
            action="PRIVILEGE_ESCALATION_BLOCKED",
            target_type="user",
            actor_email=payload.email,
            actor_role="anonymous",
            details={"attempted_role": payload.role, "student_id": payload.student_id},
            ip_address=ip,
            status="denied",
        )
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Self-registration is restricted to students. Faculty and Admin roles must be provisioned by an administrator.",
        )

    # Check email & student ID uniqueness
    if db.query(User).filter(User.email == payload.email).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="An account with this email already exists.")
    if db.query(User).filter(User.student_id == payload.student_id).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="This Student ID is already registered.")

    # Validate Student ID against authorized KPRIT roster or institutional identity service
    try:
        roster_check = roster_service.verify_student_id(
            db, student_id=payload.student_id, department=payload.department
        )
    except RosterIntegrationNotConfiguredError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))

    if not roster_check.verified:
        record_audit_log(
            db,
            action="STUDENT_ID_VERIFICATION_FAILED",
            target_type="roster",
            target_id=payload.student_id,
            actor_email=payload.email,
            details={"reason": roster_check.reason, "mode": roster_check.mode},
            ip_address=ip,
            status="denied",
        )
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=roster_check.reason,
        )

    user = User(
        email=payload.email,
        full_name=payload.full_name.strip(),
        student_id=payload.student_id,
        department=roster_check.department or payload.department,
        year_semester=payload.year_semester,
        role=UserRole.STUDENT.value,  # Always forced to student
        password_hash=hash_password(payload.password),
        is_active=True,
        is_email_verified=False,
        is_student_id_verified=True,
    )
    db.add(user)
    db.flush()
    db.add(NotificationPreference(user_id=user.id))

    otp, link_token = _issue_verification_token(
        db, user, purpose="email_verify", ttl_minutes=settings.EMAIL_VERIFICATION_EXPIRE_MINUTES
    )
    verify_link = f"{settings.APP_PUBLIC_BASE_URL}{settings.API_V1_PREFIX}/auth/verify-email-link?token={link_token}"
    delivery = email_service.send_verification_email(user.email, user.full_name, otp, verify_link)
    if settings.is_production and (not delivery.delivered or delivery.provider == "console"):
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Email verification provider is not configured or failed to deliver. Configure SMTP or SendGrid.",
        )

    record_audit_log(
        db,
        action="USER_REGISTERED",
        target_type="user",
        target_id=user.id,
        actor=user,
        details={
            "student_id": user.student_id,
            "roster_mode": roster_check.mode,
            "is_demo_roster": roster_check.is_demo_record,
            "email_provider": delivery.provider,
        },
        ip_address=ip,
    )
    db.commit()
    db.refresh(user)

    return RegisterResponse(
        user=AuthUserSummary.model_validate(user),
        verification_required=True,
        roster_verification_mode=roster_check.mode,
        email_provider=delivery.provider,
        dev_verification_otp=otp if not settings.is_production and delivery.provider == "console" else None,
        dev_verification_link=verify_link if not settings.is_production and delivery.provider == "console" else None,
        message=(
            "Registration successful. Verify your email using the 6-digit OTP or verification link."
        ),
    )


@router.post("/verify-email", response_model=AuthResponse, dependencies=[Depends(enforce_auth_rate_limit)])
def verify_email_otp(
    payload: VerifyEmailOtpRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = get_client_ip(request)
    email = str(payload.email).strip().lower()
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Account not found.")

    if user.is_email_verified:
        tokens = _create_session_tokens(db, user, device_info="Verified Client", ip_address=ip)
        db.commit()
        return AuthResponse(
            user=AuthUserSummary.model_validate(user),
            tokens=tokens,
            verification_required=False,
            message="Email already verified.",
        )

    otp_hash = hash_token(payload.otp_code.strip())
    token_row = (
        db.query(VerificationToken)
        .filter(
            VerificationToken.user_id == user.id,
            VerificationToken.purpose == "email_verify",
            VerificationToken.otp_hash == otp_hash,
            VerificationToken.consumed_at.is_(None),
        )
        .first()
    )
    if not token_row or _ensure_utc(token_row.expires_at) < utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired verification OTP.")

    token_row.consumed_at = utcnow()
    user.is_email_verified = True
    tokens = _create_session_tokens(db, user, device_info="Email Verification Session", ip_address=ip)
    record_audit_log(db, action="EMAIL_VERIFIED_OTP", target_type="user", target_id=user.id, actor=user, ip_address=ip)
    db.commit()
    db.refresh(user)

    return AuthResponse(
        user=AuthUserSummary.model_validate(user),
        tokens=tokens,
        verification_required=False,
        message="Email verified successfully.",
    )


@router.get("/verify-email-link")
def verify_email_link(
    token: str = Query(..., min_length=16),
    request: Request = None,
    db: Session = Depends(get_db),
):
    token_row = (
        db.query(VerificationToken)
        .filter(
            VerificationToken.purpose == "email_verify",
            VerificationToken.link_token_hash == hash_token(token),
            VerificationToken.consumed_at.is_(None),
        )
        .first()
    )
    if not token_row or _ensure_utc(token_row.expires_at) < utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired verification link.")

    user = db.query(User).filter(User.id == token_row.user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    token_row.consumed_at = utcnow()
    user.is_email_verified = True
    record_audit_log(
        db,
        action="EMAIL_VERIFIED_LINK",
        target_type="user",
        target_id=user.id,
        actor=user,
        ip_address=get_client_ip(request) if request else None,
    )
    db.commit()

    accept = request.headers.get("accept", "") if request else ""
    if "text/html" in accept:
        return HTMLResponse(
            "<html><body style='font-family:Inter,sans-serif;text-align:center;padding:48px;background:#F7F9FB;color:#0F2647'>"
            "<h2>Email Verified — KPRIT Campus Connect</h2>"
            "<p>Your account is now verified. Return to the app and sign in.</p>"
            "</body></html>"
        )
    return {"verified": True, "email": user.email, "message": "Email verified successfully."}


@router.post("/resend-verification", dependencies=[Depends(enforce_auth_rate_limit)])
def resend_verification(payload: ResendVerificationRequest, db: Session = Depends(get_db)):
    settings = get_settings()
    email = str(payload.email).strip().lower()
    user = db.query(User).filter(User.email == email).first()
    if not user:
        # Generic response to prevent account enumeration
        return {"message": "If an unverified account exists for that email, a new verification code was sent."}
    if user.is_email_verified:
        return {"message": "Account email is already verified."}

    otp, link_token = _issue_verification_token(
        db, user, purpose="email_verify", ttl_minutes=settings.EMAIL_VERIFICATION_EXPIRE_MINUTES
    )
    verify_link = f"{settings.APP_PUBLIC_BASE_URL}{settings.API_V1_PREFIX}/auth/verify-email-link?token={link_token}"
    delivery = email_service.send_verification_email(user.email, user.full_name, otp, verify_link)
    if settings.is_production and (not delivery.delivered or delivery.provider == "console"):
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Email verification provider is not configured or failed to deliver. Configure SMTP or SendGrid.",
        )
    db.commit()
    return {
        "message": "Verification OTP sent.",
        "email_provider": delivery.provider,
        "dev_verification_otp": otp if not settings.is_production and delivery.provider == "console" else None,
    }


@router.post("/login", response_model=AuthResponse, dependencies=[Depends(enforce_auth_rate_limit)])
def login(
    payload: LoginRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    ip = get_client_ip(request)
    settings = get_settings()
    ident = payload.identifier.strip()

    if "@" in ident:
        user = db.query(User).filter(User.email == ident.lower()).first()
    else:
        norm_id = ident.upper()
        user = db.query(User).filter((User.student_id == norm_id) | (User.employee_id == norm_id)).first()

    if not user:
        record_audit_log(
            db,
            action="LOGIN_FAILED",
            target_type="auth",
            actor_email=ident,
            details={"reason": "user_not_found"},
            ip_address=ip,
            status="failure",
        )
        db.commit()
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials.")

    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account has been deactivated by an administrator.")

    if user.locked_until and _ensure_utc(user.locked_until) > utcnow():
        remaining = int((_ensure_utc(user.locked_until) - utcnow()).total_seconds() // 60) + 1
        raise HTTPException(
            status_code=status.HTTP_423_LOCKED,
            detail=f"Account temporarily locked due to repeated failed attempts. Try again in {remaining} minute(s).",
        )

    if not verify_password(payload.password, user.password_hash):
        user.failed_login_attempts += 1
        if user.failed_login_attempts >= settings.MAX_FAILED_LOGIN_ATTEMPTS:
            user.locked_until = utcnow() + timedelta(minutes=settings.LOCKOUT_MINUTES)
        record_audit_log(
            db,
            action="LOGIN_FAILED",
            target_type="user",
            target_id=user.id,
            actor=user,
            details={"failed_attempts": user.failed_login_attempts},
            ip_address=ip,
            status="failure",
        )
        db.commit()
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid credentials.")

    if not user.is_email_verified:
        otp, link_token = _issue_verification_token(
            db, user, purpose="email_verify", ttl_minutes=settings.EMAIL_VERIFICATION_EXPIRE_MINUTES
        )
        verify_link = f"{settings.APP_PUBLIC_BASE_URL}{settings.API_V1_PREFIX}/auth/verify-email-link?token={link_token}"
        delivery = email_service.send_verification_email(user.email, user.full_name, otp, verify_link)
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={
                "code": "EMAIL_NOT_VERIFIED",
                "message": "Email verification required before signing in. A fresh OTP has been issued.",
                "email": user.email,
                "dev_verification_otp": otp if not settings.is_production and delivery.provider == "console" else None,
            },
        )

    # Reset lockout counters on success
    user.failed_login_attempts = 0
    user.locked_until = None
    tokens = _create_session_tokens(
        db,
        user,
        device_info=payload.device_info or "KPRIT Client",
        ip_address=ip,
    )
    record_audit_log(
        db,
        action="LOGIN_SUCCESS",
        target_type="session",
        target_id=tokens.session_id,
        actor=user,
        ip_address=ip,
    )
    db.commit()
    db.refresh(user)

    return AuthResponse(
        user=AuthUserSummary.model_validate(user),
        tokens=tokens,
        verification_required=False,
        message="Signed in successfully.",
    )


@router.post("/refresh", response_model=TokenPairResponse, dependencies=[Depends(enforce_auth_rate_limit)])
def refresh_tokens(
    payload: RefreshTokenRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Rotate refresh token; revoke entire token family if a revoked token is replayed."""
    ip = get_client_ip(request)
    token_hash = hash_token(payload.refresh_token)
    existing = db.query(RefreshToken).filter(RefreshToken.token_hash == token_hash).first()

    if not existing:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token.")

    # Reuse detection: if token was already revoked/rotated, revoke entire family!
    if existing.revoked_at is not None:
        now = utcnow()
        db.query(RefreshToken).filter(
            RefreshToken.family_id == existing.family_id,
            RefreshToken.revoked_at.is_(None),
        ).update({"revoked_at": now})
        record_audit_log(
            db,
            action="REFRESH_TOKEN_REUSE_DETECTED",
            target_type="session_family",
            target_id=existing.family_id,
            actor_email=existing.user.email if existing.user else None,
            details={"replayed_session_id": existing.id},
            ip_address=ip,
            status="denied",
        )
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token reuse detected. All sessions in this family were revoked for security.",
        )

    if _ensure_utc(existing.expires_at) < utcnow():
        existing.revoked_at = utcnow()
        db.commit()
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Refresh token expired.")

    user = db.query(User).filter(User.id == existing.user_id, User.is_active.is_(True)).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User inactive or not found.")

    # Rotate: issue new refresh token in same family and revoke old one
    new_tokens = _create_session_tokens(
        db,
        user,
        device_info=existing.device_info,
        ip_address=ip,
        family_id=existing.family_id,
    )
    existing.revoked_at = utcnow()
    existing.last_used_at = utcnow()
    existing.replaced_by_id = new_tokens.session_id
    db.commit()
    return new_tokens


@router.post("/logout")
def logout(
    payload: LogoutRequest,
    request: Request,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = utcnow()
    session_id = getattr(current_user, "_current_session_id", None)
    if payload.refresh_token:
        t_hash = hash_token(payload.refresh_token)
        db.query(RefreshToken).filter(
            RefreshToken.user_id == current_user.id,
            RefreshToken.token_hash == t_hash,
        ).update({"revoked_at": now})
    if session_id:
        db.query(RefreshToken).filter(
            RefreshToken.id == session_id,
            RefreshToken.user_id == current_user.id,
        ).update({"revoked_at": now})

    record_audit_log(
        db,
        action="LOGOUT",
        target_type="session",
        target_id=session_id,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"message": "Logged out successfully."}


@router.post("/logout-all")
def logout_all_sessions(
    request: Request,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = utcnow()
    revoked_count = (
        db.query(RefreshToken)
        .filter(RefreshToken.user_id == current_user.id, RefreshToken.revoked_at.is_(None))
        .update({"revoked_at": now})
    )
    record_audit_log(
        db,
        action="LOGOUT_ALL_SESSIONS",
        target_type="user",
        target_id=current_user.id,
        actor=current_user,
        details={"revoked_sessions": revoked_count},
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"message": f"Revoked {revoked_count} active session(s)."}


@router.get("/sessions", response_model=list[SessionResponse])
def list_active_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    current_sid = getattr(current_user, "_current_session_id", None)
    sessions = (
        db.query(RefreshToken)
        .filter(
            RefreshToken.user_id == current_user.id,
            RefreshToken.revoked_at.is_(None),
            RefreshToken.expires_at > utcnow(),
        )
        .order_by(RefreshToken.last_used_at.desc())
        .all()
    )
    out = []
    for s in sessions:
        item = SessionResponse.model_validate(s)
        item.is_current = s.id == current_sid
        out.append(item)
    return out


@router.delete("/sessions/{session_id}")
def revoke_session(
    session_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    row = (
        db.query(RefreshToken)
        .filter(RefreshToken.id == session_id, RefreshToken.user_id == current_user.id)
        .first()
    )
    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")
    row.revoked_at = utcnow()
    db.commit()
    return {"message": "Session revoked."}


@router.post("/forgot-password", dependencies=[Depends(enforce_auth_rate_limit)])
def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    settings = get_settings()
    email = str(payload.email).strip().lower()
    user = db.query(User).filter(User.email == email).first()
    if not user:
        return {"message": "If an account exists for that email, password reset instructions have been sent."}

    otp, link_token = _issue_verification_token(
        db, user, purpose="password_reset", ttl_minutes=settings.PASSWORD_RESET_EXPIRE_MINUTES
    )
    delivery = email_service.send_password_reset_email(user.email, user.full_name, otp, link_token)
    record_audit_log(
        db,
        action="PASSWORD_RESET_REQUESTED",
        target_type="user",
        target_id=user.id,
        actor=user,
        ip_address=get_client_ip(request),
    )
    db.commit()

    return {
        "message": "If an account exists for that email, password reset instructions have been sent.",
        "email_provider": delivery.provider,
        "dev_reset_otp": otp if not settings.is_production and delivery.provider == "console" else None,
    }


@router.post("/reset-password", dependencies=[Depends(enforce_auth_rate_limit)])
def reset_password(
    payload: ResetPasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    email = str(payload.email).strip().lower()
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid reset request.")

    token_hash = hash_token(payload.otp_or_token.strip())
    token_row = (
        db.query(VerificationToken)
        .filter(
            VerificationToken.user_id == user.id,
            VerificationToken.purpose == "password_reset",
            ((VerificationToken.otp_hash == token_hash) | (VerificationToken.link_token_hash == token_hash)),
            VerificationToken.consumed_at.is_(None),
        )
        .first()
    )
    if not token_row or _ensure_utc(token_row.expires_at) < utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired password reset code.")

    token_row.consumed_at = utcnow()
    user.password_hash = hash_password(payload.new_password)
    user.failed_login_attempts = 0
    user.locked_until = None
    # Revoke all active refresh sessions upon password reset
    db.query(RefreshToken).filter(
        RefreshToken.user_id == user.id,
        RefreshToken.revoked_at.is_(None),
    ).update({"revoked_at": utcnow()})

    record_audit_log(
        db,
        action="PASSWORD_RESET_COMPLETED",
        target_type="user",
        target_id=user.id,
        actor=user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"message": "Password reset successfully. Please sign in with your new password."}
