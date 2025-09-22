import io
import logging
from typing import Any, Dict, Iterable, List

from botocore.exceptions import ClientError

from .rules import parse_csv

logger = logging.getLogger(__name__)


class S3ReadError(Exception):
    """Raised when S3 object data cannot be retrieved."""


class S3ObjectReader:
    """Utility to fetch metadata and sample records from S3."""

    def __init__(self, s3_client: Any, bucket: str, key: str) -> None:
        self.s3_client = s3_client
        self.bucket = bucket
        self.key = key
        self._metadata: Dict[str, Any] | None = None

    def fetch_metadata(self) -> Dict[str, Any]:
        """Return cached HEAD object metadata."""
        if self._metadata is not None:
            return self._metadata
        try:
            response = self.s3_client.head_object(Bucket=self.bucket, Key=self.key)
        except ClientError as exc:
            raise S3ReadError(f"Unable to fetch metadata for s3://{self.bucket}/{self.key}: {exc}") from exc

        metadata = {
            "bucket": self.bucket,
            "key": self.key,
            "size_bytes": response.get("ContentLength"),
            "content_type": response.get("ContentType"),
            "last_modified": response.get("LastModified").isoformat() if response.get("LastModified") else None,
            "etag": response.get("ETag"),
            "metadata": response.get("Metadata", {}),
        }
        self._metadata = metadata
        return metadata

    def iter_sample_rows(self, max_rows: int = 1000) -> Iterable[Dict[str, Any]]:
        metadata = self.fetch_metadata()
        content_type = metadata.get("content_type", "") or ""
        if self.key.endswith(".csv") or "csv" in content_type:
            try:
                return self._select_csv_rows(max_rows=max_rows)
            except (ClientError, S3ReadError) as exc:
                logger.warning("Falling back to GetObject for %s due to %s", self.key, exc)
                return self._get_object_rows(max_rows=max_rows)
        return []

    def _select_csv_rows(self, max_rows: int) -> List[Dict[str, Any]]:
        expression = "SELECT * FROM S3Object"
        try:
            result = self.s3_client.select_object_content(
                Bucket=self.bucket,
                Key=self.key,
                ExpressionType="SQL",
                Expression=expression,
                InputSerialization={"CSV": {"FileHeaderInfo": "USE"}, "CompressionType": "NONE"},
                OutputSerialization={"CSV": {}},
            )
        except ClientError as exc:
            raise S3ReadError(f"S3 Select not supported for {self.key}: {exc}") from exc

        buffer = io.StringIO()
        records_received = 0
        for payload_event in result["Payload"]:
            if "Records" in payload_event:
                chunk = payload_event["Records"]["Payload"].decode("utf-8")
                buffer.write(chunk)
                records_received += chunk.count("\n")
                if records_received >= max_rows + 1:  # include header line
                    break
            elif "End" in payload_event:
                break

        content = buffer.getvalue()
        rows = parse_csv(content)
        return rows[:max_rows]

    def _get_object_rows(self, max_rows: int) -> List[Dict[str, Any]]:
        try:
            response = self.s3_client.get_object(Bucket=self.bucket, Key=self.key, Range=f"bytes=0-{8 * 1024 * 1024}")
        except ClientError as exc:
            raise S3ReadError(f"Unable to download sample for s3://{self.bucket}/{self.key}: {exc}") from exc

        body = response["Body"].read().decode("utf-8")
        rows = parse_csv(body)
        return rows[:max_rows]
