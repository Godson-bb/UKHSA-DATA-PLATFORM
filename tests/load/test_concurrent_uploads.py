from concurrent.futures import ThreadPoolExecutor
from types import SimpleNamespace
from unittest.mock import patch

from src.functions.validation import handler


def _make_event(i):
    return {
        "Records": [
            {
                "s3": {
                    "bucket": {"name": "bucket"},
                    "object": {"key": f"uploads/file_{i}.csv", "size": 1024},
                }
            }
        ]
    }


class StubReader:
    def __init__(self, *args, **kwargs):
        pass

    def fetch_metadata(self):
        return {"size_bytes": 1024, "content_type": "text/csv"}

    def iter_sample_rows(self, max_rows=1000):
        return [
            {"nhs_number": "1234567890", "specimen_date": "2024-01-01", "result": "negative"}
        ]


def _run_event(event):
    with patch.object(handler, "S3ObjectReader", StubReader):
        return handler.lambda_handler(event, context=SimpleNamespace())


def test_concurrent_validation_requests():
    events = [_make_event(i) for i in range(5)]
    with ThreadPoolExecutor(max_workers=5) as executor:
        results = list(executor.map(_run_event, events))
    assert all(result["status"] == "SUCCEEDED" for result in results)
