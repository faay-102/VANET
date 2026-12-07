from fastapi import APIRouter, HTTPException, status
from app.database.persistence import check_db_health

router = APIRouter()


@router.get("/health")
async def health_check():
    """Returns general system operational status."""
    db_info = check_db_health()
    return {
        "status": "healthy",
        "database": db_info["backend"],
        "persisted_counts": db_info["persisted_counts"],
    }


@router.get("/ping")
async def ping_pong():
    """Ping-pong test for network latency analysis."""
    return "pong"


@router.get("/version")
async def get_version():
    """Returns the current software version."""
    return {
        "version": "1.0.0",
        "environment": "production-ready",
        "persistence": "SQLite WAL Relational Store",
    }


@router.get("/database")
async def test_database_connection():
    """Validates live persistent database connectivity and returns persisted table counts."""
    try:
        return check_db_health()
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Database verification failure: {str(e)}",
        )
