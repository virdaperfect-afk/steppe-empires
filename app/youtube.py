from pathlib import Path
from googleapiclient.discovery import build
from googleapiclient.http import MediaFileUpload
from .config import settings
from .security import load_credentials

def client():
    credentials = load_credentials()
    if not credentials:
        raise RuntimeError("Google not connected. Open /oauth/start.")
    return build("youtube", "v3", credentials=credentials, cache_discovery=False)

def channel_overview():
    response = client().channels().list(part="snippet,statistics,status", mine=True).execute()
    if not response.get("items"):
        return {"connected": True, "channel_found": False}
    channel = response["items"][0]
    return {
        "connected": True,
        "channel_found": True,
        "channel_id": channel["id"],
        "title": channel["snippet"]["title"],
        "statistics": channel.get("statistics", {}),
        "made_for_kids": channel.get("status", {}).get("madeForKids"),
    }

def recent_videos(limit=10):
    youtube = client()
    channels = youtube.channels().list(part="contentDetails", mine=True).execute()
    if not channels.get("items"):
        return []
    playlist_id = channels["items"][0]["contentDetails"]["relatedPlaylists"]["uploads"]
    response = youtube.playlistItems().list(
        part="snippet,contentDetails", playlistId=playlist_id,
        maxResults=max(1, min(int(limit), 50)),
    ).execute()
    return [{
        "video_id": item["contentDetails"]["videoId"],
        "title": item["snippet"]["title"],
        "published_at": item["snippet"]["publishedAt"],
    } for item in response.get("items", [])]

def upload_private(path, title, description, tags=None, made_for_kids=True):
    media_path = Path(path).expanduser().resolve()
    if not media_path.is_file():
        raise FileNotFoundError("The media file does not exist on the server.")
    size = media_path.stat().st_size
    if size <= 0 or size > settings.max_upload_bytes:
        raise ValueError(f"Media size must be between 1 byte and {settings.max_upload_bytes} bytes.")
    if not title.strip():
        raise ValueError("Video title cannot be empty.")
    body = {
        "snippet": {"title": title.strip()[:100], "description": description[:5000],
                    "tags": (tags or [])[:500]},
        "status": {"privacyStatus": "private", "selfDeclaredMadeForKids": bool(made_for_kids)},
    }
    media = MediaFileUpload(str(media_path), chunksize=8 * 1024 * 1024, resumable=True)
    result = client().videos().insert(part="snippet,status", body=body, media_body=media).execute()
    return {"video_id": result["id"], "privacy_status": "private",
            "url": "https://youtu.be/" + result["id"]}

def channel_analytics(days=28):
    from datetime import date, timedelta
    days = max(7, min(int(days), 90))
    end_date = date.today() - timedelta(days=2)
    start_date = end_date - timedelta(days=days - 1)
    credentials = load_credentials()
    if not credentials:
        raise RuntimeError("Google not connected. Open /oauth/start.")
    analytics = build("youtubeAnalytics", "v2", credentials=credentials, cache_discovery=False)
    result = analytics.reports().query(
        ids="channel==MINE",
        startDate=start_date.isoformat(),
        endDate=end_date.isoformat(),
        metrics="views,estimatedMinutesWatched,averageViewDuration,subscribersGained",
        dimensions="day",
        sort="day",
    ).execute()
    return {
        "start_date": start_date.isoformat(),
        "end_date": end_date.isoformat(),
        "column_headers": result.get("columnHeaders", []),
        "rows": result.get("rows", []),
    }
