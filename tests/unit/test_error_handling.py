from unittest.mock import patch

import pytest

from src.functions.error_handling import dlq_processor


class StubStepFunctions:
    def __init__(self, should_raise=False):
        self.should_raise = should_raise
        self.called = False

    def start_execution(self, stateMachineArn, input):
        self.called = True
        if self.should_raise:
            raise dlq_processor.ClientError({"Error": {}}, "StartExecution")


class StubSns:
    def __init__(self):
        self.messages = []

    def publish(self, **kwargs):
        self.messages.append(kwargs)


def make_event(body):
    return {"Records": [{"body": body}]}


def test_dlq_replay_success(monkeypatch):
    monkeypatch.setattr(dlq_processor, "REPLAY_STATE_MACHINE_ARN", "arn:aws:states:region:acct:stateMachine:test")
    monkeypatch.setattr(dlq_processor, "ALERT_TOPIC_ARN", None)

    step = StubStepFunctions()
    with patch.object(dlq_processor, "stepfunctions_client", step):
        result = dlq_processor.lambda_handler(make_event('{"original_event": {"foo": "bar"}}'), context=None)

    assert result["processed"] == 1
    assert step.called is True


def test_dlq_sends_alert_when_no_replay(monkeypatch):
    monkeypatch.setattr(dlq_processor, "REPLAY_STATE_MACHINE_ARN", None)
    monkeypatch.setattr(dlq_processor, "ALERT_TOPIC_ARN", "arn:aws:sns:region:acct:topic")

    sns = StubSns()
    with patch.object(dlq_processor, "sns_client", sns):
        result = dlq_processor.lambda_handler(make_event('{"error": "boom"}'), context=None)

    assert result["processed"] == 1
    assert sns.messages


def test_dlq_raises_when_alert_fails(monkeypatch):
    monkeypatch.setattr(dlq_processor, "REPLAY_STATE_MACHINE_ARN", None)
    monkeypatch.setattr(dlq_processor, "ALERT_TOPIC_ARN", "arn:aws:sns:region:acct:topic")

    class BrokenSns:
        def publish(self, **kwargs):
            raise dlq_processor.ClientError({"Error": {}}, "Publish")

    with patch.object(dlq_processor, "sns_client", BrokenSns()):
        with pytest.raises(dlq_processor.DlqProcessingError):
            dlq_processor.lambda_handler(make_event('{"error": "boom"}'), context=None)
