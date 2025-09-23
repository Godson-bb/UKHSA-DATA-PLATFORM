# Scaling Guidance

This document outlines operational levers for handling scale on the data ingestion platform, supporting up to 1,000+ uploads and spikes (e.g., month-end 50 files/15 minutes). Focus on concurrency, monitoring, and automation while integrating FinOps controls.

## Lambda Concurrency
- Validation, retry, and distribution Lambdas are CPU-bound on parsing; set reserved concurrency to 100 in production (Terraform variable) to absorb spikes without throttling.
- Enable provisioned concurrency (e.g., 20) if ingestion windows are predictable (weekly end-of-day Fridays) to eliminate cold starts; monitor via CloudWatch with a throttles >5% alarm.
- Use Lambda layers for shared libraries (`pandera`, regex packages) to optimize package sizes and deployment speed.

## Glue Job Throughput
- Set `MaxConcurrentRuns=1` per Glue job to protect the Glue catalog and Athena from parallel updates; increase to 5 cautiously after testing.
- Monitor `glue.metrics.executions` and queue depth; if jobs queue (>10 pending), scale vertically (e.g., `G.2X` workers, temporary DPU cap 10) or horizontally by repartitioning large files in validation Lambda/Glue.
- For cron-batched runs (`0 2 * * ?` via EventBridge), ensure off-peak scheduling reduces contention; add auto-scaling if daily large-file accumulations exceed 1 TB.

## S3 Ingestion Bucket
- S3 scales automatically, but monitor request rates (alarms >3,000 RPS); leverage prefixes `{org}/{dataset}/{yyyy}/{mm}/{dd}/` in `system-upload-{env}` for sharding and isolation.
- Enable S3 Transfer Acceleration for distant DAs (e.g., Northern Ireland) to cut latency; tag buckets by dataset for cost allocation.
- For large files (>5 GB), route to Glue to avoid S3 `GetObject` spikes; apply Intelligent-Tiering to minimize storage costs post-30 days.

## Step Functions
- Standard workflows handle thousands of concurrent executions by default; for bursts >1,000 (e.g., quarterly spikes), request limit increases via AWS Support.
- Monitor transitions ($0.025/1,000) and durations via CloudWatch; add alarms for failure rates >5% or executions >500/hour.

## PII Detection
- Macie scans are scoped to upload prefixes for efficiency; integrate custom identifiers within Step Functions (no separate “Macie-style” Lambda).
- Use S3 Select for sampling in the validation Lambda to tune sensitivity without full scans; adjust regex thresholds if false positives exceed 5% (handled in code, not env variables).

## DLQ and Error Handling
- Monitor SQS DLQ depth (`system-validation-dlq-{env}`); set alarms >10 messages and increase retry Lambda concurrency (reserved 20) for persistent failures.
- Auto-scale the DLQ processor for high retry volumes; integrate with Cost Anomaly Detection to alert on spike costs (~$0.02 per retry).

## Athena and Power BI
- Set workgroup concurrency limits (10 queries) and spend budgets ($5/day) to prevent scan cost overruns; enforce partitions/projections in views.
- Monitor query execution metrics; for high DA usage, add result caching or optimize `.pbit` templates to reduce repeated scans.

## Automation
- GitHub Actions CI/CD pipelines package Lambda/Glue in parallel, enabling sub-10-minute rollouts; use Terraform plan/apply with `tfsec` for cost/security checks.
- Manage environment updates via Terraform workspaces (dev/test/prod); preview impacts with `terraform plan` before applying.
- Phase 2 preparation: For direct database integrations, add API Gateway throttling (1,000 RPS) and monitor new triggers in Step Functions.
