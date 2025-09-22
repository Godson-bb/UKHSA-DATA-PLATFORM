"""Shared validation utilities for Lambda functions and Glue jobs."""

import re
from datetime import datetime
from typing import Iterable, Optional

__all__ = [
    "normalise_header",
    "parse_iso8601",
    "is_valid_nhs_number",
    "mask_pii_values",
]


_NHS_NUMBER_PATTERN = re.compile(r"^(\d{3})(\d{3})(\d{4})$")


def normalise_header(header: str) -> str:
    """Normalise header strings to lowercase snake_case."""
    return header.strip().lower().replace(" ", "_")


def parse_iso8601(value: str) -> Optional[datetime]:
    """Attempt to parse a string into a datetime object."""
    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00"))
    except (ValueError, AttributeError):
        return None


def is_valid_nhs_number(value: str) -> bool:
    """Simple checksum validation for NHS numbers using modulus 11."""
    match = _NHS_NUMBER_PATTERN.match(value or "")
    if not match:
        return False
    digits = [int(d) for d in match.group(0)]
    checksum = sum(d * (10 - i) for i, d in enumerate(digits[:-1]))
    remainder = checksum % 11
    check_digit = 11 - remainder
    if check_digit == 11:
        check_digit = 0
    if check_digit == 10:
        return False
    return check_digit == digits[-1]


def mask_pii_values(values: Iterable[str]) -> Iterable[str]:
    """Mask string values that look like NHS numbers by keeping last 3 digits."""
    for value in values:
        if isinstance(value, str) and _NHS_NUMBER_PATTERN.match(value):
            yield f"******{value[-3:]}"
        else:
            yield value
