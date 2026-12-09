from fastapi.testclient import TestClient
from app.server import app

def test_health():
    response = TestClient(app).get("/health")
    assert response.status_code == 200
    assert response.json()["ok"] is True
