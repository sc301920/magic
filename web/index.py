import json
import redis

redis_client = redis.Redis(
    host="192.168.1.105",
    port=5000,
    db=0,
    decode_responses=True,
)

data = {
    "upCount": 2367,
    "downCount": 1842,
    "turnover": 1_258_000_000_000,
}

redis_client.set(
    "dashboard:market_breadth",
    json.dumps(data, ensure_ascii=False),
    ex=60,
)