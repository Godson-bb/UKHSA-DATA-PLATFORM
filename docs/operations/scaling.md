# Scaling Guidance

This document outlines operational levers for handling scale on the data ingestion platform.

## Lambda concurrency

- The validation Lambda is CPU bound when parsing large CSV chunks; set a reserved concurrency of at least 20 for production to absorb upload spikes.
- Configure provisioned concurrency if ingestion windows are predictable to eliminate cold starts for the first events.

## Glue job throughput

- The Glue job runs with `MaxConcurrentRuns = 1` to protect downstream dependencies. Increase cautiously after validating that the data lake storage and catalog can handle parallel updates.
- Monitor the `glue.metrics.executions` metric. If jobs queue, consider horizontal scaling by partitioning large files before upload or scaling vertically by increasing the worker type.

## S3 ingestion bucket

- S3 automatically scales but be mindful of **request rate limits**. Partition uploads across logical prefixes like `uploads/yyyy/mm/dd/` to benefit from S3 sharding.
- Enable S3 Transfer Acceleration for geographically distant partners to reduce latency.

## Step Functions

- Standard workflows support thousands of concurrent executions by default. For sustained bursts exceeding 5k concurrent executions, request a limit increase via AWS Support.

## PII detection

- The Macie-style Lambda processes samples rather than full datasets to maintain predictable execution times. Adjust `PII_SAMPLE_SIZE` in Lambda environment variables if detection sensitivity needs tuning.

## Automation

- Deployment pipelines package Lambdas and Glue scripts in parallel allowing rollouts in under ten minutes.
- Stack updates use CloudFormation change sets to predict impacts before applying across environments.
