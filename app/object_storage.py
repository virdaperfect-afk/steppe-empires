"""Optional S3-compatible object storage with local development fallback."""
from contextlib import contextmanager
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urlparse
import uuid

from .config import settings


def enabled():
    return bool(settings.object_storage_endpoint_url and settings.object_storage_bucket
                and settings.object_storage_access_key_id
                and settings.object_storage_secret_access_key)


def client():
    if not enabled():
        raise RuntimeError("Object storage is not configured.")
    import boto3
    from botocore.config import Config
    return boto3.client(
        "s3",
        endpoint_url=settings.object_storage_endpoint_url,
        aws_access_key_id=settings.object_storage_access_key_id,
        aws_secret_access_key=settings.object_storage_secret_access_key,
        region_name=settings.object_storage_region or "auto",
        config=Config(
            signature_version="s3v4",
            s3={"addressing_style": "path"},
        ),
    )


def is_remote(identifier):
    return isinstance(identifier, str) and identifier.startswith("r2://")


def _parse(identifier):
    parsed = urlparse(identifier)
    if parsed.scheme != "r2" or not parsed.netloc or not parsed.path.lstrip("/"):
        raise ValueError("Invalid remote asset identifier.")
    if parsed.netloc != settings.object_storage_bucket:
        raise ValueError("Asset belongs to an unexpected storage bucket.")
    return parsed.netloc, parsed.path.lstrip("/")


def store_file(local_path, prefix="assets"):
    path = Path(local_path).resolve()
    if not path.is_file():
        raise FileNotFoundError("Upload file not found.")
    if not enabled():
        return str(path)
    suffix = path.suffix.lower()[:12]
    key = f"virda/{prefix.strip('/')}/{uuid.uuid4().hex}{suffix}"
    client().upload_file(str(path), settings.object_storage_bucket, key)
    return f"r2://{settings.object_storage_bucket}/{key}"


def delete_file(identifier):
    if is_remote(identifier):
        bucket, key = _parse(identifier)
        client().delete_object(Bucket=bucket, Key=key)
        return
    Path(identifier).unlink(missing_ok=True)


@contextmanager
def materialize(identifier):
    """Yield a local path for FFmpeg/Google APIs; remote files are temporary copies."""
    if not is_remote(identifier):
        yield str(Path(identifier).resolve())
        return
    bucket, key = _parse(identifier)
    with TemporaryDirectory(prefix="virda-media-") as directory:
        path = Path(directory) / (Path(key).name or "asset")
        client().download_file(bucket, key, str(path))
        yield str(path)


def open_remote(identifier):
    bucket, key = _parse(identifier)
    return client().get_object(Bucket=bucket, Key=key)["Body"]


def storage_backend():
    return "s3_compatible" if enabled() else "local_filesystem"
