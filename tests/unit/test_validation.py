import json
from types import SimpleNamespace
from unittest.mock import patch

import pytest

from src.functions.validation import handler
from src.functions.validation.rules import ValidationFailedException


class StubReader:
    def __init__(self, *args, **kwargs):
        self._metadata = {
            "bucket": "test-bucket",
            "key": "uploads/file.csv",
            "size_bytes": 1024,
            "content_type": "text/csv",
            "last_modified": "2024-01-01T00:00:00+00:00",
            "metadata": {},
        }

    def fetch_metadata(self):
        return self._metadata

    def iter_sample_rows(self, max_rows=1000):
        return [
            {"nhs_number": "1234567890", "specimen_date": "2024-01-01", "result": "negative"},
            {"nhs_number": "2345678901", "specimen_date": "2024-01-02", "result": "positive"},
        ]


class FailingReader(StubReader):
    def fetch_metadata(self):  # pragma: no cover - explicit failure path
        raise handler.S3ReadError("boom")


def test_lambda_handler_success(monkeypatch):
    event = {
        "Records": [
            {
                "s3": {
                    "bucket": {"name": "test-bucket"},
                    "object": {"key": "uploads/file.csv", "size": 1234},
                }
            }
        ]
    }

    with patch.object(handler, "S3ObjectReader", StubReader):
        result = handler.lambda_handler(event, context=SimpleNamespace())

    assert result["status"] == "SUCCEEDED"
    assert result["objects"][0]["validation"]["valid"] is True


def test_lambda_handler_failure_raises():
    event = {"Records": [{"s3": {"bucket": {"name": "bucket"}, "object": {"key": "file.csv"}}}]}

    with patch.object(handler, "S3ObjectReader", FailingReader):
        with pytest.raises(ValidationFailedException):
            handler.lambda_handler(event, context=None)


def test_validation_rule_engine_rejects_missing_columns():
    engine = handler.ValidationRuleEngine(None, s3_client=None)
    metadata = {"size_bytes": 1, "content_type": "text/csv"}
    rows = [{"nhs_number": "1234567890", "specimen_date": "2024-01-01"}]
    with pytest.raises(ValidationFailedException):
        engine.validate(metadata, rows)
