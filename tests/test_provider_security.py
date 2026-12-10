import pytest

from app.fal_provider import _safe_queue_url
from app.renderer import render_slideshow


@pytest.mark.parametrize("url", [
    "http://queue.fal.run/status/123",
    "https://queue.fal.run.evil.example/status/123",
    "https://user:pass@queue.fal.run/status/123",
    "https://queue.fal.run:8443/status/123",
    "https://queue.fal.run/status/123#fragment",
    "https://fal.media.evil.example/file.mp4",
    "https://user@fal.media/file.mp4",
    "https://fal.media:9443/file.mp4",
])
def test_provider_urls_reject_unsafe_authority_components(url):
    from app.fal_provider import _safe_queue_url
    with pytest.raises(ValueError):
        _safe_queue_url(url)


def test_provider_queue_url_accepts_official_https_host():
    value = "https://queue.fal.run/model/requests/123/status"
    assert _safe_queue_url(value) == value


@pytest.mark.parametrize("duration", [float("nan"), float("inf"), float("-inf")])
def test_renderer_rejects_non_finite_durations(duration):
    with pytest.raises(ValueError, match="finite"):
        render_slideshow(["one.png", "two.png"], [duration, 3])
