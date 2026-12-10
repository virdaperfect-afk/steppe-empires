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
    def fake_render(image_paths, durations, audio_path=None, subtitles_srt=None, transition="cut", aspect_ratio="landscape"):
        captured["subtitles_srt"] = subtitles_srt
        captured["aspect_ratio"] = aspect_ratio
        captured["transition"] = transition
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
            "subtitles_srt": "1\n00:00:00,000 --> 00:00:05,000\nПривет!",
        },
    )

    assert response.status_code == 200
    assert captured["subtitles_srt"] == "1\n00:00:00,000 --> 00:00:05,000\nПривет!"
    assert response.json()["asset"]["media_type"] == "video/mp4"
    assert response.json()["asset"]["size_bytes"] == len(b"rendered-mp4")
    assets = list_assets()
    assert len(assets) == 1
    assert assets[0]["file_path"] == str(output)
    assert assets[0]["name"] == "episode.mp4"


def test_renderer_burns_srt_into_mp4_and_cleans_temporary_file(monkeypatch, tmp_path):
    import subprocess
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")
    captured = {}

    def fake_run(command, **kwargs):
        captured["command"] = command
        subtitle_filter = next(arg for arg in command if "subtitles=filename=" in arg)
        subtitle_name = subtitle_filter.split("subtitles=filename='", 1)[1].split("':", 1)[0]
        captured["subtitle_path"] = Path(subtitle_name.replace("\\:", ":").replace("\\\\", "\\"))
        captured["subtitle_text"] = captured["subtitle_path"].read_text(encoding="utf-8")
        Path(command[-1]).write_bytes(b"mp4-data")
        return subprocess.CompletedProcess(command, 0, "", "")

    monkeypatch.setattr(renderer.subprocess, "run", fake_run)
    srt = "1\n00:00:00,000 --> 00:00:05,000\nПривет, мир!\n"
    result = renderer.render_slideshow(
        [str(image) for image in images], [5, 5], subtitles_srt=srt
    )

    assert result["rendered"] is True
    assert "subtitles=filename=" in next(arg for arg in captured["command"] if "subtitles=filename=" in arg)
    assert captured["subtitle_text"] == srt
    assert not captured["subtitle_path"].exists()
    assert Path(result["file_path"]).read_bytes() == b"mp4-data"


def test_render_output_is_removed_if_media_index_registration_fails(monkeypatch, tmp_path):
    import app.server as server

    output = tmp_path / "rendered.mp4"
    output.write_bytes(b"rendered-video")
    monkeypatch.setattr(
        server, "render_slideshow",
        lambda *args: {"rendered": True, "file_path": str(output)},
    )

    def fail_registration(*args):
        raise RuntimeError("database temporarily unavailable")

    monkeypatch.setattr(server, "register_asset", fail_registration)
    with pytest.raises(RuntimeError, match="database temporarily unavailable"):
        server.render_and_register_slideshow([], [])

    assert not output.exists()


def test_renderer_fades_background_audio_in_and_out(monkeypatch, tmp_path):
    import subprocess
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")
    audio = uploads / "music.mp3"
    audio.write_bytes(b"audio")
    captured = {}

    def fake_run(command, **kwargs):
        captured["command"] = command
        Path(command[-1]).write_bytes(b"mp4-data")
        return subprocess.CompletedProcess(command, 0, "", "")

    monkeypatch.setattr(renderer.subprocess, "run", fake_run)
    result = renderer.render_slideshow(
        [str(image) for image in images], [5, 5], audio_path=str(audio)
    )

    assert result["rendered"] is True
    assert "-af" in captured["command"]
    audio_filter = captured["command"][captured["command"].index("-af") + 1]
    assert "afade=t=in:st=0:d=2.000" in audio_filter
    assert "afade=t=out:st=8.000:d=2.000" in audio_filter


def test_renderer_rejects_invalid_srt_timestamps_and_cues(monkeypatch, tmp_path):
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")

    invalid_documents = [
        "1\n00:00:08,000 --> 00:00:05,000\nBackwards cue\n",
        "1\n00:00:60,000 --> 00:00:61,000\nInvalid seconds\n",
        "1\n00:00:00,000 --> 00:00:11,000\nBeyond ten-second video\n",
        "1\n00:00:00,000 --> 00:00:01,000\nFirst cue\n\n3\n00:00:01,000 --> 00:00:02,000\nSkipped index\n",
        "1\n00:00:00,000 --> 00:00:01,000\n   \n",
    ]
    for document in invalid_documents:
        with pytest.raises(ValueError):
            renderer.render_slideshow(
                [str(image) for image in images], [5, 5],
                subtitles_srt=document,
            )


def test_renderer_rejects_malformed_srt_before_ffmpeg(monkeypatch, tmp_path):
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")
    with pytest.raises(ValueError, match="valid SRT"):
        renderer.render_slideshow(
            [str(image) for image in images], [5, 5],
            subtitles_srt="This is not an SRT subtitle file",
        )



