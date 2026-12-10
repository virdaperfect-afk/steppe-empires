"""Local FFmpeg slideshow renderer. Uses only user-supplied image/audio files."""
import math
import re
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


def _validate_srt_document(document: str, max_duration: float) -> None:
    """Validate cue numbering, timestamps and duration before invoking FFmpeg."""
    if not isinstance(document, str) or not document.strip():
        raise ValueError("Subtitle text must be a non-empty SRT document.")
    if len(document.encode("utf-8")) > 200_000:
        raise ValueError("Subtitle file exceeds 200 KB.")
    normalized = document.replace("\r\n", "\n").replace("\r", "\n").strip()
    blocks = re.split(r"\n[ \t]*\n", normalized)
    if not blocks or len(blocks) > 2000:
        raise ValueError("SRT must contain between 1 and 2000 subtitle cues.")
    pattern = re.compile(
        r"^(\d{2}):(\d{2}):(\d{2}),(\d{3}) --> "
        r"(\d{2}):(\d{2}):(\d{2}),(\d{3})$"
    )

    def to_seconds(groups):
        hours, minutes, seconds, millis = map(int, groups)
        if minutes > 59 or seconds > 59:
            raise ValueError("SRT timestamps must use valid minute and second values.")
        return hours * 3600 + minutes * 60 + seconds + millis / 1000

    for index, block in enumerate(blocks, start=1):
        lines = block.splitlines()
        if len(lines) < 3 or lines[0].strip() != str(index):
            raise ValueError("Invalid SRT: cues must have sequential numeric indexes, timestamps and caption text.")
        match = pattern.fullmatch(lines[1].strip())
        if not match:
            raise ValueError("Subtitles must use valid SRT timecode lines.")
        start = to_seconds(match.groups()[:4])
        end = to_seconds(match.groups()[4:])
        if end <= start:
            raise ValueError("Every SRT cue must end after it starts.")
        if end > max_duration + 0.05:
            raise ValueError("Subtitle timestamps cannot extend beyond the rendered video duration.")
        if not any(line.strip() for line in lines[2:]):
            raise ValueError("Every SRT cue must contain caption text.")


def render_slideshow(image_paths: list[str], durations: list[float],
                     audio_path: str | None = None,
                     subtitles_srt: str | None = None,
                     transition: str = "cut",
                     aspect_ratio: str = "landscape") -> dict:
    if aspect_ratio not in {"landscape", "portrait", "square"}:
        raise ValueError("Aspect ratio must be landscape, portrait or square.")
    width, height = {"landscape": (1280, 720), "portrait": (720, 1280), "square": (1080, 1080)}[aspect_ratio]
    resolution = f"{width}x{height}"
    if transition not in {"cut", "fade"}:
        raise ValueError("Transition must be 'cut' or 'fade'.")
    if not 2 <= len(image_paths) <= 30:
        raise ValueError("Provide between 2 and 30 scene images.")
    if len(durations) != len(image_paths):
        raise ValueError("Each image must have one matching duration.")
    try:
        clean_durations = [float(value) for value in durations]
    except (TypeError, ValueError, OverflowError) as exc:
        raise ValueError("Scene durations must be finite numbers.") from exc
    if any(not math.isfinite(value) for value in clean_durations):
        raise ValueError("Scene durations must be finite numbers.")
    if any(value < 1 or value > 60 for value in clean_durations):
        raise ValueError("Each scene duration must be between 1 and 60 seconds.")
    overlap = 0.6 if transition == "fade" else 0.0
    if overlap and any(value <= overlap for value in clean_durations):
        raise ValueError("Fade transitions require every scene to be longer than 0.6 seconds.")
    total_duration = sum(clean_durations) - overlap * (len(clean_durations) - 1)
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

    if subtitles_srt is not None:
        _validate_srt_document(subtitles_srt, total_duration)

    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        try:
            import imageio_ffmpeg
            ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
        except (ImportError, RuntimeError) as exc:
            raise RuntimeError(
                "FFmpeg is unavailable. Install system FFmpeg or the imageio-ffmpeg package."
            ) from exc

    output_dir = upload_root / "rendered"
    output_dir.mkdir(parents=True, exist_ok=True)
    output = output_dir / (secrets.token_urlsafe(18) + ".mp4")
    list_path = None
    subtitle_path = None
    try:
        command = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y"]
        if transition == "cut":
            with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".txt",
                                             dir=output_dir, delete=False) as listing:
                list_path = Path(listing.name)
                for image, duration in zip(images, clean_durations):
                    escaped = str(image).replace("'", "'\\''")
                    listing.write(f"file '{escaped}'\n")
                    listing.write(f"duration {duration:.3f}\n")
                escaped = str(images[-1]).replace("'", "'\\''")
                listing.write(f"file '{escaped}'\n")
            command += ["-f", "concat", "-safe", "0", "-i", str(list_path)]
            video_filter = (
                f"scale={width}:{height}:force_original_aspect_ratio=decrease,"
                f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2"
            )
            video_map = "0:v:0"
        else:
            for image, duration in zip(images, clean_durations):
                command += ["-loop", "1", "-t", f"{duration:.3f}", "-i", str(image)]
            filters = []
            for index in range(len(images)):
                filters.append(
                    f"[{index}:v]scale={width}:{height}:force_original_aspect_ratio=decrease,"
                    f"pad={width}:{height}:(ow-iw)/2:(oh-ih)/2,setsar=1,format=yuv420p,"
                    f"settb=AVTB,setpts=PTS-STARTPTS,fps=30[v{index}]"
                )
            current = "v0"
            elapsed = clean_durations[0]
            for index in range(1, len(images)):
                offset = elapsed - overlap * index
                next_label = f"xf{index}"
                filters.append(
                    f"[{current}][v{index}]xfade=transition=fade:duration={overlap:.3f}:"
                    f"offset={offset:.3f}[{next_label}]"
                )
                current = next_label
                elapsed += clean_durations[index]
            filters.append(f"[{current}]format=yuv420p[vout]")
            command += ["-filter_complex", ";".join(filters)]
            video_filter = None
            video_map = "[vout]"

        if audio:
            audio_input_index = len(images) if transition == "fade" else 1
            if transition == "cut":
                command += ["-stream_loop", "-1", "-i", str(audio)]
            else:
                command += ["-stream_loop", "-1", "-i", str(audio)]
            audio_map = f"{audio_input_index}:a:0"
        else:
            audio_map = None

        if subtitles_srt is not None:
            with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".srt",
                                             dir=output_dir, delete=False) as subtitle_file:
                subtitle_path = Path(subtitle_file.name)
                subtitle_file.write(subtitles_srt)
            subtitle_filter_path = str(subtitle_path).replace("\\", "\\\\").replace(":", "\\:").replace("'", "\\'")
            subtitle_expression = (
                f"subtitles=filename='{subtitle_filter_path}':"
                "force_style='FontName=Arial,FontSize=24,Outline=2,Shadow=1,Alignment=2'"
            )
            if transition == "fade":
                command[command.index("-filter_complex") + 1] += (
                    f";[vout]{subtitle_expression}[vfinal]"
                )
                video_map = "[vfinal]"
            else:
                video_filter += "," + subtitle_expression

        if transition == "cut":
            command += ["-map", video_map]
        else:
            command += ["-map", video_map]
        if audio_map:
            # Smoothly fade background audio at the beginning and end instead of
            # cutting a loop abruptly. Keep the fades short for brief episodes.
            fade_duration = min(2.0, total_duration / 2)
            fade_out_start = max(0.0, total_duration - fade_duration)
            audio_filter = (
                f"afade=t=in:st=0:d={fade_duration:.3f},"
                f"afade=t=out:st={fade_out_start:.3f}:d={fade_duration:.3f}"
            )
            command += ["-map", audio_map, "-af", audio_filter, "-c:a", "aac"]
        else:
            command += ["-an"]
        if transition == "cut":
            command += ["-vf", video_filter]
        command += [
            "-t", f"{total_duration:.3f}", "-r", "30", "-c:v", "libx264",
            "-preset", "veryfast", "-pix_fmt", "yuv420p",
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
            "scene_count": len(images), "resolution": resolution, "aspect_ratio": aspect_ratio,
            "format": "mp4", "audio_included": audio is not None,
            "transition": transition,
            "note": "Rendered from supplied assets; this does not generate original artwork or narration."
        }
    except Exception:
        output.unlink(missing_ok=True)
        raise
    finally:
        if list_path:
            list_path.unlink(missing_ok=True)
        if subtitle_path:
            subtitle_path.unlink(missing_ok=True)


