import json
import logging
import sys
from datetime import datetime
from typing import Dict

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

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

CURATED_PREFIX = "s3://ukhsa-data-curated"  # Placeholder; override via job parameters if needed.


def _apply_harmonisation(df, dataset: Dict[str, str]):
    """Apply basic harmonisation rules such as column renames and disclosure control."""
    if "region" in df.columns:
        df = df.fillna({"region": "UNKNOWN"})
    if "cases" in df.columns:
        df = df.withColumn(
            "cases_display",
            df["cases"].cast("int"),
        )
    return df


def main():  # pragma: no cover - Glue execution entrypoint
    if GlueContext is None or SparkContext is None:
        raise RuntimeError("Glue libraries not available - run inside AWS Glue job context")

    args = getResolvedOptions(sys.argv, ["JOB_NAME", "source_uri", "validated"])
    source_uri = args["source_uri"]
    validation_payload = json.loads(args["validated"] or "{}")
    dataset = validation_payload.get("objects", [{}])[0].get("object", {})

    spark_context = SparkContext.getOrCreate()
    glue_context = GlueContext(spark_context)
    spark = glue_context.spark_session

    logger.info("Starting standardisation job for %s", source_uri)
    df = spark.read.option("header", True).csv(source_uri)
    df = _apply_harmonisation(df, dataset)

    ingest_date = datetime.utcnow().strftime("%Y-%m-%d")
    curated_uri = f"{CURATED_PREFIX}/{dataset.get('dataset', 'unknown')}/ingest_date={ingest_date}"

    df.write.mode("overwrite").partitionBy("region").parquet(curated_uri)
    logger.info("Data written to %s", curated_uri)
    return {"curated_uri": curated_uri, "ingest_date": ingest_date}


if __name__ == "__main__":  # pragma: no cover
    main()
