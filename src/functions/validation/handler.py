import json
import logging
import os
from typing import Any, Dict, Iterable, List

import boto3

from .chunking import S3ObjectReader, S3ReadError
from .rules import ValidationError, ValidationFailedException, ValidationRuleEngine, ValidationSummary

logger = logging.getLogger()
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

s3_client = boto3.client("s3")


def _normalise_event(event: Dict[str, Any]) -> List[Dict[str, Any]]:
    """Normalise the incoming event into a list of S3 object descriptors."""
    if "Records" in event:  # S3 event
        objects: List[Dict[str, Any]] = []
        for record in event["Records"]:
            s3 = record.get("s3", {})
            bucket = s3.get("bucket", {}).get("name")
            key = s3.get("object", {}).get("key")
            size = s3.get("object", {}).get("size")
            etag = s3.get("object", {}).get("eTag")
            if not bucket or not key:
                logger.warning("Skipping record without bucket/key: %s", record)
                continue
            objects.append(
                {
                    "bucket": bucket,
                    "key": key,
                    "sizeBytes": size,
                    "eTag": etag,
                    "uri": f"s3://{bucket}/{key}",
                }
            )
        return objects

    if "object" in event and isinstance(event["object"], dict):
        obj = event["object"].copy()
        if "uri" not in obj and obj.get("bucket") and obj.get("key"):
            obj["uri"] = f"s3://{obj['bucket']}/{obj['key']}"
        return [obj]

    raise ValidationFailedException("Unsupported event shape; expected S3 or Step Functions input")


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:  # pragma: no cover - AWS entrypoint
    logger.debug("Received event: %s", json.dumps(event))

    objects = _normalise_event(event)
    if not objects:
        raise ValidationFailedException("No objects to validate")

    rule_engine = ValidationRuleEngine(
        reference_bucket=os.getenv("REFERENCE_BUCKET"),
        s3_client=s3_client,
    )

    results: List[Dict[str, Any]] = []
    errors: List[ValidationError] = []

    for obj in objects:
        bucket = obj.get("bucket")
        key = obj.get("key")
        if not bucket or not key:
            errors.append(ValidationError(code="MissingLocation", message="Missing bucket or key", details=obj))
            continue

        reader = S3ObjectReader(s3_client=s3_client, bucket=bucket, key=key)

        try:
            metadata = reader.fetch_metadata()
            sample_rows = reader.iter_sample_rows(max_rows=rule_engine.sample_size)
            summary: ValidationSummary = rule_engine.validate(metadata=metadata, rows=sample_rows)
        except S3ReadError as exc:
            logger.error("Failed to fetch object %s/%s: %s", bucket, key, exc)
            error = ValidationError(
                code="S3ReadFailure",
                message="Unable to access object contents",
                details={"bucket": bucket, "key": key, "error": str(exc)},
            )
            errors.append(error)
            summary = ValidationSummary(valid=False, errors=[error], warnings=[])
        except ValidationFailedException as exc:
            # Underlying rules raise this with context stored on the exception.
            logger.info("Validation failed for %s/%s: %s", bucket, key, exc)
            summary = exc.summary
            errors.extend(summary.errors)
        except Exception as exc:  # pragma: no cover - defensive fail-safe
            logger.exception("Unhandled exception during validation")
            error = ValidationError(
                code="UnhandledException",
                message="Unexpected error during validation",
                details={"bucket": bucket, "key": key, "error": str(exc)},
            )
            errors.append(error)
            summary = ValidationSummary(valid=False, errors=[error], warnings=[])

        results.append(
            {
                "object": obj,
                "metadata": metadata if "metadata" in locals() else {},
                "validation": summary.as_dict(),
            }
        )

    response = {
        "status": "FAILED" if errors else "SUCCEEDED",
        "objects": results,
        "errors": [err.as_dict() for err in errors],
    }

    if errors:
        raise ValidationFailedException.from_errors(errors, payload=response)

    logger.info("Validation succeeded for %d object(s)", len(results))
    return response
