import sys
import os
import tempfile
import pytest

# Isolate pytest runs onto a fresh temporary SQLite DB before importing app.main
os.environ.setdefault(
    "VANET_SQLITE_PATH",
    os.path.join(tempfile.gettempdir(), f"traffix_pytest_{os.getpid()}.db"),
)

# Ensure root backend dir and project root (`ai/` package) are in sys.path
backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
project_root = os.path.dirname(backend_dir)
for _p in (backend_dir, project_root):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from httpx import AsyncClient
from app.main import app


@pytest.fixture(scope="session")
def anyio_backend():
    return "asyncio"


@pytest.fixture
async def client():
    from httpx import ASGITransport
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as ac:
        yield ac
