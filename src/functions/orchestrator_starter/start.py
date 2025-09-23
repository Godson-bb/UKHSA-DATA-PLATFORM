"""Entry point Lambda that starts the ingestion Step Functions workflow."""

from __future__ import annotations

import json
import os
from typing import Any, Dict

import boto3

_sfn = boto3.client("stepfunctions")


def handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """Start the Step Functions execution for an S3-triggered event."""
    state_machine_arn = os.environ.get("STATE_MACHINE_ARN")
    if not state_machine_arn:
        raise RuntimeError("STATE_MACHINE_ARN environment variable is required")

    input_payload = json.dumps(event, default=str)
    response = _sfn.start_execution(
        stateMachineArn=state_machine_arn,
        input=input_payload,
    )

    return {
        "statusCode": 202,
        "executionArn": response["executionArn"],
    }
