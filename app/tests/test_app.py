import redis

import app as app_module

client = app_module.app.test_client()


def test_healthz():
    response = client.get("/healthz")
    assert response.status_code == 200


def test_index_works_when_redis_is_down(monkeypatch):
    class BrokenRedis:
        def incr(self, key):
            raise redis.ConnectionError("redis is down")

    monkeypatch.setattr(app_module, "cache", BrokenRedis())
    response = client.get("/")
    assert response.status_code == 200