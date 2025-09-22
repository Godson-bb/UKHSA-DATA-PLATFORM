import json
import logging
import os
from typing import Any, Dict, List

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

sns_client = boto3.client("sns")
stepfunctions_client = boto3.client("stepfunctions")
ALERT_TOPIC_ARN = os.getenv("ALERT_TOPIC_ARN")
REPLAY_STATE_MACHINE_ARN = os.getenv("REPLAY_STATE_MACHINE_ARN")


class DlqProcessingError(Exception):
    """Raised when a DLQ message cannot be handled."""


def _parse_message(record: Dict[str, Any]) -> Dict[str, Any]:
    body = record.get("body", "{}")
    try:
        return json.loads(body)
    except json.JSONDecodeError:
        logger.warning("Received non-JSON DLQ payload: %s", body)
        return {"raw_body": body}


def _replay_to_state_machine(message: Dict[str, Any]) -> bool:
    if not REPLAY_STATE_MACHINE_ARN:
        return False
    original_event = message.get("original_event") or message.get("event")
    if not original_event:
        return False
    try:
        stepfunctions_client.start_execution(
            stateMachineArn=REPLAY_STATE_MACHINE_ARN,
            input=json.dumps(original_event),
        )
        logger.info("Replayed message to state machine %s", REPLAY_STATE_MACHINE_ARN)
        return True
    except ClientError as exc:
        logger.error("Failed to replay message to Step Functions: %s", exc)
        return False


def _notify_alert(message: Dict[str, Any]) -> None:
    if not ALERT_TOPIC_ARN:
        logger.debug("ALERT_TOPIC_ARN not configured; skipping notification")
        return
    try:
        sns_client.publish(
            TopicArn=ALERT_TOPIC_ARN,
            Subject="UKHSA Validation DLQ message",
            Message=json.dumps(message, default=str),
        )
    except ClientError as exc:
        logger.error("Failed to publish DLQ alert: %s", exc)
        raise DlqProcessingError(f"SNS publish failed: {exc}") from exc


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:  # pragma: no cover - AWS entrypoint
    records = event.get("Records", [])
    processed: List[Dict[str, Any]] = []
    errors: List[str] = []

    for record in records:
        message = _parse_message(record)
        success = _replay_to_state_machine(message)
        if not success:
            try:
                _notify_alert(message)
            except DlqProcessingError as exc:
                errors.append(str(exc))
                continue
        processed.append(message)

    response = {"processed": len(processed), "errors": errors}
    if errors:
        raise DlqProcessingError("One or more DLQ messages could not be processed")
    return response
