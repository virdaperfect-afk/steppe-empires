from fastapi.testclient import TestClient
from app.server import app, state_serializer
from itsdangerous import BadSignature
import pytest


def test_health():
    response = TestClient(app).get("/health")
    assert response.status_code == 200
    assert response.json()["ok"] is True


def test_health_does_not_expose_secrets():
    data = TestClient(app).get("/health").json()
    assert "google_client_secret" not in data
    assert "token_encryption_key" not in data
    assert "mcp_bearer_token" not in data


def test_oauth_state_is_signed_and_tamper_resistant(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "oauth_state_secret", "test-secret-with-more-than-32-characters")
    serializer = state_serializer()
    signed = serializer.dumps("test-state")
    assert serializer.loads(signed, max_age=600) == "test-state"
    with pytest.raises(BadSignature):
        serializer.loads(signed + "tampered", max_age=600)


def test_oauth_callback_requires_matching_browser_cookie(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "oauth_state_secret", "test-secret-with-more-than-32-characters")
    state = state_serializer().dumps("test-state")
    response = TestClient(app).get(
        "/oauth/callback", params={"code": "not-used", "state": state}
    )
    assert response.status_code == 400
    assert "browser session mismatch" in response.json()["detail"]


def test_mcp_requires_bearer_token(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    response = TestClient(app).get("/mcp/")
    assert response.status_code == 401


def test_mcp_accepts_configured_bearer_token(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    response = TestClient(app).get("/mcp/", headers={"Authorization": "Bearer test-token"})
    assert response.status_code != 401
