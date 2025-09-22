from unittest.mock import patch

import pytest

from src.functions.distribution import copy_handler


class StubS3:
    def __init__(self):
        self.copied = []

    def copy_object(self, **kwargs):
        self.copied.append(kwargs)


def test_distribution_rewrites_prefix(monkeypatch):
    monkeypatch.setenv("DOWNLOAD_BUCKET", "download-bucket")
    monkeypatch.setenv("CURATED_BUCKET", "curated-bucket")

    stub = StubS3()
    with patch.object(copy_handler, "s3_client", stub):
        result = copy_handler.lambda_handler({"object": {"bucket": "upload-bucket", "key": "upload/org/data.csv"}}, context=None)

    assert result["source_bucket"] == "curated-bucket"
    assert result["source_key"].startswith("curated/")
    assert result["download_bucket"] == "download-bucket"
    assert stub.copied


def test_distribution_requires_download_bucket(monkeypatch):
    monkeypatch.delenv("DOWNLOAD_BUCKET", raising=False)
    monkeypatch.setenv("CURATED_BUCKET", "curated-bucket")

    with pytest.raises(copy_handler.DistributionError):
        copy_handler.lambda_handler({"object": {"bucket": "upload-bucket", "key": "upload/x.csv"}}, context=None)