def renderer_capabilities() -> dict:
    """Inspect the active FFmpeg binary without rendering or creating files."""
    ffmpeg = shutil.which("ffmpeg")
    source = "system"
    if not ffmpeg:
        try:
            import imageio_ffmpeg
            ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
            source = "imageio-ffmpeg"
        except (ImportError, RuntimeError) as exc:
            return {
                "available": False, "ffmpeg_source": None, "version": None,
                "libx264": False, "xfade": False, "subtitles": False,
                "error": "FFmpeg is unavailable: install system FFmpeg or imageio-ffmpeg.",
            }
    try:
        version = subprocess.run(
            [ffmpeg, "-version"], capture_output=True, text=True, timeout=10, check=False
        )
        filters = subprocess.run(
            [ffmpeg, "-hide_banner", "-filters"], capture_output=True, text=True,
            timeout=10, check=False
        )
        encoders = subprocess.run(
            [ffmpeg, "-hide_banner", "-encoders"], capture_output=True, text=True,
            timeout=10, check=False
        )
        if version.returncode or filters.returncode or encoders.returncode:
            raise RuntimeError("FFmpeg capability inspection returned a non-zero exit code.")
        import re
        filter_text = filters.stdout
        encoder_text = encoders.stdout
        has_xfade = bool(re.search(r"(?m)^\s*[A-Z.]{3}\s+xfade\b", filter_text))
        has_subtitles = bool(re.search(r"(?m)^\s*[A-Z.]{3}\s+subtitles\b", filter_text))
        has_libx264 = bool(re.search(r"(?m)^\s*[A-Z.]{6}\s+libx264\b", encoder_text))
        return {
            "available": True, "ffmpeg_source": source,
            "version": (version.stdout.splitlines() or [""])[0],
            "libx264": has_libx264, "xfade": has_xfade,
            "subtitles": has_subtitles, "error": None,
        }
    except (OSError, subprocess.SubprocessError, RuntimeError) as exc:
        return {
            "available": False, "ffmpeg_source": source, "version": None,
            "libx264": False, "xfade": False, "subtitles": False,
            "error": f"Could not inspect FFmpeg capabilities: {exc}",
        }
