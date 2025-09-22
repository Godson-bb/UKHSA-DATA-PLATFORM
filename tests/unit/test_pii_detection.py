from types import SimpleNamespace
from unittest.mock import patch

import pytest

from src.functions.pii_detection import macie_handler


class StubReader:
    def __init__(self, *args, **kwargs):
        pass

    def fetch_metadata(self):
        return {"content_type": "text/csv", "size_bytes": 100}

    def iter_sample_rows(self, max_rows=100):
        return [
            {"nhs_number": "1234567890", "email": "user@example.com"},
            {"nhs_number": "", "email": "anon@example.com"},
        ]


class EmptyReader(StubReader):
    def iter_sample_rows(self, max_rows=100):  # pragma: no cover - explicit path
        return []


def test_pii_detection_flags_matches():
    event = {"object": {"bucket": "b", "key": "k"}}
    with patch.object(macie_handler, "S3ObjectReader", StubReader):
        result = macie_handler.lambda_handler(event, context=SimpleNamespace())
    assert result["status"] == "PII_FOUND"
    assert result["findings"][0]["pii_matches"]["nhs_number"] >= 1
    assert result["findings"][0]["pii_matches"]["email"] >= 1


def test_pii_detection_clear_when_no_matches():
    event = {"object": {"bucket": "b", "key": "k"}}
    with patch.object(macie_handler, "S3ObjectReader", EmptyReader):
        result = macie_handler.lambda_handler(event, context=None)
    assert result["status"] == "CLEAR"


def test_missing_object_raises():
    with pytest.raises(macie_handler.PiiDetectionException):
        macie_handler.lambda_handler({}, context=None)
