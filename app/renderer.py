"""Local FFmpeg slideshow renderer. Uses only user-supplied image/audio files."""
import os
import shutil
import subprocess
import tempfile
import secrets
from pathlib import Path

from .config import settings

IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp"}
AUDIO_SUFFIXES = {".mp3", ".wav", ".m4a", ".aac", ".ogg"}


def _inside(path: Path, root: Path) -> Path:
    resolved = path.resolve()
    base = root.resolve()
    if not resolved.is_relative_to(base):
        raise ValueError("Media files must be inside the configured upload directory.")
    return resolved


def render_slideshow(image_paths: list[str], durations: list[float],
                     audio_path: str | None = None) -> dict:
    if not 2 <= len(image_paths) <= 30:
        raise ValueError("Provide between 2 and 30 scene images.")
    if len(durations) != len(image_paths):
        raise ValueError("Each image must have one matching duration.")
    try:
        clean_durations = [float(value) for value in durations]
    except (TypeError, ValueError, OverflowError) as exc:
        raise ValueError("Scene durations must be finite numbers.") from exc
    if any(not __import__("math").isfinite(value) for value in clean_durations):
        raise ValueError("Scene durations must be finite numbers.")
    if any(value < 1 or value > 60 for value in clean_durations):
        raise ValueError("Each scene duration must be between 1 and 60 seconds.")
    total_duration = sum(clean_durations)
    if total_duration > 900:
        raise ValueError("A rendered video may not exceed 15 minutes.")

    upload_root = Path(settings.upload_dir)
    upload_root.mkdir(parents=True, exist_ok=True)
    images = []
    for raw_path in image_paths:
        image = _inside(Path(raw_path), upload_root)
        if image.suffix.lower() not in IMAGE_SUFFIXES or not image.is_file():
            raise ValueError("Every scene must be an existing PNG, JPG, JPEG or WebP file.")
        images.append(image)

    audio = None
    if audio_path:
        audio = _inside(Path(audio_path), upload_root)
        if audio.suffix.lower() not in AUDIO_SUFFIXES or not audio.is_file():
            raise ValueError("Audio must be an existing MP3, WAV, M4A, AAC or OGG file.")

    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("FFmpeg is not installed on this server.")

    output_dir = upload_root / "rendered"
    output_dir.mkdir(parents=True, exist_ok=True)
    output = output_dir / (secrets.token_urlsafe(18) + ".mp4")
    list_path = None
    try:
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".txt",
                                         dir=output_dir, delete=False) as listing:
            list_path = Path(listing.name)
            for image, duration in zip(images, clean_durations):
                escaped = str(image).replace("'", "'\\''")
                listing.write(f"file '{escaped}'\n")
                listing.write(f"duration {duration:.3f}\n")
            escaped = str(images[-1]).replace("'", "'\\''")
            listing.write(f"file '{escaped}'\n")

        command = [
            ffmpeg, "-hide_banner", "-loglevel", "error", "-y",
            "-f", "concat", "-safe", "0", "-i", str(list_path),
        ]
        if audio:
            # Loop short narration/music so it cannot truncate the visual sequence.
            command += ["-stream_loop", "-1", "-i", str(audio),
                        "-map", "0:v:0", "-map", "1:a:0", "-c:a", "aac",
                        "-t", f"{total_duration:.3f}"]
        else:
            command += ["-map", "0:v:0", "-an", "-t", f"{total_duration:.3f}"]
        command += [
            "-vf", "scale=1280:720:force_original_aspect_ratio=decrease,"
                   "pad=1280:720:(ow-iw)/2:(oh-ih)/2,format=yuv420p",
            "-r", "30", "-c:v", "libx264", "-preset", "veryfast",
            "-movflags", "+faststart", str(output),
        ]
        completed = subprocess.run(command, capture_output=True, text=True,
                                   timeout=1200, check=False)
        if completed.returncode != 0:
            raise RuntimeError("FFmpeg rendering failed: " + (completed.stderr or "")[-1500:])
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError("FFmpeg did not produce a valid output file.")
        return {
            "rendered": True, "file_path": str(output),
            "duration_seconds": round(total_duration, 2),
            "scene_count": len(images), "resolution": "1280x720",
            "format": "mp4", "audio_included": audio is not None,
            "note": "Rendered from supplied assets; this does not generate original artwork or narration."
        }
    except Exception:
        output.unlink(missing_ok=True)
        raise
    finally:
        if list_path:
            list_path.unlink(missing_ok=True)
