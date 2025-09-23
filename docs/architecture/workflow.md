# Data Ingestion Workflow

This document describes the Step Functions orchestration implemented in the UKHSA data platform for non-PII aggregate disease data sharing between UKHSA teams and Devolved Administrations (DAs).

## High-Level Flow

1. **Upload** – Data providers extract from source databases and upload files (CSV, XML, XLSX) to the S3 upload bucket (`system-upload-{env}`) under `{org}/{dataset}/{yyyy}/{mm}/{dd}/file.{csv|xlsx|xml}` using SSO + MFA and role-based IAM. The structure supports weekly, monthly, quarterly, and annual frequencies. Phase 2 will introduce direct database integrations.
2. **Orchestration start** – S3 events invoke the Step Functions state machine with a unique execution ID for traceability.
3. **Macie scan** – Step Functions calls the PII detection Lambda (fronting Macie with custom UK health identifiers) to check for sensitive data; clean files proceed, PII detections branch to quarantine.
4. **Validation** – Files route by size: the validation Lambda processes small files (<5 GB) enforcing JSON data contracts (schema, enums, timeliness, deduplication, regex for forbidden patterns); the Glue validation job processes large files (>5 GB) using PySpark checks.
5. **Standardization ETL** – On successful validation, Step Functions launches the Glue standardization job (event-driven or cron-scheduled at 2 AM daily via `0 2 * * ?`) to convert outputs to Parquet (Snappy compression, 128–512 MB targets), apply harmonization and suppression (counts <5 represented as `<5>`), add partitions (e.g., `ingest_date=YYYY-MM-DD`, `region=REGION`), and register tables in the Glue Data Catalog for Athena.
6. **Distribution prep** – A lightweight distribution Lambda copies curated outputs to the download bucket (`system-download-{env}`) for DA extraction via presigned URLs or SSO read-only roles.
7. **Notifications & logging** – Step Functions publishes success or failure to SNS (fan-out to SES emails with top 10 row errors and remediation guidance, plus Slack/Teams). Validation details (standardizations, substitutions, drops) are written as JSON to the validation-logs bucket (`system-validation-logs-{env}`); metrics and logs flow to CloudWatch.

## State Machine States

- **MacieScan** – Invokes the Macie-backed Lambda and captures findings.
- **CheckPiiResult** – Branches to quarantine and notification paths if PII is detected.
- **RouteBySize** – Directs the workflow to Lambda (small files) or Glue (large files/cron batched).
- **ValidateSmallFile / ValidateLargeFile** – Enforce data contracts and quality rules; UKHSA data engineers maintain the Python code in GitHub. Failures alert with dataset-specific detail.
- **RunStandardisationJob** – Executes the Glue job that transforms data into curated Parquet within `system-curated-{env}`.
- **PrepareDownload** – Copies curated outputs to the download bucket for consumption.
- **NotifySuccess / NotifyValidationFailure / NotifyGenericFailure** – Send outcome-specific alerts to stakeholders.

## Error Handling

- **PII or validation exceptions** – Branch to quarantine (`system-quarantine-{env}`), delete the original upload, and notify via SNS/SES with findings and remediation steps.
- **Glue job errors** – Propagate through Step Functions to alert topics for immediate operational response.
- **System failures** – Route to SQS DLQs, trigger CloudWatch alarms, and replay via the DLQ processor Lambda (low-priority retries up to three times).

## Observability

- **CloudWatch dashboards** – Track Lambda invocations, Step Functions outcomes, Glue runtimes, DLQ depth, pass/fail rates, latency, and alarms (e.g., failure rate >5%).
- **Structured logs** – Emit JSON with `execution_id`, `object_uri`, and `dataset` for traceability; all uploads (success and failure) log to the validation-logs bucket.
- **SNS notifications** – Provide immediate context (status, dataset, errors) for on-call teams and integrate with Power BI for platform visibility.

Refer to `docs/operations/runbook.md` for incident handling, retention policies (upload: 30 days, validation logs: 400 days, curated data: 3 years), and FinOps guardrails.
