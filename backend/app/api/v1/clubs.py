import re
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_client_ip, get_current_user, require_roles
from app.db.session import get_db
from app.models.club import Category, Club, ClubMembership
from app.models.user import User, UserRole
from app.schemas.club import (
    CategoryCreate,
    CategoryResponse,
    ClubCreate,
    ClubResponse,
    ClubUpdate,
)
from app.services.audit_service import record_audit_log

router = APIRouter(tags=["Clubs & Categories"])


def _serialize_club(db: Session, club: Club, user: User) -> ClubResponse:
    member_count = db.query(ClubMembership).filter(ClubMembership.club_id == club.id).count()
    is_member = (
        db.query(ClubMembership)
        .filter(ClubMembership.club_id == club.id, ClubMembership.user_id == user.id)
        .first()
        is not None
    )
    return ClubResponse(
        id=club.id,
        name=club.name,
        short_code=club.short_code,
        description=club.description,
        category=club.category,
        department=club.department,
        coordinator_name=club.coordinator_name,
        faculty_advisor_id=club.faculty_advisor_id,
        meeting_schedule=club.meeting_schedule,
        is_verified=club.is_verified,
        is_active=club.is_active,
        member_count=member_count,
        is_member=is_member,
        created_at=club.created_at,
    )


@router.get("/categories", response_model=list[CategoryResponse])
def list_categories(
    scope: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Category).filter(Category.is_active.is_(True))
    if scope:
        q = q.filter((Category.scope == scope) | (Category.scope == "both"))
    return q.order_by(Category.name.asc()).all()


@router.post("/categories", response_model=CategoryResponse, status_code=status.HTTP_201_CREATED)
def create_category(
    payload: CategoryCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    slug = payload.slug or re.sub(r"[^a-z0-9]+", "-", payload.name.lower()).strip("-")
    if db.query(Category).filter((Category.slug == slug) | (Category.name == payload.name)).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Category already exists.")
    cat = Category(
        name=payload.name.strip(),
        slug=slug,
        scope=payload.scope,
        color_hex=payload.color_hex,
        icon_name=payload.icon_name,
    )
    db.add(cat)
    record_audit_log(
        db,
        action="CATEGORY_CREATED",
        target_type="category",
        target_id=cat.id,
        actor=current_user,
        details={"name": cat.name, "scope": cat.scope},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(cat)
    return cat


@router.delete("/categories/{category_id}")
def delete_category(
    category_id: str,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    cat = db.query(Category).filter(Category.id == category_id).first()
    if not cat:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Category not found.")
    db.delete(cat)
    record_audit_log(
        db,
        action="CATEGORY_DELETED",
        target_type="category",
        target_id=category_id,
        actor=current_user,
        details={"name": cat.name},
        ip_address=get_client_ip(request),
    )
    db.commit()
    return {"message": "Category deleted."}


@router.get("/clubs", response_model=list[ClubResponse])
def list_clubs(
    category: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Club).filter(Club.is_active.is_(True))
    if category and category.lower() != "all":
        q = q.filter(Club.category.ilike(category.strip()))
    if search and search.strip():
        term = f"%{search.strip()}%"
        q = q.filter(Club.name.ilike(term) | Club.description.ilike(term) | Club.department.ilike(term))
    clubs = q.order_by(Club.name.asc()).all()
    return [_serialize_club(db, c, current_user) for c in clubs]


@router.post("/clubs", response_model=ClubResponse, status_code=status.HTTP_201_CREATED)
def create_club(
    payload: ClubCreate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value, UserRole.FACULTY.value)),
    db: Session = Depends(get_db),
):
    if db.query(Club).filter(Club.name == payload.name.strip()).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Club with this name already exists.")
    club = Club(**payload.model_dump())
    db.add(club)
    db.flush()
    record_audit_log(
        db,
        action="CLUB_CREATED",
        target_type="club",
        target_id=club.id,
        actor=current_user,
        details={"name": club.name},
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(club)
    return _serialize_club(db, club, current_user)


@router.patch("/clubs/{club_id}", response_model=ClubResponse)
def update_club(
    club_id: str,
    payload: ClubUpdate,
    request: Request,
    current_user: User = Depends(require_roles(UserRole.ADMIN.value)),
    db: Session = Depends(get_db),
):
    club = db.query(Club).filter(Club.id == club_id).first()
    if not club:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Club not found.")
    for field, val in payload.model_dump(exclude_unset=True).items():
        setattr(club, field, val)
    record_audit_log(
        db,
        action="CLUB_UPDATED",
        target_type="club",
        target_id=club.id,
        actor=current_user,
        ip_address=get_client_ip(request),
    )
    db.commit()
    db.refresh(club)
    return _serialize_club(db, club, current_user)


@router.post("/clubs/{club_id}/membership")
def toggle_club_membership(
    club_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    club = db.query(Club).filter(Club.id == club_id, Club.is_active.is_(True)).first()
    if not club:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Club not found.")
    existing = (
        db.query(ClubMembership)
        .filter(ClubMembership.club_id == club_id, ClubMembership.user_id == current_user.id)
        .first()
    )
    if existing:
        db.delete(existing)
        db.commit()
        return {"joined": False, "message": f"Left {club.name}."}
    db.add(ClubMembership(club_id=club_id, user_id=current_user.id))
    db.commit()
    return {"joined": True, "message": f"Joined {club.name}."}
