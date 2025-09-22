import logging
import os
from typing import Any, Dict

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

s3_client = boto3.client("s3")


def _get_env(var: str, default: str | None = None) -> str | None:
    value = os.getenv(var, default)
    return value


class DistributionError(Exception):
    """Raised when curated data cannot be prepared for download."""


def _derive_curated_key(upload_key: str, curated_prefix: str) -> str:
    if upload_key.startswith("upload/"):
        return upload_key.replace("upload/", curated_prefix, 1)
    return f"{curated_prefix.rstrip('/')}/{upload_key}"


def _derive_download_key(curated_key: str, curated_prefix: str, download_prefix: str) -> str:
    if curated_key.startswith(curated_prefix):
        suffix = curated_key[len(curated_prefix) :]
    else:
        suffix = curated_key
    return f"{download_prefix}{suffix.lstrip('/')}"


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:  # pragma: no cover - AWS entrypoint
    download_bucket = _get_env("DOWNLOAD_BUCKET") or event.get("download_bucket")
    curated_bucket = _get_env("CURATED_BUCKET") or event.get("curated_bucket")
    curated_prefix = _get_env("CURATED_PREFIX", "curated/")
    download_prefix = _get_env("DOWNLOAD_PREFIX", "download/")

    if not download_bucket:
        raise DistributionError("DOWNLOAD_BUCKET environment variable not configured")
    if not curated_prefix.endswith("/"):
        curated_prefix = f"{curated_prefix}/"
    if not download_prefix.endswith("/"):
        download_prefix = f"{download_prefix}/"

    object_info = event.get("object") or {}
    curated_uri = event.get("curated_uri")

    if curated_uri:
        if not curated_uri.startswith("s3://"):
            raise DistributionError(f"Unsupported curated URI: {curated_uri}")
        bucket_and_key = curated_uri[5:]
        source_bucket, _, source_key = bucket_and_key.partition("/")
    else:
        if not object_info:
            raise DistributionError("Missing object details to derive curated location")
        upload_key = object_info.get("key")
        if not upload_key:
            raise DistributionError("Missing object key for distribution")
        source_bucket = curated_bucket or object_info.get("bucket")
        if not source_bucket:
            raise DistributionError("CURATED_BUCKET environment variable not configured")
        source_key = _derive_curated_key(upload_key, curated_prefix)

    destination_key = _derive_download_key(source_key, curated_prefix, download_prefix)

    try:
        s3_client.copy_object(
            Bucket=download_bucket,
            CopySource={"Bucket": source_bucket, "Key": source_key},
            Key=destination_key,
            MetadataDirective="COPY",
        )
    except ClientError as exc:
        logger.error("Failed to copy object for distribution: %s", exc)
        raise DistributionError(str(exc)) from exc

    logger.info("Prepared download object s3://%s/%s", download_bucket, destination_key)
    return {
        "download_bucket": download_bucket,
        "download_key": destination_key,
        "source_bucket": source_bucket,
        "source_key": source_key,
    }
