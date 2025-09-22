# Cost Optimisation

## Storage

- Enable S3 Intelligent-Tiering on archival prefixes (`validated/`, `failed/`) to downshift infrequently accessed objects automatically.
- Configure lifecycle rules to delete raw upload files after successful downstream replication.

## Compute

- Right-size Lambda memory: profiling indicates 512 MB offers the best balance of CPU and runtime. Periodically reassess using Lambda Power Tuning.
- Consolidate shared libraries into Lambda layers to avoid repeated packaging of large dependencies.
- Schedule Glue jobs outside business hours where possible to benefit from lower spot capacity contention.

## Data scanning

- Use S3 Select for sampling rather than downloading entire objects in Lambda; this keeps data transfer fees minimal.
- Partition Glue job inputs to avoid re-reading unchanged data.

## Monitoring

- Aggregate CloudWatch metrics using metric math and disable high-cardinality dimensions to reduce ingestion costs.
- Stream logs to S3 with custom retention policies; keep only 14 days of Lambda logs in CloudWatch Logs and archive the rest.

## Tooling

- The deployment pipeline validates changes via feature branches, avoiding unnecessary full-environment deployments.
- Integrate cost anomaly detection to alert on unexpected spikes, especially in the Glue and Macie services.
