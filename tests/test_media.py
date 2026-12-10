from pathlib import Path
import pytest
from fastapi.testclient import TestClient
from app.server import app


def test_media_asset_index_persists_and_omits_missing_files(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import register_asset, list_assets
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    image = uploads / "scene.png"
    image.write_bytes(b"image-data")
    registered = register_asset(str(image), "scene.png", "image/png", image.stat().st_size)
    assert registered["name"] == "scene.png"
    assert list_assets()[0]["file_path"] == str(image)
    image.unlink()
    assert list_assets() == []


def test_media_asset_index_rejects_paths_outside_upload_root(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import register_asset
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    outside = tmp_path / "outside.png"
    outside.write_bytes(b"not-in-library")
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    with pytest.raises(ValueError, match="inside"):
        register_asset(str(outside), "outside.png", "image/png", outside.stat().st_size)


def test_assets_api_requires_auth_and_returns_persistent_index(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "media-test-token")
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path / "uploads"))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    response = TestClient(app).get("/api/assets")
    assert response.status_code == 401
    upload = TestClient(app).post(
        "/assets/upload",
        headers={"Authorization": "Bearer media-test-token"},
        files={"file": ("fox.png", b"image-bytes", "image/png")},
    )
    assert upload.status_code == 200
    listed = TestClient(app).get(
        "/api/assets", headers={"Authorization": "Bearer media-test-token"}
    )
    assert listed.status_code == 200
    assert len(listed.json()) == 1
    assert listed.json()[0]["name"] == "fox.png"
