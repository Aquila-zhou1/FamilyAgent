"""In-memory rate limit for the endpoints that call the paid model.

Off unless RATE_LIMIT_PER_MINUTE / RATE_LIMIT_PER_DAY are set above 0.
The counters live in one process, so each web replica counts separately.
"""

import time
from collections import defaultdict, deque

from fastapi import HTTPException, Request

from familyagent.config import config

_minute: dict[str, deque] = defaultdict(deque)
_day = {"date": "", "count": 0}


def limit_model_calls(request: Request) -> None:
    per_minute, per_day = config.RATE_LIMIT_PER_MINUTE, config.RATE_LIMIT_PER_DAY
    now = time.time()
    if per_minute > 0:
        # The last X-Forwarded-For entry is the one our own proxy added.
        forwarded = request.headers.get("x-forwarded-for", "").split(",")[-1].strip()
        client = forwarded or (request.client.host if request.client else "unknown")
        recent = _minute[client]
        while recent and now - recent[0] > 60:
            recent.popleft()
        if len(recent) >= per_minute:
            raise HTTPException(429, "Too many questions, please wait a minute.")
        recent.append(now)
    if per_day > 0:
        today = time.strftime("%Y-%m-%d", time.gmtime(now))
        if _day["date"] != today:
            _day.update(date=today, count=0)
        if _day["count"] >= per_day:
            raise HTTPException(429, "Daily question limit reached.")
        _day["count"] += 1
