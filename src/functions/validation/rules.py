from __future__ import annotations

import csv
from dataclasses import dataclass, field
from typing import Any, Dict, Iterable, List, Optional


@dataclass
class ValidationError:
    code: str
    message: str
    details: Optional[Dict[str, Any]] = None

    def as_dict(self) -> Dict[str, Any]:
        return {"code": self.code, "message": self.message, "details": self.details or {}}


@dataclass
class ValidationWarning:
    code: str
    message: str
    details: Optional[Dict[str, Any]] = None

    def as_dict(self) -> Dict[str, Any]:
        return {"code": self.code, "message": self.message, "details": self.details or {}}


@dataclass
class ValidationSummary:
    valid: bool
    errors: List[ValidationError] = field(default_factory=list)
    warnings: List[ValidationWarning] = field(default_factory=list)
    metrics: Dict[str, Any] = field(default_factory=dict)

    def as_dict(self) -> Dict[str, Any]:
        return {
            "valid": self.valid,
            "errors": [error.as_dict() for error in self.errors],
            "warnings": [warning.as_dict() for warning in self.warnings],
            "metrics": self.metrics,
        }


class ValidationFailedException(Exception):
    """Raised when validation fails for one or more rules."""

    def __init__(self, message: str, summary: ValidationSummary):
        super().__init__(message)
        self.summary = summary

    @classmethod
    def from_errors(cls, errors: Iterable[ValidationError], payload: Optional[Dict[str, Any]] = None) -> "ValidationFailedException":
        summary = ValidationSummary(valid=False, errors=list(errors))
        if payload is not None:
            summary.metrics["payload"] = payload
        return cls("Validation failed", summary)


class BaseRule:
    """Interface for validation rules."""

    code = "BaseRule"

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        raise NotImplementedError


class RequiredMetadataRule(BaseRule):
    code = "RequiredMetadata"

    def __init__(self, required_fields: Optional[List[str]] = None):
        self.required_fields = required_fields or ["content_type", "size_bytes"]

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        errors: List[ValidationError] = []
        for field in self.required_fields:
            if field not in metadata or metadata.get(field) in (None, ""):
                errors.append(
                    ValidationError(
                        code=self.code,
                        message=f"Missing required metadata field '{field}'",
                        details={"field": field},
                    )
                )
        return ValidationSummary(valid=not errors, errors=errors)


class ContentTypeRule(BaseRule):
    code = "ContentType"

    def __init__(self, allowed: Optional[List[str]] = None):
        self.allowed = allowed or ["text/csv", "application/gzip"]

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        content_type = metadata.get("content_type")
        if not content_type:
            return ValidationSummary(valid=False, errors=[ValidationError(code=self.code, message="Missing content type")])
        if content_type not in self.allowed:
            return ValidationSummary(
                valid=False,
                errors=[
                    ValidationError(
                        code=self.code,
                        message="Unsupported content type",
                        details={"content_type": content_type, "allowed": self.allowed},
                    )
                ],
            )
        return ValidationSummary(valid=True)


class FileSizeRule(BaseRule):
    code = "FileSize"

    def __init__(self, max_bytes: int = 7 * 1024 * 1024 * 1024):
        self.max_bytes = max_bytes

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        size = metadata.get("size_bytes")
        if size is None:
            return ValidationSummary(valid=False, errors=[ValidationError(code=self.code, message="Missing size metadata")])
        if size > self.max_bytes:
            return ValidationSummary(
                valid=False,
                errors=[
                    ValidationError(
                        code=self.code,
                        message="File exceeds maximum supported size",
                        details={"size_bytes": size, "max_bytes": self.max_bytes},
                    )
                ],
            )
        return ValidationSummary(valid=True, metrics={"size_bytes": size})


class CsvHeaderRule(BaseRule):
    code = "CsvHeader"

    def __init__(self, required_columns: Optional[List[str]] = None):
        self.required_columns = required_columns or ["nhs_number", "specimen_date", "result"]

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        if not rows:
            return ValidationSummary(
                valid=False,
                errors=[ValidationError(code=self.code, message="No rows returned from sample")],
            )
        headers = {key for row in rows for key in row.keys() if key}
        missing = [col for col in self.required_columns if col not in headers]
        if missing:
            return ValidationSummary(
                valid=False,
                errors=[
                    ValidationError(
                        code=self.code,
                        message="Missing required CSV columns",
                        details={"missing_columns": missing},
                    )
                ],
            )
        return ValidationSummary(valid=True)


class NullRatioRule(BaseRule):
    code = "NullRatio"

    def __init__(self, threshold: float = 0.2):
        self.threshold = threshold

    def evaluate(
        self,
        metadata: Dict[str, Any],
        rows: List[Dict[str, Any]],
        context: Dict[str, Any],
    ) -> ValidationSummary:
        if not rows:
            return ValidationSummary(valid=True)

        null_counts: Dict[str, int] = {}
        total_rows = 0
        for row in rows:
            total_rows += 1
            for key, value in row.items():
                if value in (None, "", "NULL", "null"):
                    null_counts[key] = null_counts.get(key, 0) + 1

        warnings: List[ValidationWarning] = []
        for column, count in null_counts.items():
            ratio = count / total_rows
            if ratio > self.threshold:
                warnings.append(
                    ValidationWarning(
                        code=self.code,
                        message=f"Column '{column}' has {ratio:.1%} null values",
                        details={"column": column, "ratio": ratio},
                    )
                )
        return ValidationSummary(valid=True, warnings=warnings)


class ValidationRuleEngine:
    """Executes a suite of validation rules over metadata and row samples."""

    def __init__(
        self,
        reference_bucket: Optional[str],
        s3_client: Any,
        rules: Optional[List[BaseRule]] = None,
        sample_size: int = 1000,
    ) -> None:
        self.reference_bucket = reference_bucket
        self.s3_client = s3_client
        self.rules = rules or self._default_rules()
        self.sample_size = sample_size

    def _default_rules(self) -> List[BaseRule]:
        return [
            RequiredMetadataRule(),
            ContentTypeRule(),
            FileSizeRule(),
            CsvHeaderRule(),
            NullRatioRule(),
        ]

    def validate(self, metadata: Dict[str, Any], rows: Iterable[Dict[str, Any]]) -> ValidationSummary:
        context: Dict[str, Any] = {"reference_bucket": self.reference_bucket}
        rows_list = list(rows)
        aggregate_errors: List[ValidationError] = []
        aggregate_warnings: List[ValidationWarning] = []
        aggregate_metrics: Dict[str, Any] = {"sample_row_count": len(rows_list)}

        for rule in self.rules:
            summary = rule.evaluate(metadata=metadata, rows=rows_list, context=context)
            aggregate_errors.extend(summary.errors)
            aggregate_warnings.extend(summary.warnings)
            aggregate_metrics.update(summary.metrics)

        valid = not aggregate_errors
        summary = ValidationSummary(valid=valid, errors=aggregate_errors, warnings=aggregate_warnings, metrics=aggregate_metrics)
        if not valid:
            raise ValidationFailedException("Validation rule failure", summary)
        return summary


def parse_csv(buffer: str) -> List[Dict[str, Any]]:
    """Utility to parse a CSV buffer into dictionaries."""
    if not buffer.strip():
        return []
    reader = csv.DictReader(buffer.splitlines())
    return list(reader)
