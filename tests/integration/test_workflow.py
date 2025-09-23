from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from src.functions.validation import handler as validation_handler
from src.functions.pii_detection import macie_handler
from src.functions.orchestrator_starter import start as orchestrator_start


class StubReader:
    def __init__(self, *args, **kwargs):
        pass

    def fetch_metadata(self):
        return {"size_bytes": 1024, "content_type": "text/csv"}

    def iter_sample_rows(self, max_rows=1000):
        return [
            {"nhs_number": "1234567890", "specimen_date": "2024-01-01", "result": "negative"}
        ]


def test_end_to_end_workflow():
    event = {"object": {"bucket": "bucket", "key": "uploads/file.csv", "sizeBytes": 1024}}

    with patch.object(validation_handler, "S3ObjectReader", StubReader):
        validation_result = validation_handler.lambda_handler(event, context=SimpleNamespace())

    assert validation_result["status"] == "SUCCEEDED"

    with patch.object(macie_handler, "S3ObjectReader", StubReader):
        pii_result = macie_handler.lambda_handler({"objects": [event["object"]]}, context=None)

    assert pii_result["status"] == "PII_FOUND"
    assert pii_result["findings"][0]["object"] == {"bucket": "bucket", "key": "uploads/file.csv"}


def test_orchestrator_starter_triggers_execution(monkeypatch):
    event = {"Records": []}
    mock_client = MagicMock()
    mock_client.start_execution.return_value = {"executionArn": "arn"}
    monkeypatch.setenv("STATE_MACHINE_ARN", "arn:aws:states:eu-west-2:111111111111:stateMachine:test")

    with patch.object(orchestrator_start, "_sfn", mock_client):
        response = orchestrator_start.handler(event, context=None)

    assert response["statusCode"] == 202
    mock_client.start_execution.assert_called_once()
