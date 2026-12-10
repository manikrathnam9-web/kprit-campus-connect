from fastapi import APIRouter

from app.api.v1 import (
    admin,
    announcements,
    auth,
    calendar,
    clubs,
    events,
    faculty,
    notifications,
    submissions,
    users,
)

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(users.router)
api_router.include_router(events.router)
api_router.include_router(announcements.router)
api_router.include_router(calendar.router)
api_router.include_router(clubs.router)
api_router.include_router(submissions.router)
api_router.include_router(notifications.router)
api_router.include_router(faculty.router)
api_router.include_router(admin.router)
