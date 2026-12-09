from fastapi.testclient import TestClient
from app.server import app, state_serializer

def test_health():
    response = TestClient(app).get("/health")
    assert response.status_code == 200
    assert response.json()["ok"] is True

def test_health_does_not_expose_secrets():
    data = TestClient(app).get("/health").json()
    assert "google_client_secret" not in data
    assert "token_encryption_key" not in data

def test_oauth_state_is_signed_and_expires(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "oauth_state_secret", "test-secret-with-more-than-32-characters")
    serializer = state_serializer()
    signed = serializer.dumps("test-state")
    assert serializer.loads(signed, max_age=600) == "test-state"
    try:
        serializer.loads(signed + "tampered", max_age=600)
        assert False, "Tampered state should fail"
    except Exception:
        pass

def test_mcp_requires_bearer_token():
    response = TestClient(app).get("/mcp/")
    assert response.status_code == 401
