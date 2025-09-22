# Data Ingestion Workflow

This document describes the orchestration implemented in the UKHSA data platform.

## High-level Flow

1. Data providers upload files into the **ingestion S3 bucket** under the `upload/{org}/{dataset}/` prefix using SSO + MFA.
2. S3 events invoke the **Step Functions state machine** which tracks the execution with a unique ID.
3. The first task calls the **PII detection Lambda** fronting Macie to ensure no sensitive identifiers are present. PII findings branch to quarantine and trigger alerts.
4. Clean files proceed to the **validation Lambda** (or the **large-file Glue validation job** when size ≥ 5 GB) where schema, business rules, and quality checks are enforced.
5. On validation success, the workflow launches the **Glue standardisation job** to convert data to Parquet, apply harmonisation rules, and register partitions.
6. Once curated, a lightweight **distribution Lambda** copies the dataset into the download bucket for authorised partners.
7. Success and failure notifications are published to SNS/SES, and observability data lands in CloudWatch metrics/logs.

## State Machine States

- `MacieScan`: Executes the Macie-backed Lambda and captures findings.
- `CheckPiiResult`: Routes to quarantine notification if findings exist.
- `RouteBySize`: Directs large files to the Glue validation job, small files to the validation Lambda.
- `ValidateSmallFile` / `ValidateLargeFile`: Enforce data contracts and quality rules; failures raise detailed alerts.
- `RunStandardisationJob`: Transforms validated data to curated Parquet with partitioning.
- `PrepareDownload`: Copies curated objects into the download bucket structure.
- `NotifySuccess` / `NotifyValidationFailure` / `NotifyGenericFailure`: Communicate outcome to operations and data providers.

## Error Handling

- Macie or validation exceptions trigger dedicated failure notifications with remediation details.
- Glue job errors bubble up through Step Functions and into the operations alert topic.
- Failures that reach the DLQ trigger CloudWatch alarms and can be replayed via the DLQ processor Lambda.

## Observability

- CloudWatch dashboards track Lambda invocation counts, Step Functions execution outcomes, Glue runtime, and DLQ depth.
- Structured JSON logs emit `execution_id`, `object.uri`, and `dataset` to aid tracing across components.
- SNS notifications provide immediate context (status, dataset, findings) for the on-call team.

Refer to `docs/operations/runbook.md` for incident-handling guidance.
