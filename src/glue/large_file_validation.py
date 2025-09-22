import json
import logging
import sys
from typing import Any, Dict

try:  # pragma: no cover - Glue runtime dependency
    from awsglue.context import GlueContext
    from awsglue.utils import getResolvedOptions
except ImportError:  # pragma: no cover - allows local unit testing without Glue libs
    GlueContext = None  # type: ignore

    def getResolvedOptions(argv, options):
        raise RuntimeError("awsglue library not available; run within AWS Glue environment")

try:  # pragma: no cover
    from pyspark.context import SparkContext
except ImportError:  # pragma: no cover - Glue runtime dependency
    SparkContext = None  # type: ignore

REQUIRED_COLUMNS = ["nhs_number", "specimen_date", "result"]
MAX_NULL_RATIO = 0.2

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)


def _count_nulls(df, column: str) -> int:
    """Return the number of null or empty values for a given column."""
    return df.filter(df[column].isNull() | (df[column] == "")).count()


def _validate_dataframe(df) -> Dict[str, Any]:
    summary: Dict[str, Any] = {}

    total_count = df.count()
    summary["row_count"] = total_count
    if total_count == 0:
        summary["errors"] = ["Dataset is empty"]
        return summary

    missing_columns = [column for column in REQUIRED_COLUMNS if column not in df.columns]
    if missing_columns:
        summary["errors"] = [f"Missing required columns: {', '.join(missing_columns)}"]
        return summary

    null_ratios: Dict[str, float] = {}
    for column in REQUIRED_COLUMNS:
        null_count = _count_nulls(df, column)
        null_ratio = null_count / total_count
        null_ratios[column] = null_ratio
    summary["null_ratios"] = null_ratios
    breaches = {col: ratio for col, ratio in null_ratios.items() if ratio > MAX_NULL_RATIO}
    if breaches:
        summary["errors"] = [f"Columns exceed null threshold: {breaches}"]
    return summary


def main():  # pragma: no cover - Glue execution entrypoint
    if GlueContext is None or SparkContext is None:
        raise RuntimeError("Glue libraries not available - run inside AWS Glue job context")

    args = getResolvedOptions(sys.argv, ["JOB_NAME", "s3_uri", "metadata"])
    spark_context = SparkContext.getOrCreate()
    glue_context = GlueContext(spark_context)
    spark = glue_context.spark_session

    s3_uri = args["s3_uri"]
    metadata = json.loads(args["metadata"])

    logger.info("Starting large file validation job for %s", s3_uri)
    df = spark.read.option("header", True).csv(s3_uri)
    summary = _validate_dataframe(df)
    summary["metadata"] = metadata

    if summary.get("errors"):
        logger.error("Large file validation failed: %s", summary["errors"])
        raise Exception(json.dumps(summary))

    logger.info("Large file validation succeeded: %s", json.dumps(summary))
    return summary


if __name__ == "__main__":  # pragma: no cover
    main()