def test_production_subtitles_endpoint_generates_timed_srt(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item, update_content_item

    monkeypatch.setattr(settings, "mcp_bearer_token", "subtitle-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    item = create_content_item("Урок дружбы", "История о помощи другу")
    update_content_item(item["id"], script="Маленький лис помогает другу.\n\nВместе они узнают новое и становятся друзьями.")

    client = TestClient(app)
    unauthorized = client.post("/api/production/subtitles", json={"item_id": item["id"]})
    assert unauthorized.status_code == 401

    response = client.post(
        "/api/production/subtitles",
        headers={"Authorization": "Bearer subtitle-test-token"},
        json={"item_id": item["id"], "target_duration_seconds": 60},
    )
    assert response.status_code == 200
    result = response.json()
    assert result["status"] == "generated"
    assert result["caption_count"] == 2
    assert result["target_duration_seconds"] == 60
    assert "00:00:00,000 -->" in result["subtitles_srt"]
    assert "00:01:00,000" in result["subtitles_srt"]
    assert "Маленький лис помогает другу." in result["subtitles_srt"]


def test_production_subtitles_endpoint_rejects_missing_script(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item

    monkeypatch.setattr(settings, "mcp_bearer_token", "subtitle-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    item = create_content_item("Пустой выпуск", "Без сценария")
    response = TestClient(app).post(
        "/api/production/subtitles",
        headers={"Authorization": "Bearer subtitle-test-token"},
        json={"item_id": item["id"]},
    )
    assert response.status_code == 400


def test_renderer_fade_transition_builds_xfade_graph_and_adjusts_duration(monkeypatch, tmp_path):
    import subprocess
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    images = [uploads / "one.png", uploads / "two.png", uploads / "three.png"]
    for image in images:
        image.write_bytes(b"image")
    captured = {}

    def fake_run(command, **kwargs):
        captured["command"] = command
        Path(command[-1]).write_bytes(b"mp4-data")
        return subprocess.CompletedProcess(command, 0, "", "")

    monkeypatch.setattr(renderer.subprocess, "run", fake_run)
    result = renderer.render_slideshow(
        [str(image) for image in images], [5, 6, 7], transition="fade"
    )

    graph = command_graph = captured["command"][captured["command"].index("-filter_complex") + 1]
    assert graph.count("xfade=transition=fade") == 2
    assert "settb=AVTB,setpts=PTS-STARTPTS,fps=30" in graph
    assert "offset=4.400" in graph
    assert "offset=9.800" in graph
    assert result["duration_seconds"] == 16.8
    assert result["transition"] == "fade"


def test_renderer_rejects_unknown_transition_and_server_validates_transition(monkeypatch):
    import app.renderer as renderer
    from app.config import settings
    monkeypatch.setattr(settings, "upload_dir", "/tmp/virda-render-transition-test")
    with pytest.raises(ValueError, match="Transition"):
        renderer.render_slideshow([], [], transition="wipe")

    monkeypatch.setattr(settings, "mcp_bearer_token", "transition-test-token")
    response = TestClient(app).post(
        "/api/render/slideshow",
        headers={"Authorization": "Bearer transition-test-token"},
        json={"image_paths": [], "scene_durations": [], "transition": "wipe"},
    )
    assert response.status_code == 400


def test_renderer_supports_portrait_and_square_aspect_ratios(monkeypatch, tmp_path):
    import subprocess
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")
    captured = {}

    def fake_run(command, **kwargs):
        captured["command"] = command
        Path(command[-1]).write_bytes(b"mp4-data")
        return subprocess.CompletedProcess(command, 0, "", "")

    monkeypatch.setattr(renderer.subprocess, "run", fake_run)
    result = renderer.render_slideshow(
        [str(image) for image in images], [5, 5], aspect_ratio="portrait"
    )

    graph = captured["command"][captured["command"].index("-vf") + 1]
    assert "scale=720:1280" in graph
    assert "pad=720:1280" in graph
    assert result["resolution"] == "720x1280"
    assert result["aspect_ratio"] == "portrait"


def test_renderer_rejects_unknown_aspect_ratio():
    import app.renderer as renderer
    with pytest.raises(ValueError, match="Aspect ratio"):
        renderer.render_slideshow([], [], aspect_ratio="ultrawide")


def test_renderer_uses_bundled_ffmpeg_when_system_binary_is_missing(monkeypatch, tmp_path):
    import subprocess
    import sys
    import types
    import app.renderer as renderer
    from app.config import settings

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    images = [uploads / "one.png", uploads / "two.png"]
    for image in images:
        image.write_bytes(b"image")
    monkeypatch.setattr(renderer.shutil, "which", lambda name: None)
    bundled = tmp_path / "bundled-ffmpeg"
    monkeypatch.setitem(sys.modules, "imageio_ffmpeg",
                        types.SimpleNamespace(get_ffmpeg_exe=lambda: str(bundled)))
    captured = {}

    def fake_run(command, **kwargs):
        captured["command"] = command
        Path(command[-1]).write_bytes(b"mp4-data")
        return subprocess.CompletedProcess(command, 0, "", "")

    monkeypatch.setattr(renderer.subprocess, "run", fake_run)
    result = renderer.render_slideshow([str(p) for p in images], [5, 5])

    assert captured["command"][0] == str(bundled)
    assert result["rendered"] is True

# Regression coverage is run by the repository CI on every main-branch push.



def test_content_and_media_databases_use_wal_and_wait_for_short_locks(monkeypatch, tmp_path):
    import sqlite3
    from app.config import settings
    from app.content import connect as content_connect
    from app.media import _connect as media_connect

    database = tmp_path / "virda.sqlite3"
    monkeypatch.setattr(settings, "database_file", str(database))

    with content_connect() as db:
        assert db.execute("PRAGMA journal_mode").fetchone()[0].lower() == "wal"
        assert db.execute("PRAGMA synchronous").fetchone()[0] == 2
        assert db.execute("PRAGMA busy_timeout").fetchone()[0] == 15000

    with media_connect() as db:
        assert db.execute("PRAGMA journal_mode").fetchone()[0].lower() == "wal"
        assert db.execute("PRAGMA synchronous").fetchone()[0] == 2
        assert db.execute("PRAGMA busy_timeout").fetchone()[0] == 15000

    # A second connection can read committed planner data while the app uses WAL.
    with sqlite3.connect(database) as check:
        assert check.execute("SELECT COUNT(*) FROM content_items").fetchone()[0] == 0



def test_database_adapter_persists_secrets_in_sqlite(monkeypatch, tmp_path):
    from app.config import settings
    from app.database import database_backend, load_secret, save_secret

    monkeypatch.setattr(settings, "database_url", "")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))

    assert database_backend() == "sqlite"
    save_secret("google_oauth_credentials", "encrypted-token-value", "2026-12-10T00:00:00+00:00")
    assert load_secret("google_oauth_credentials") == "encrypted-token-value"
    assert load_secret("missing") is None


def test_database_adapter_uses_postgresql_mode_when_configured(monkeypatch):
    from app.config import settings
    from app.database import database_backend

    monkeypatch.setattr(settings, "database_url", "postgresql://user:pass@example.test/db")
    assert database_backend() == "postgresql"


def test_r2_media_assets_persist_and_materialize_for_local_tools(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import register_asset, list_assets, delete_asset
    from app.object_storage import materialize, storage_backend

    uploads = tmp_path / "uploads"
    uploads.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "database_url", "")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    monkeypatch.setattr(settings, "object_storage_endpoint_url", "https://account.r2.cloudflarestorage.com")
    monkeypatch.setattr(settings, "object_storage_bucket", "virda-test")
    monkeypatch.setattr(settings, "object_storage_access_key_id", "test-access")
    monkeypatch.setattr(settings, "object_storage_secret_access_key", "test-secret")

    objects = {}
    class FakeS3:
        def upload_file(self, local_path, bucket, key):
            objects[(bucket, key)] = Path(local_path).read_bytes()

        def download_file(self, bucket, key, destination):
            Path(destination).write_bytes(objects[(bucket, key)])

        def delete_object(self, Bucket, Key):
            objects.pop((Bucket, Key), None)

    import app.object_storage as storage
    monkeypatch.setattr(storage, "client", lambda: FakeS3())

    source = uploads / "scene.png"
    source.write_bytes(b"scene-data")
    asset = register_asset(str(source), "scene.png", "image/png", source.stat().st_size)

    assert storage_backend() == "cloudflare_r2"
    assert asset["file_path"].startswith("r2://virda-test/virda/media/")
    assert not source.exists()
    assert list_assets()[0]["file_path"] == asset["file_path"]

    with materialize(asset["file_path"]) as local_copy:
        assert Path(local_copy).read_bytes() == b"scene-data"

    assert delete_asset(asset["file_path"])["deleted"] is True
    assert list_assets() == []
    assert objects == {}


def test_remote_asset_download_streams_from_r2_with_auth(monkeypatch, tmp_path):
    import app.server as server
    from app.config import settings

    monkeypatch.setattr(settings, "mcp_bearer_token", "r2-download-token")
    remote_path = "r2://virda-test/virda/media/scene.png"
    monkeypatch.setattr(server, "list_assets", lambda: [{
        "file_path": remote_path, "name": "сцена.png",
        "media_type": "image/png", "size_bytes": 10,
        "created_at": "2026-12-10T00:00:00+00:00",
    }])

    class FakeBody:
        def __init__(self):
            self.parts = [b"scene-", b"bytes"]
            self.closed = False

        def read(self, size):
            return self.parts.pop(0) if self.parts else b""

        def close(self):
            self.closed = True

    body = FakeBody()
    monkeypatch.setattr(server, "open_remote", lambda path: body)
    client = TestClient(app)

    assert client.get("/api/assets/download", params={"file_path": remote_path}).status_code == 401
    response = client.get(
        "/api/assets/download",
        params={"file_path": remote_path},
        headers={"Authorization": "Bearer r2-download-token"},
    )
    assert response.status_code == 200
    assert response.content == b"scene-bytes"
    assert response.headers["content-type"].startswith("image/png")
    assert body.closed
