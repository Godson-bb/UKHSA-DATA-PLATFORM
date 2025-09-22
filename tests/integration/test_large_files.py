from unittest.mock import patch

from src.glue import large_file_validation


class StubDataFrame:
    def __init__(self, row_count, columns=None):
        self._row_count = row_count
        self.columns = columns or large_file_validation.REQUIRED_COLUMNS

    def count(self):
        return self._row_count


def test_large_file_validation_success():
    df = StubDataFrame(row_count=100)

    with patch.object(large_file_validation, "_count_nulls", return_value=0):
        summary = large_file_validation._validate_dataframe(df)

    assert summary["row_count"] == 100
    assert "errors" not in summary


def test_large_file_validation_null_ratio_failure():
    df = StubDataFrame(row_count=10)

    with patch.object(large_file_validation, "_count_nulls", side_effect=[0, 0, 5]):
        summary = large_file_validation._validate_dataframe(df)

    assert summary["errors"]
