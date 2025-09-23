# Test Strategy

This strategy covers validation logic, orchestration (Step Functions), Glue processing (including cron batching), security controls, distribution pathways, and analytics (Athena/Power BI) for the UKHSA data-sharing platform.

## Scope
- Focus on non-PII aggregates: test data contracts enforcement, PII quarantine, standardization to Parquet, partitioning, disclosure control, and end-to-end flows.
- Exclude external dependencies (e.g., real DA uploads); use synthetic data.
- Phase 2: add tests for direct database integrations (e.g., API triggers).

## Testing Levels

### Unit Tests
- Lambda validation rules (`tests/unit/test_validation.py`): use `pytest` with synthetic payloads covering required columns, datatypes, enums, nulls, timeliness, deduplication; ensure XLSX/XML uploads are rejected (force CSV).
- PII detection: test regex heuristics (emails, NHS numbers, postcodes) with examples; integrate with `pandera` for schema enforcement.
- DLQ processor: verify retry behaviour (up to three attempts) versus alerting; mock `boto3` for SQS and Step Functions.
- Distribution Lambda: validate prefix rewrites to `system-download-{env}` and failure handling (copy errors, permissions).
- Glue PySpark stubs (`tests/unit/test_glue_etl.py`): test standardization, partitioning (`ingest_date`, `region`), and suppression rules (counts <5 rendered as `'<5>'`).

### Integration Tests
- End-to-end: mock S3 uploads to trigger Step Functions; verify Macie → validation → Glue → Athena view population → Power BI refresh (use an ODBC simulator).
- Concurrency: simulate parallel uploads (e.g., 50 files) to exercise Lambda scaling and Glue queue behaviour.
- Notifications: validate SNS/SES delivery (fan-out to email/Slack) with detailed payloads (top 10 failing rows).

### System Tests
- Deploy to sandbox and trigger real Step Functions executions with sample files (clean CSV, reject XLSX, XML parse path, PII-laden file routed to `system-quarantine-{env}`).
- Verify Macie integration by uploading synthetic PII data; expect quarantine branch, SNS alert, and log entry in `system-validation-logs-{env}`.
- Validate Glue output structure in `system-curated-{env}`, Athena table registration, and view queries with suppression applied.
- Test EventBridge cron schedule (`0 2 * * ?`) for large-file batches; confirm off-peak execution.

### Performance & Load
- Benchmark Lambda/Step Functions execution times for 1 MB, 50 MB, and 200 MB files (targets: <5 minutes per run).
- Stress Glue with 5 GB+ files to confirm large-file branch operation; monitor DPU usage (cap at 10) and concurrency (`MaxConcurrentRuns` up to 5).
- Observe Athena query times (<5 seconds) and Power BI refresh durations (<2 minutes) post-ingestion; simulate up to 1 TB of aggregated data.

### Security Testing
- IAM/Terraform linting: run `tfsec` for policies and `terraform validate` for IaC correctness.
- Macie red-team drills: inject curated PII to test false positive handling (target <5% rate).
- Bucket policies: confirm no public access via `aws s3api get-bucket-policy-status`; validate explicit denies for cross-organisation reads.
- Disclosure control: query Athena views to ensure suppression works; conduct penetration tests assessing re-identification resilience.

## Tooling
- CI pipeline (GitHub Actions) runs unit and integration suites on pull requests; includes `pylint` for Python and `tfsec` for Terraform.
- Local development uses `.env.sample` for variables and `moto`/`boto3` mocks for AWS services (S3, Step Functions, Macie).
- Glue/system tests execute through feature-branch pipelines; use AWS LocalStack for mocks or the dedicated dev environment.
- Performance testing leverages Apache JMeter; CloudWatch metrics capture runtime data.

## Test Data Management
- Maintain synthetic datasets in `tests/data/` (e.g., `weekly_incidence_good.csv`, `pii_bad.xlsx`, `large_5gb.parquet`) for each dataset/contract.
- Avoid sensitive or real data in dev/test; use generators to create aggregates (random cases ≥0).
- FinOps simulations: mock lifecycle events and budget alerts (e.g., Athena spend limits).

## Exit Criteria
- Achieve ≥95% unit test coverage (lines/branches) across validation and Glue rule modules (`pytest-cov`).
- All critical integration and system tests pass in CI/dev environments (including 100% success for PII quarantine scenarios).
- Successful dry-run ingestion for each data contract in staging, with Athena views and Power BI templates verified.
- No outstanding HIGH-severity findings from security scans/`tfsec`; alarms tested for triggering.
