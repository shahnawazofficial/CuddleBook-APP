import time
from collections import defaultdict
from fastapi import HTTPException, status

class InMemoryRateLimiter:
    def __init__(self, requests_limit: int = 15, window_seconds: int = 60):
        self.requests_limit = requests_limit
        self.window_seconds = window_seconds
        # Maps user_id -> list of timestamps
        self.requests = defaultdict(list)

    def check_rate_limit(self, user_id: int):
        now = time.time()
        cutoff = now - self.window_seconds
        # Filter out old requests outside the rolling window
        self.requests[user_id] = [t for t in self.requests[user_id] if t > cutoff]
        
        if len(self.requests[user_id]) >= self.requests_limit:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many AI assistant requests. Please try again in a minute."
            )
        self.requests[user_id].append(now)

# Create a global instance for AI requests
ai_rate_limiter = InMemoryRateLimiter(requests_limit=15, window_seconds=60)
