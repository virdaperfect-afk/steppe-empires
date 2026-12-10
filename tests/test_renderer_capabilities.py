import subprocess

from fastapi.testclient import TestClient

from app.server import app


def test_renderer_capabilities_detects_required_ffmpeg_features(monkeypatch):
    import app.renderer as renderer

    outputs = [
        subprocess.CompletedProcess([], 0, "ffmpeg version 7.1.5", ""),
        subprocess.CompletedProcess(
            [], 0,
            "Filters:\n ... subtitles V->V Render subtitles\n .S. xfade VV->V Cross fade\n",
            "",
        ),
        subprocess.CompletedProcess(
            [], 0,
            "Encoders:\n V....D libx264 H.264 / AVC\n",
            "",
        ),
    ]
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    monkeypatch.setattr(renderer.subprocess, "run", lambda *args, **kwargs: outputs.pop(0))

    result = renderer.renderer_capabilities()

    assert result["available"] is True
    assert result["ffmpeg_source"] == "system"
    assert result["version"] == "ffmpeg version 7.1.5"
    assert result["libx264"] is True
    assert result["xfade"] is True
    assert result["subtitles"] is True


def test_renderer_capabilities_reports_missing_subtitle_filter(monkeypatch):
    import app.renderer as renderer

    outputs = [
        subprocess.CompletedProcess([], 0, "ffmpeg version bundled", ""),
        subprocess.CompletedProcess([], 0, "Filters:\\n .S. xfade VV->V Cross fade\\n", ""),
        subprocess.CompletedProcess([], 0, "Encoders:\\n V....D libx264 H.264\\n", ""),
    ]
    monkeypatch.setattr(renderer.shutil, "which", lambda name: "/usr/bin/ffmpeg")
    monkeypatch.setattr(renderer.subprocess, "run", lambda *args, **kwargs: outputs.pop(0))

    result = renderer.renderer_capabilities()

    assert result["available"] is True
    assert result["subtitles"] is False
    assert result["xfade"] is True
    assert result["libx264"] is True


def test_renderer_capabilities_endpoint_is_read_only(monkeypatch):
    import app.server as server

    expected = {
        "available": True, "ffmpeg_source": "system", "version": "ffmpeg version test",
        "libx264": True, "xfade": True, "subtitles": False, "error": None,
    }
    monkeypatch.setattr(server, "renderer_capabilities", lambda: expected)

    response = TestClient(app).get("/api/renderer/capabilities")

    assert response.status_code == 200
    assert response.json() == expected
