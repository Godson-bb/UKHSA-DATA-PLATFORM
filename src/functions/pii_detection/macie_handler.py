import json
import logging
import os
import re
from typing import Any, Dict, List

import boto3

from ..validation.chunking import S3ObjectReader, S3ReadError

logger = logging.getLogger()
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

s3_client = boto3.client("s3")

PII_PATTERNS = {
    "nhs_number": re.compile(r"\b\d{10}\b"),
    "email": re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"),
    "phone": re.compile(r"\b\+?\d{10,15}\b"),
}


class PiiDetectionException(Exception):
    """Raised when PII detection fails."""


def _normalise_event(event: Dict[str, Any]) -> List[Dict[str, Any]]:
    if "objects" in event:
        return event["objects"]
    if "Records" in event:
        objects = []
        for record in event["Records"]:
            s3 = record.get("s3", {})
            bucket = s3.get("bucket", {}).get("name")
            key = s3.get("object", {}).get("key")
            if bucket and key:
                objects.append({"bucket": bucket, "key": key})
        return objects
    if "object" in event:
        return [event["object"]]
    raise PiiDetectionException("Unsupported event payload")


def _scan_value(value: Any) -> List[str]:
    matches: List[str] = []
    if not isinstance(value, str):
        return matches
    for name, pattern in PII_PATTERNS.items():
        if pattern.search(value):
            matches.append(name)
    return matches


def _scan_rows(rows: List[Dict[str, Any]]) -> Dict[str, int]:
    counts: Dict[str, int] = {name: 0 for name in PII_PATTERNS}
    for row in rows:
        for value in row.values():
            hits = _scan_value(value)
            for hit in hits:
                counts[hit] += 1
    return {k: v for k, v in counts.items() if v}


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:  # pragma: no cover - AWS entrypoint
    logger.debug("Received event: %s", json.dumps(event))
    objects = _normalise_event(event)
    if not objects:
        raise PiiDetectionException("No objects supplied for PII detection")

    findings: List[Dict[str, Any]] = []
    for obj in objects:
        bucket = obj.get("bucket")
        key = obj.get("key")
        if not bucket or not key:
            raise PiiDetectionException("Missing bucket or key for object")
        reader = S3ObjectReader(s3_client=s3_client, bucket=bucket, key=key)
        try:
            metadata = reader.fetch_metadata()
            rows = list(reader.iter_sample_rows(max_rows=int(os.getenv("PII_SAMPLE_SIZE", "100"))))
        except S3ReadError as exc:
            logger.error("Unable to read S3 object %s/%s: %s", bucket, key, exc)
            raise PiiDetectionException(str(exc)) from exc

        matches = _scan_rows(rows)
        findings.append(
            {
                "object": {"bucket": bucket, "key": key},
                "metadata": metadata,
                "pii_matches": matches,
                "pii_detected": bool(matches),
            }
        )

    has_pii = any(item["pii_detected"] for item in findings)
    response = {"status": "PII_FOUND" if has_pii else "CLEAR", "findings": findings}
    logger.info("PII detection results: %s", response["status"])
    return response
