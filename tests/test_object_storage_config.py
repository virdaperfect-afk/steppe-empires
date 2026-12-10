from types import SimpleNamespace

from app import object_storage


def test_client_uses_path_style_s3_for_neon(monkeypatch):
    captured = {}

    class FakeConfig:
        def __init__(self, **kwargs):
            captured["config"] = kwargs

    def fake_client(service, **kwargs):
        captured["service"] = service
        captured["kwargs"] = kwargs
        return "s3-client"

    fake_boto3 = SimpleNamespace(client=fake_client)
    fake_botocore_config = SimpleNamespace(Config=FakeConfig)
    monkeypatch.setitem(__import__("sys").modules, "boto3", fake_boto3)
    monkeypatch.setitem(__import__("sys").modules, "botocore.config", fake_botocore_config)
    monkeypatch.setattr(object_storage.settings, "object_storage_endpoint_url", "https://example.storage.test")
    monkeypatch.setattr(object_storage.settings, "object_storage_bucket", "virda-media")
    monkeypatch.setattr(object_storage.settings, "object_storage_access_key_id", "test-key")
    monkeypatch.setattr(object_storage.settings, "object_storage_secret_access_key", "test-secret")
    monkeypatch.setattr(object_storage.settings, "object_storage_region", "eu-central-1")

    assert object_storage.client() == "s3-client"
    assert captured["service"] == "s3"
    assert captured["kwargs"]["region_name"] == "eu-central-1"
    assert captured["config"] == {
        "signature_version": "s3v4",
        "s3": {"addressing_style": "path"},
    }


def test_storage_backend_is_provider_neutral(monkeypatch):
    monkeypatch.setattr(object_storage.settings, "object_storage_endpoint_url", "https://example.storage.test")
    monkeypatch.setattr(object_storage.settings, "object_storage_bucket", "virda-media")
    monkeypatch.setattr(object_storage.settings, "object_storage_access_key_id", "test-key")
    monkeypatch.setattr(object_storage.settings, "object_storage_secret_access_key", "test-secret")
    assert object_storage.storage_backend() == "s3_compatible"
