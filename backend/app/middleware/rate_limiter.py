import time
from collections import defaultdict, deque
from fastapi import Request, Response, status
from starlette.middleware.base import BaseHTTPMiddleware
from app.core.config import settings
from app.core.logging import logger


class RateLimiterMiddleware(BaseHTTPMiddleware):
    """
    Fast low-latency sliding-window rate limiting middleware.
    Uses in-memory sliding window locally (zero DNS/Redis hang) so all API
    requests respond in sub-millisecond time during live VANET simulation.
    """

    def __init__(
        self,
        app,
        redis_url: str = settings.REDIS_URL,
        rate_limit: int = 200,
        window_seconds: int = 60,
    ):
        super().__init__(app)
        self.redis_url = redis_url
        self.rate_limit = rate_limit
        self.window_seconds = window_seconds
        self._hits: dict[str, deque[float]] = defaultdict(deque)

    async def dispatch(self, request: Request, call_next) -> Response:
        # Exclude CORS preflight and diagnostics from rate limiting
        if request.method == "OPTIONS" or request.url.path in [
            "/",
            "/health",
            "/ping",
            "/version",
            "/database",
            "/docs",
            "/openapi.json",
        ]:
            return await call_next(request)

        client_ip = request.client.host if request.client else "unknown"
        key = f"{client_ip}:{request.url.path}"
        now = time.time()
        cutoff = now - self.window_seconds

        bucket = self._hits[key]
        while bucket and bucket[0] < cutoff:
            bucket.popleft()

        if len(bucket) >= self.rate_limit:
            logger.warning(f"Rate limit hit: IP {client_ip} on path {request.url.path}")
            return Response(
                content="Too Many Requests. Rate limit exceeded.",
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                media_type="text/plain",
            )

        bucket.append(now)
        return await call_next(request)
