from pathlib import Path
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


def test_media_upload_requires_auth(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    response = TestClient(app).post(
        "/media/upload", files={"file": ("sample.mp4", b"video", "video/mp4")}
    )
    assert response.status_code == 401


def test_media_upload_saves_video_safely(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    monkeypatch.setattr(settings, "max_upload_bytes", 100)
    response = TestClient(app).post(
        "/media/upload",
        headers={"Authorization": "Bearer test-token"},
        files={"file": ("../../unsafe.mp4", b"video-data", "video/mp4")},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["uploaded"] is True
    assert data["size_bytes"] == 10
    from pathlib import Path
    saved = Path(data["file_path"])
    assert saved.parent == tmp_path
    assert saved.is_file()


def test_media_upload_rejects_oversize(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    monkeypatch.setattr(settings, "max_upload_bytes", 4)
    response = TestClient(app).post(
        "/media/upload",
        headers={"Authorization": "Bearer test-token"},
        files={"file": ("sample.mp4", b"12345", "video/mp4")},
    )
    assert response.status_code == 413
    assert list(tmp_path.iterdir()) == []


def test_video_processing_status_returns_youtube_state(monkeypatch):
    from app.youtube import video_processing_status
    class Request:
        def execute(self):
            return {"items": [{"id": "abcdefghijk", "snippet": {"title": "Test upload"},
                "status": {"privacyStatus": "private", "uploadStatus": "processed"},
                "processingDetails": {"processingStatus": "succeeded",
                                      "processingProgress": {"partsProcessed": "10", "partsTotal": "10"}}}]}
    class Videos:
        def list(self, **kwargs):
            assert kwargs["id"] == "abcdefghijk"
            return Request()
    class YouTube:
        def videos(self):
            return Videos()
    monkeypatch.setattr("app.youtube.client", lambda: YouTube())
    result = video_processing_status("abcdefghijk")
    assert result["found"] is True
    assert result["privacy_status"] == "private"
    assert result["processing_status"] == "succeeded"


def test_video_processing_status_rejects_invalid_id():
    from app.youtube import video_processing_status
    with pytest.raises(ValueError):
        video_processing_status("not-a-valid-id")


def test_content_plan_create_list_update(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item, list_content_items, update_content_item
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    created = create_content_item("Почему у жирафа длинная шея?", "Познавательный ролик")
    assert created["status"] == "idea"
    assert list_content_items()[0]["id"] == created["id"]
    updated = update_content_item(created["id"], status="ready", script="Привет, друзья!")
    assert updated["updated"] is True
    assert updated["item"]["status"] == "ready"
    assert updated["item"]["script"] == "Привет, друзья!"


def test_content_plan_validates_status_and_title(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item, list_content_items
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    with pytest.raises(ValueError): create_content_item(" ")
    with pytest.raises(ValueError): list_content_items("published")


def test_content_plan_missing_item(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import update_content_item
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    assert update_content_item("missing", status="ready")["updated"] is False


def test_script_review_flags_and_word_count():
    from app.production import review_child_script
    result = review_child_script("Друзья помогают", " ".join(["Слова"] * 20) + " кошмар")
    assert result["word_count"] == 21
    assert result["review_status"] == "needs_human_review"
    assert any(flag["category"] == "fear" for flag in result["flags"])


def test_scene_plan_splits_script_and_allocates_duration():
    from app.production import build_scene_plan
    result = build_scene_plan("Урок дружбы", "Друзья помогают друг другу.\n\nВместе учимся новому.", 90)
    assert result["scene_count"] == 2
    assert sum(scene["estimated_seconds"] for scene in result["scenes"]) == 90
    assert result["status"] == "planning_only"


def test_scene_plan_rejects_bad_duration():
    from app.production import build_scene_plan
    with pytest.raises(ValueError):
        build_scene_plan("Заголовок", "Текст сценария", 10)


def test_youtube_upload_rejects_file_outside_upload_directory(monkeypatch, tmp_path):
    from app.config import settings
    from app.youtube import upload_private
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    external_file = tmp_path / "outside.mp4"
    external_file.write_bytes(b"fake-video")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    with pytest.raises(ValueError, match="authenticated media upload"):
        upload_private(str(external_file), "Test", "Description")


def test_production_package_contains_storyboards_voiceover_and_srt():
    from app.production import build_production_package
    script = "Друзья помогают друг другу.\n\nВместе учимся новому."
    result = build_production_package("Урок дружбы", script, 90)
    assert result["status"] == "ready_for_external_production"
    assert result["generation_status"] == "not_generated"
    assert len(result["storyboards"]) == 2
    assert " --> " in result["subtitles_srt"]
    assert result["storyboards"][0]["voiceover_text"].startswith("Друзья")


def test_media_provider_status_is_safe_and_disabled_by_default(monkeypatch):
    from app.config import settings
    from app.providers import media_provider_status
    monkeypatch.setattr(settings, "video_provider", "none")
    monkeypatch.setattr(settings, "tts_provider", "none")
    monkeypatch.setattr(settings, "video_api_key", "")
    monkeypatch.setattr(settings, "tts_api_key", "")
    result = media_provider_status()
    assert result["video"]["status"] == "disabled"
    assert result["text_to_speech"]["status"] == "disabled"
    assert result["generation_enabled"] is False
    assert result["billable_jobs_started"] is False


def test_fal_provider_status_requires_explicit_enablement(monkeypatch):
    from app.config import settings
    from app.providers import media_provider_status
    monkeypatch.setattr(settings, "fal_api_key", "test-key")
    monkeypatch.setattr(settings, "fal_generation_enabled", False)
    result = media_provider_status()
    assert result["video"]["adapter_implemented"] is True
    assert result["video"]["configured"] is True
    assert result["video"]["ready"] is False
    assert result["generation_enabled"] is False
    assert result["billable_jobs_started"] is False


def test_renderer_rejects_images_outside_upload_directory(monkeypatch, tmp_path):
    from app.config import settings
    from app.renderer import render_slideshow
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    outside = tmp_path / "outside.png"
    outside.write_bytes(b"not-an-image")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    with pytest.raises(ValueError, match="inside the configured upload directory"):
        render_slideshow([str(outside), str(outside)], [3, 3])


def test_renderer_rejects_invalid_scene_count():
    from app.renderer import render_slideshow
    with pytest.raises(ValueError, match="between 2 and 30"):
        render_slideshow(["a.png"], [3])


def test_renderer_builds_mp4_from_uploaded_assets(monkeypatch, tmp_path):
    import subprocess
    from app.config import settings
    from app.renderer import render_slideshow
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    images = [upload_root / "one.png", upload_root / "two.png"]
    for image in images:
        image.write_bytes(b"test")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    monkeypatch.setattr("app.renderer.shutil.which", lambda _: "/usr/bin/ffmpeg")
    def fake_run(command, **kwargs):
        output = command[-1]
        open(output, "wb").write(b"fake-mp4")
        return subprocess.CompletedProcess(command, 0, "", "")
    monkeypatch.setattr("app.renderer.subprocess.run", fake_run)
    result = render_slideshow([str(p) for p in images], [4, 5])
    assert result["rendered"] is True
    assert result["format"] == "mp4"
    assert result["duration_seconds"] == 9
    assert result["audio_included"] is False
    assert Path(result["file_path"]).is_file()


def test_renderer_loops_short_audio_and_caps_output_duration(monkeypatch, tmp_path):
    import subprocess
    from app.config import settings
    from app.renderer import render_slideshow
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    images = [upload_root / "one.png", upload_root / "two.png"]
    audio = upload_root / "voice.mp3"
    for path in images + [audio]:
        path.write_bytes(b"test")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    monkeypatch.setattr("app.renderer.shutil.which", lambda _: "/usr/bin/ffmpeg")
    captured = {}
    def fake_run(command, **kwargs):
        captured["command"] = command
        Path(command[-1]).write_bytes(b"fake-mp4")
        return subprocess.CompletedProcess(command, 0, "", "")
    monkeypatch.setattr("app.renderer.subprocess.run", fake_run)
    result = render_slideshow([str(p) for p in images], [4, 5], str(audio))
    command = captured["command"]
    assert command[command.index("-stream_loop") + 1] == "-1"
    assert command[command.index("-t") + 1] == "9.000"
    assert "-shortest" not in command
    assert result["duration_seconds"] == 9
    assert result["audio_included"] is True


def test_asset_upload_accepts_image_and_authenticates(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    response = TestClient(app).post(
        "/assets/upload",
        headers={"Authorization": "Bearer test-token"},
        files={"file": ("scene.png", b"png-data", "image/png")},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["uploaded"] is True
    assert data["media_type"] == "image/png"
    assert Path(data["file_path"]).suffix == ".png"


def test_asset_upload_rejects_unsupported_type(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    response = TestClient(app).post(
        "/assets/upload",
        headers={"Authorization": "Bearer test-token"},
        files={"file": ("script.exe", b"nope", "application/octet-stream")},
    )
    assert response.status_code == 415
    assert list(tmp_path.iterdir()) == []


def test_fal_generation_is_disabled_by_default(monkeypatch):
    from app.config import settings
    from app.fal_provider import submit_image, provider_status
    monkeypatch.setattr(settings, "fal_generation_enabled", False)
    monkeypatch.setattr(settings, "fal_api_key", "test-key")
    status = provider_status()
    assert status["generation_enabled"] is False
    assert status["billable_jobs_started"] is False
    with pytest.raises(RuntimeError, match="disabled"):
        submit_image("A friendly fox mascot")


def test_fal_image_submission_uses_configured_model_and_auth(monkeypatch):
    from app.config import settings
    from app.fal_provider import submit_image
    monkeypatch.setattr(settings, "fal_generation_enabled", True)
    monkeypatch.setattr(settings, "fal_api_key", "secret-test-key")
    monkeypatch.setattr(settings, "fal_image_endpoint", "google/nano-banana-3")
    captured = {}
    class Response:
        def raise_for_status(self): pass
        def json(self):
            return {"request_id": "job-123",
                    "status_url": "https://queue.fal.run/google/nano-banana-3/requests/job-123/status",
                    "response_url": "https://queue.fal.run/google/nano-banana-3/requests/job-123"}
    def fake_post(url, **kwargs):
        captured.update(url=url, **kwargs)
        return Response()
    monkeypatch.setattr("app.fal_provider.httpx.post", fake_post)
    result = submit_image("A friendly fox mascot", "16:9")
    assert result["submitted"] is True
    assert result["request_id"] == "job-123"
    assert captured["headers"]["Authorization"] == "Key secret-test-key"
    assert captured["json"]["num_images"] == 1


def test_fal_job_status_rejects_external_url(monkeypatch):
    from app.config import settings
    from app.fal_provider import get_job_status
    monkeypatch.setattr(settings, "fal_generation_enabled", True)
    monkeypatch.setattr(settings, "fal_api_key", "test-key")
    with pytest.raises(ValueError, match="unsafe"):
        get_job_status("https://attacker.example/status")


def test_fal_video_duration_is_bounded():
    from app.fal_provider import submit_video
    with pytest.raises(ValueError, match="between 2 and 45"):
        submit_video("A cartoon fox", 46)


def test_fal_generated_asset_download_is_host_and_type_restricted(monkeypatch, tmp_path):
    from app.config import settings
    from app.fal_provider import download_generated_asset
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    with pytest.raises(ValueError, match="fal.media"):
        download_generated_asset("https://example.com/image.png")


def test_fal_generated_asset_download_saves_file(monkeypatch, tmp_path):
    from contextlib import contextmanager
    from app.config import settings
    from app.fal_provider import download_generated_asset
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    class FakeResponse:
        headers = {"content-type": "image/png", "content-length": "7"}
        def raise_for_status(self): pass
        def iter_bytes(self, chunk_size): yield b"pngdata"
    @contextmanager
    def fake_stream(*args, **kwargs):
        yield FakeResponse()
    monkeypatch.setattr("app.fal_provider.httpx.stream", fake_stream)
    result = download_generated_asset("https://v3.fal.media/files/sample.png")
    assert result["downloaded"] is True
    assert result["media_type"] == "image/png"
    assert Path(result["file_path"]).read_bytes() == b"pngdata"



def test_content_plan_rejects_impossible_calendar_dates(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item, update_content_item
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    with pytest.raises(ValueError, match="real calendar date"):
        create_content_item("Bad date", target_date="2026-02-30")
    item = create_content_item("Valid date", target_date="2028-02-29")
    with pytest.raises(ValueError, match="real calendar date"):
        update_content_item(item["id"], target_date="2027-02-29")


def test_content_plan_cannot_be_marked_ready_without_script(monkeypatch, tmp_path):
    from app.config import settings
    from app.content import create_content_item, update_content_item
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "virda.sqlite3"))
    item = create_content_item("План без сценария")
    with pytest.raises(ValueError, match="non-empty script"):
        update_content_item(item["id"], status="ready")
    result = update_content_item(item["id"], status="ready", script="Готовый сценарий для проверки.")
    assert result["updated"] is True
    assert result["item"]["status"] == "ready"


def test_scene_plan_short_paragraphs_never_create_negative_or_zero_scenes():
    from app.production import build_scene_plan
    script = "\n\n".join(["Привет."] * 20)
    result = build_scene_plan("Короткие сцены", script, 30)
    durations = [scene["estimated_seconds"] for scene in result["scenes"]]
    assert len(durations) == 20
    assert all(value >= 1 for value in durations)
    assert sum(durations) == 30


def test_scene_plan_rejects_more_than_thirty_scenes():
    from app.production import build_scene_plan
    script = "\n\n".join(["Абзац."] * 31)
    with pytest.raises(ValueError, match="no more than 30"):
        build_scene_plan("Много сцен", script, 120)


def test_dashboard_serves_cyberpunk_ui():
    response = TestClient(app).get("/")
    assert response.status_code == 200
    assert "VIRDA // Creator OS" in response.text
    assert "style.css" in response.text


def test_dashboard_api_requires_bearer(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    response = TestClient(app).get("/api/dashboard")
    assert response.status_code == 401


def test_dashboard_content_api_create_and_update(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "dashboard.sqlite3"))
    client = TestClient(app)
    headers = {"Authorization": "Bearer dashboard-test-token"}
    created = client.post("/api/content", headers=headers, json={
        "title": "Светлячки", "premise": "Почему они светятся?", "target_date": ""
    })
    assert created.status_code == 200
    item = created.json()
    listed = client.get("/api/content", headers=headers)
    assert listed.status_code == 200
    assert listed.json()[0]["id"] == item["id"]
    saved = client.patch("/api/content/" + item["id"], headers=headers,
                         json={"script": "Короткий сценарий о светлячках.", "status": "script"})
    assert saved.status_code == 200
    assert saved.json()["item"]["status"] == "script"


def test_dashboard_production_package_api(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "production.sqlite3"))
    client = TestClient(app)
    headers = {"Authorization": "Bearer dashboard-test-token"}
    created = client.post("/api/content", headers=headers, json={
        "title": "История о дружбе", "premise": ""
    }).json()
    client.patch("/api/content/" + created["id"], headers=headers, json={
        "script": "Друзья помогают друг другу.\\n\\nВместе учимся новому.", "status": "script"
    })
    response = client.post("/api/production/package", headers=headers, json={
        "item_id": created["id"], "target_duration_seconds": 90
    })
    assert response.status_code == 200
    assert response.json()["generation_status"] == "not_generated"
    assert response.json()["status"] == "ready_for_external_production"



def test_dashboard_script_review_api(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "review.sqlite3"))
    client = TestClient(app)
    headers = {"Authorization": "Bearer dashboard-test-token"}
    created = client.post("/api/content", headers=headers, json={
        "title": "Урок дружбы", "premise": ""
    }).json()
    script = "Друзья помогают друг другу. " + "Вместе учимся новому. " * 20
    client.patch("/api/content/" + created["id"], headers=headers,
                 json={"script": script, "status": "script"})
    response = client.post("/api/production/review", headers=headers,
                           json={"item_id": created["id"]})
    assert response.status_code == 200
    assert response.json()["word_count"] > 60
    assert "disclaimer" in response.json()


def test_dashboard_scene_plan_api(monkeypatch, tmp_path):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "scene-plan.sqlite3"))
    client = TestClient(app)
    headers = {"Authorization": "Bearer dashboard-test-token"}
    created = client.post("/api/content", headers=headers, json={
        "title": "История о дружбе", "premise": ""
    }).json()
    client.patch("/api/content/" + created["id"], headers=headers,
                 json={"script": "Друзья помогают друг другу.\n\nВместе учимся новому."})
    response = client.post("/api/production/scene-plan", headers=headers,
                           json={"item_id": created["id"], "target_duration_seconds": 90})
    assert response.status_code == 200
    assert response.json()["scene_count"] == 2
    assert sum(x["estimated_seconds"] for x in response.json()["scenes"]) == 90


def test_private_publish_api_requires_auth_and_forces_private(monkeypatch, tmp_path):
    from app.config import settings
    import app.server as server_module
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    monkeypatch.setattr(server_module, "upload_private", lambda path, title, description, tags, made_for_kids: {
        "video_id": "abcdefghijk", "privacy_status": "private", "url": "https://youtu.be/abcdefghijk"
    })
    client = TestClient(app)
    denied = client.post("/api/publish/private", json={"file_path": "x", "title": "Test"})
    assert denied.status_code == 401
    response = client.post("/api/publish/private", headers={"Authorization": "Bearer dashboard-test-token"},
                           json={"file_path": str(tmp_path / "video.mp4"), "title": "Test", "made_for_kids": True})
    assert response.status_code == 200
    assert response.json()["privacy_status"] == "private"
    assert response.json()["video_id"] == "abcdefghijk"

 
@pytest.mark.parametrize("payload", [
    {"file_path": "x", "title": "Test", "made_for_kids": "false"},
    {"file_path": "x", "title": "Test", "tags": "not-a-list"},
    {"file_path": "x", "title": "Test", "tags": [1]},
    {"file_path": "x", "title": "Test", "description": 123},
    {"file_path": 123, "title": "Test"},
])
def test_private_publish_api_rejects_malformed_metadata(monkeypatch, payload):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "dashboard-test-token")
    response = TestClient(app).post(
        "/api/publish/private",
        headers={"Authorization": "Bearer dashboard-test-token"},
        json=payload,
    )
    assert response.status_code == 400


def test_publish_status_api_requires_auth_and_returns_processing_state(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    monkeypatch.setattr("app.server.video_processing_status", lambda video_id: {
        "found": True, "video_id": video_id, "privacy_status": "private",
        "processing_status": "succeeded"})
    client = TestClient(app)
    denied = client.get("/api/publish/status", params={"video_id": "abcdefghijk"})
    assert denied.status_code == 401
    response = client.get("/api/publish/status", params={"video_id": "abcdefghijk"},
                          headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 200
    assert response.json()["privacy_status"] == "private"
    assert response.json()["processing_status"] == "succeeded"


def test_publish_status_api_rejects_invalid_video_id(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "test-token")
    response = TestClient(app).get("/api/publish/status", params={"video_id": "bad"},
                                  headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 400


def test_render_slideshow_api_requires_auth_and_returns_output(monkeypatch):
    from app.config import settings
    import app.server as server_module
    monkeypatch.setattr(settings, "mcp_bearer_token", "render-test-token")
    monkeypatch.setattr(server_module, "render_and_register_slideshow", lambda images, durations, audio, subtitles_srt=None, transition="cut", aspect_ratio="landscape": {
        "rendered": True, "file_path": "/uploads/rendered/test.mp4",
        "scene_count": len(images), "duration_seconds": sum(durations)
    })
    client = TestClient(app)
    payload = {"image_paths": ["/uploads/a.png", "/uploads/b.png"],
               "scene_durations": [4, 5]}
    denied = client.post("/api/render/slideshow", json=payload)
    assert denied.status_code == 401
    response = client.post("/api/render/slideshow",
                           headers={"Authorization": "Bearer render-test-token"},
                           json=payload)
    assert response.status_code == 200
    assert response.json()["rendered"] is True
    assert response.json()["duration_seconds"] == 9


def test_render_slideshow_api_rejects_invalid_payload(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "render-test-token")
    response = TestClient(app).post(
        "/api/render/slideshow",
        headers={"Authorization": "Bearer render-test-token"},
        json={"image_paths": "not-a-list", "scene_durations": [4, 5]}
    )
    assert response.status_code == 400


@pytest.mark.parametrize("payload", [
    {"image_paths": ["/uploads/a.png", 4], "scene_durations": [4, 5]},
    {"image_paths": ["/uploads/a.png", "/uploads/b.png"], "scene_durations": [4, "5"]},
    {"image_paths": ["/uploads/a.png", "/uploads/b.png"], "scene_durations": [4, True]},
    {"image_paths": ["/uploads/a.png", "/uploads/b.png"], "scene_durations": [4, 5], "audio_path": 7},
])
def test_render_slideshow_api_rejects_malformed_item_types(monkeypatch, payload):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "render-test-token")
    response = TestClient(app).post(
        "/api/render/slideshow",
        headers={"Authorization": "Bearer render-test-token"},
        json=payload,
    )
    assert response.status_code == 400


def test_render_download_is_authenticated_and_confined_to_rendered_directory(monkeypatch, tmp_path):
    from app.config import settings
    upload_root = tmp_path / "uploads"
    rendered = upload_root / "rendered"
    rendered.mkdir(parents=True)
    video = rendered / "episode.mp4"
    video.write_bytes(b"fake-mp4")
    outside = tmp_path / "outside.mp4"
    outside.write_bytes(b"not-allowed")
    monkeypatch.setattr(settings, "mcp_bearer_token", "download-test-token")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    client = TestClient(app)
    denied = client.get("/api/render/download", params={"file_path": str(video)})
    assert denied.status_code == 401
    headers = {"Authorization": "Bearer download-test-token"}
    downloaded = client.get("/api/render/download", params={"file_path": str(video)}, headers=headers)
    assert downloaded.status_code == 200
    assert downloaded.content == b"fake-mp4"
    rejected = client.get("/api/render/download", params={"file_path": str(outside)}, headers=headers)
    assert rejected.status_code == 400


def test_media_asset_delete_removes_file_and_index(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import register_asset, list_assets, delete_asset
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "media.sqlite3"))
    asset = upload_root / "scene.png"
    asset.write_bytes(b"image-data")
    register_asset(str(asset), "scene.png", "image/png", asset.stat().st_size)
    result = delete_asset(str(asset))
    assert result["deleted"] is True
    assert not asset.exists()
    assert list_assets() == []


def test_media_asset_delete_rejects_path_outside_upload_root(monkeypatch, tmp_path):
    from app.config import settings
    from app.media import delete_asset
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    outside = tmp_path / "private.txt"
    outside.write_text("keep")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    with pytest.raises(ValueError, match="inside the upload directory"):
        delete_asset(str(outside))
    assert outside.read_text() == "keep"


def test_media_asset_delete_api_requires_auth_and_deletes(monkeypatch, tmp_path):
    from app.config import settings
    upload_root = tmp_path / "uploads"
    upload_root.mkdir()
    asset = upload_root / "scene.png"
    asset.write_bytes(b"image-data")
    monkeypatch.setattr(settings, "upload_dir", str(upload_root))
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "media.sqlite3"))
    monkeypatch.setattr(settings, "mcp_bearer_token", "asset-delete-token")
    from app.media import register_asset
    register_asset(str(asset), "scene.png", "image/png", asset.stat().st_size)
    client = TestClient(app)
    denied = client.request("DELETE", "/api/assets", json={"file_path": str(asset)})
    assert denied.status_code == 401
    response = client.request(
        "DELETE", "/api/assets",
        headers={"Authorization": "Bearer asset-delete-token"},
        json={"file_path": str(asset)},
    )
    assert response.status_code == 200
    assert response.json()["deleted"] is True
    assert not asset.exists()



def test_production_package_download_returns_complete_zip(monkeypatch, tmp_path):
    from io import BytesIO
    from zipfile import ZipFile
    from app.config import settings

    monkeypatch.setattr(settings, "mcp_bearer_token", "package-zip-token")
    monkeypatch.setattr(settings, "database_file", str(tmp_path / "package.zip.sqlite3"))
    client = TestClient(app)
    headers = {"Authorization": "Bearer package-zip-token"}
    created = client.post("/api/content", headers=headers, json={
        "title": "Урок дружбы", "premise": ""
    }).json()
    script = "Друзья помогают друг другу.\n\nВместе учимся новому."
    saved = client.patch("/api/content/" + created["id"], headers=headers, json={
        "script": script, "status": "script"
    })
    assert saved.status_code == 200

    denied = client.post("/api/production/package/download", json={
        "item_id": created["id"], "target_duration_seconds": 90
    })
    assert denied.status_code == 401

    response = client.post("/api/production/package/download", headers=headers, json={
        "item_id": created["id"], "target_duration_seconds": 90
    })
    assert response.status_code == 200
    assert response.headers["content-type"] == "application/zip"
    with ZipFile(BytesIO(response.content)) as archive:
        assert set(archive.namelist()) == {
            "production-package.json", "storyboards.json", "subtitles.srt",
            "voiceover.txt", "production-checklist.txt"
        }
        assert " --> " in archive.read("subtitles.srt").decode("utf-8")
        assert "Друзья помогают" in archive.read("voiceover.txt").decode("utf-8")


def test_render_slideshow_api_rejects_unknown_aspect_ratio(monkeypatch):
    from app.config import settings
    monkeypatch.setattr(settings, "mcp_bearer_token", "render-test-token")
    response = TestClient(app).post(
        "/api/render/slideshow",
        headers={"Authorization": "Bearer render-test-token"},
        json={"image_paths": [], "scene_durations": [], "aspect_ratio": "ultrawide"},
    )
    assert response.status_code == 400
