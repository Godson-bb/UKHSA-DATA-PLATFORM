from unittest.mock import MagicMock, patch

import pytest

from src.functions.orchestrator_starter import start


def test_handler_starts_state_machine(monkeypatch):
    mock_client = MagicMock()
    mock_client.start_execution.return_value = {"executionArn": "arn"}
    monkeypatch.setenv("STATE_MACHINE_ARN", "arn:aws:states:eu-west-2:111111111111:stateMachine:test")

    with patch.object(start, "_sfn", mock_client):
        response = start.handler({"Records": []}, context=None)

    mock_client.start_execution.assert_called_once()
    assert response["statusCode"] == 202


def test_handler_requires_state_machine(monkeypatch):
    monkeypatch.delenv("STATE_MACHINE_ARN", raising=False)
    with pytest.raises(RuntimeError):
        start.handler({}, context=None)
