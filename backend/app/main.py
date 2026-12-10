from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.config import get_settings
from app.core.rate_limit import enforce_api_rate_limit
from app.db.base import Base
from app.db.seed import seed_demo_data
from app.db.session import SessionLocal, engine
import app.models  # noqa: F401  -- ensure all ORM models are registered on Base


@asynccontextmanager
async def lifespan(app: FastAPI):
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        seed_demo_data(db)
    finally:
        db.close()
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title=settings.APP_NAME,
        version="1.0.0",
        description="Production API for KPRIT Campus Connect (Student, Faculty & Admin Portal)",
        lifespan=lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    app.include_router(
        api_router,
        prefix=settings.API_V1_PREFIX,
        dependencies=[Depends(enforce_api_rate_limit)],
    )

    @app.get("/health", tags=["Health"])
    def health_check():
        return {
            "status": "ok",
            "app": settings.APP_NAME,
            "environment": settings.APP_ENV,
            "demo_seed_enabled": settings.DEMO_SEED_ENABLED and not settings.is_production,
        }

    return app


app = create_app()
