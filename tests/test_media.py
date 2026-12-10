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


def test_downloaded_generated_media_is_registered_in_library(monkeypatch, tmp_path):
    from contextlib import contextmanager
    from app.config import settings
    from app.fal_provider import download_generated_asset
    from app.media import list_assets

    uploads = tmp_path / "uploads"
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))

    class FakeResponse:
        headers = {"content-type": "image/png", "content-length": "10"}

        def raise_for_status(self):
            return None

        def iter_bytes(self, chunk_size):
            yield b"generated!"

    @contextmanager
    def fake_stream(*args, **kwargs):
        yield FakeResponse()

    monkeypatch.setattr("app.fal_provider.httpx.stream", fake_stream)
    result = download_generated_asset("https://fal.media/files/generated.png")

    assert result["downloaded"] is True
    assert result["media_type"] == "image/png"
    assert Path(result["file_path"]).is_file()
    assets = list_assets()
    assert len(assets) == 1
    assert assets[0]["file_path"] == result["file_path"]
    assert assets[0]["name"].startswith("fal-generated-")


def test_assets_api_download_requires_auth_and_only_serves_indexed_files(monkeypatch, tmp_path):
    from app.config import settings
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "mcp_bearer_token", "download-test-token")
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    client = TestClient(app)
    uploaded = client.post(
        "/assets/upload",
        headers={"Authorization": "Bearer download-test-token"},
        files={"file": ("scene.png", b"image-bytes", "image/png")},
    )
    assert uploaded.status_code == 200
    file_path = uploaded.json()["file_path"]

    assert client.get("/api/assets/download", params={"file_path": file_path}).status_code == 401
    response = client.get(
        "/api/assets/download",
        params={"file_path": file_path},
        headers={"Authorization": "Bearer download-test-token"},
    )
    assert response.status_code == 200
    assert response.content == b"image-bytes"
    assert response.headers["content-type"].startswith("image/png")

    outside = tmp_path / "outside.png"
    outside.write_bytes(b"private")
    rejected = client.get(
        "/api/assets/download",
        params={"file_path": str(outside)},
        headers={"Authorization": "Bearer download-test-token"},
    )
    assert rejected.status_code == 404



def test_rendered_video_is_registered_in_media_library(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import list_assets
    import app.server as server_module

    uploads = tmp_path / "uploads"
    rendered = uploads / "rendered"
    rendered.mkdir(parents=True)
    monkeypatch.setattr(settings, "mcp_bearer_token", "render-test-token")
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))

    first = uploads / "one.png"
    second = uploads / "two.png"
    first.write_bytes(b"image-one")
    second.write_bytes(b"image-two")
    output = rendered / "episode.mp4"

    captured = {}
    def fake_render(image_paths, durations, audio_path=None, subtitles_srt=None):
        captured["subtitles_srt"] = subtitles_srt
        output.write_bytes(b"rendered-mp4")
        return {
            "rendered": True, "file_path": str(output),
            "duration_seconds": 10, "scene_count": 2,
            "resolution": "1280x720", "format": "mp4",
            "audio_included": False,
        }

    monkeypatch.setattr(server_module, "render_slideshow", fake_render)
    response = TestClient(app).post(
        "/api/render/slideshow",
        headers={"Authorization": "Bearer render-test-token"},
        json={
            "image_paths": [str(first), str(second)],
            "scene_durations": [5, 5],
            "subtitles_srt": "1\\n00:00:00,000 --> 00:00:05,000\\nПривет!",
        },
    )

    assert response.status_code == 200
    assert captured["subtitles_srt"] == "1\\n00:00:00,000 --> 00:00:05,000\\nПривет!"
    assert response.json()["asset"]["media_type"] == "video/mp4"
    assert response.json()["asset"]["size_bytes"] == len(b"rendered-mp4")
    assets = list_assets()
    assert len(assets) == 1
    assert assets[0]["file_path"] == str(output)
    assert assets[0]["name"] == "episode.mp4"
