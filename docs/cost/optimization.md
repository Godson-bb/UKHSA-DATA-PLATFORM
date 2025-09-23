# Cost Optimization

This document outlines FinOps guardrails for the UKHSA data-sharing platform, focusing on storage, compute, scanning, monitoring, and tooling. These controls align with the platform architecture (e.g., S3 lifecycles, Glue batching, Athena budgets) to minimize costs while maintaining scalability and compliance. Estimated savings: $10–50/year on S3 and ~$0.44/hour on Glue via off-peak scheduling.

## Storage
- Enable S3 Intelligent-Tiering on infrequently accessed buckets and prefixes (e.g., `system-curated-{env}`, `system-download-{env}`, `system-quarantine-{env}`, `system-validation-logs-{env}`) to automatically downshift objects and save ~$10–50/year.
- Configure lifecycle rules: Upload bucket (`system-upload-{env}`) transitions to Infrequent Access after 30 days, then delete; validation logs transition to Glacier after 400 days; curated/download retain three years with object lock before IA transition. Delete raw uploads post-successful ETL to avoid duplication.

## Compute
- Right-size Lambda memory: set validation, distribution, and retry functions to 512 MB (per profiling) for optimal CPU/runtime balance; reassess quarterly using Lambda Power Tuning.
- Consolidate shared Python libraries (e.g., `pandera` for schemas, regex packages) into Lambda layers to reduce package sizes and deployment times.
- Schedule Glue jobs (large-file validation/ETL) off-peak via EventBridge cron (`0 2 * * ?`) to leverage lower contention, capping at 5–10 DPUs per job with auto-scaling disabled for predictability.
- Monitor Step Functions transitions ($0.025/1,000) and SQS DLQ messages (~$0.02/retry); limit DLQ processor retries to three.

## Data Scanning
- Use S3 Select within Lambda for sampling headers/values during validation to minimize data transfer fees versus full downloads.
- Partition Glue inputs/outputs (e.g., by `ingest_date`, `region`) to avoid re-scanning unchanged data and reduce processed gigabytes.
- Scope Macie scans to upload bucket prefixes only (e.g., `{org}/{dataset}/`), run weekly summaries to control $1/GB costs, and shift-left custom regex checks in Lambda/Glue for early detection.

## Monitoring
- Aggregate CloudWatch metrics with math expressions (e.g., average latency across Lambdas) and disable high-cardinality dimensions (e.g., per-dataset tags where not required) to lower ingestion fees.
- Stream logs to S3 with tailored retention: keep 14 days in CloudWatch Logs for hot access, archive older data to Glacier (aligning with the 400-day requirement for the validation-logs bucket).
- Set Athena workgroup budgets (e.g., $5/day query spend limits) and enforce optimized query guidelines (`SELECT` specific columns, leverage partitions/projections) to control scan costs.

## Tooling
- Use GitHub Actions CI/CD with feature branches to validate changes, avoiding full environment deployments unless necessary; integrate `tfsec` for IaC cost checks.
- Enable AWS Cost Anomaly Detection to surface spikes in high-cost services (Glue, Macie, Athena); tag resources by dataset and environment for allocation tracking.
