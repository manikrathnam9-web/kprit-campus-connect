from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.core.security import hash_password, verify_password
from app.db.session import get_db
from app.models.notification import DeviceToken, NotificationPreference
from app.models.user import User
from app.schemas.user import (
    ChangePasswordRequest,
    DeviceTokenRegisterRequest,
    NotificationPreferenceSchema,
    UserDetailResponse,
    UserProfileUpdate,
)

router = APIRouter(prefix="/users", tags=["Users & Profile"])


@router.get("/me", response_model=UserDetailResponse)
def get_me(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    prefs = (
        db.query(NotificationPreference)
        .filter(NotificationPreference.user_id == current_user.id)
        .first()
    )
    if not prefs:
        prefs = NotificationPreference(user_id=current_user.id)
        db.add(prefs)
        db.commit()
        db.refresh(prefs)
    data = UserDetailResponse.model_validate(current_user)
    data.preferences = NotificationPreferenceSchema.model_validate(prefs)
    return data


@router.patch("/me", response_model=UserDetailResponse)
def update_profile(
    payload: UserProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(current_user, field, value)
    db.commit()
    db.refresh(current_user)
    return get_me(current_user, db)


@router.post("/me/change-password")
def change_password(
    payload: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not verify_password(payload.current_password, current_user.password_hash):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Current password is incorrect.")
    current_user.password_hash = hash_password(payload.new_password)
    db.commit()
    return {"message": "Password updated successfully."}


@router.get("/me/preferences", response_model=NotificationPreferenceSchema)
def get_preferences(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    prefs = (
        db.query(NotificationPreference)
        .filter(NotificationPreference.user_id == current_user.id)
        .first()
    )
    if not prefs:
        prefs = NotificationPreference(user_id=current_user.id)
        db.add(prefs)
        db.commit()
        db.refresh(prefs)
    return prefs


@router.put("/me/preferences", response_model=NotificationPreferenceSchema)
def update_preferences(
    payload: NotificationPreferenceSchema,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    prefs = (
        db.query(NotificationPreference)
        .filter(NotificationPreference.user_id == current_user.id)
        .first()
    )
    if not prefs:
        prefs = NotificationPreference(user_id=current_user.id)
        db.add(prefs)
    for field, val in payload.model_dump().items():
        setattr(prefs, field, val)
    db.commit()
    db.refresh(prefs)
    return prefs


@router.post("/me/device-tokens", status_code=status.HTTP_201_CREATED)
def register_device_token(
    payload: DeviceTokenRegisterRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    existing = db.query(DeviceToken).filter(DeviceToken.token == payload.token).first()
    if existing:
        existing.user_id = current_user.id
        existing.platform = payload.platform
        existing.is_active = True
    else:
        db.add(DeviceToken(user_id=current_user.id, token=payload.token, platform=payload.platform))
    db.commit()
    return {"message": "Device push token registered."}


@router.delete("/me/device-tokens")
def unregister_device_token(
    token: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    updated = (
        db.query(DeviceToken)
        .filter(DeviceToken.user_id == current_user.id, DeviceToken.token == token)
        .update({"is_active": False})
    )
    db.commit()
    return {"deactivated": updated}
