import json
import logging
import os
from typing import Any, Dict

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

sns_client = boto3.client("sns")
ses_client = boto3.client("ses")

SNS_TOPIC_ARN = os.getenv("SNS_TOPIC_ARN")
SES_SOURCE = os.getenv("SES_SOURCE")
SES_RECIPIENT = os.getenv("SES_RECIPIENT")


class NotificationDispatchError(Exception):
    """Raised when notifications cannot be published."""


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:  # pragma: no cover - AWS entrypoint
    message = event.get("message")
    subject = event.get("subject", "UKHSA Data Platform notification")
    attributes = event.get("attributes", {})

    if not message:
        raise NotificationDispatchError("Missing message in event payload")

    published = []

    if SNS_TOPIC_ARN:
        try:
            sns_client.publish(
                TopicArn=SNS_TOPIC_ARN,
                Subject=subject,
                Message=json.dumps(message) if isinstance(message, (dict, list)) else str(message),
                MessageAttributes={
                    key: {"DataType": "String", "StringValue": str(value)}
                    for key, value in attributes.items()
                },
            )
            published.append("sns")
        except ClientError as exc:
            logger.error("Failed to publish to SNS: %s", exc)
            raise NotificationDispatchError(str(exc)) from exc

    if SES_SOURCE and SES_RECIPIENT:
        try:
            ses_client.send_email(
                Source=SES_SOURCE,
                Destination={"ToAddresses": [SES_RECIPIENT]},
                Message={
                    "Subject": {"Data": subject},
                    "Body": {"Text": {"Data": json.dumps(message, indent=2) if isinstance(message, (dict, list)) else str(message)}},
                },
            )
            published.append("ses")
        except ClientError as exc:
            logger.error("Failed to send SES email: %s", exc)
            raise NotificationDispatchError(str(exc)) from exc

    if not published:
        logger.warning("No notification transports configured")

    return {"published_via": published}
