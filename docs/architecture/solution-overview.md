# Solution Overview

This document summarizes the design for handover to the data engineering squad. It outlines scope, responsibilities, key decisions, and the end-to-end ingestion flow for non-PII aggregate disease data sharing between UKHSA and Devolved Administrations (DAs).

## Objectives

- Securely ingest datasets from UKHSA teams and DAs (currently manual extraction from source databases; Phase 2 will deliver direct integrations).
- Enforce data contracts (versioned JSON schemas) to reject PII, schema breaches, or timeliness violations.
- Standardize validated data to curated Parquet with partitions, disclosure control, and governance metadata.
- Enable reliable distribution for Power BI dashboards and DA extractions via managed download paths.
- Provide observability, traceability, and compliance artifacts (logs, audits, lineage) for operational assurance.

## Primary Actors

| Actor | Responsibilities |
|-------|------------------|
| Data Providers (UKHSA teams, DAs) | Upload datasets to `system-upload-{env}` using SSO + MFA; respond to remediation notices. |
| Data Engineering Squad | Own Step Functions definitions, Lambda validation rules, Glue ETL scripts, and IaC modules. |
| Platform Operations | Monitor CloudWatch dashboards, alarms, costs, and SQS DLQs; execute runbooks when retries exhaust. |
| Compliance & Security | Maintain Macie classifiers, IAM policies, audit evidence, and quarterly access reviews. |

## End-to-End Workflow (Happy Path)

1. **Upload** – Authenticated user writes to `s3://system-upload-{env}/{org}/{dataset}/{frequency}/{yyyy}/{mm}/{dd}/file.{csv|xlsx|xml}`.
2. **Orchestration start** – S3 event triggers Step Functions with correlation IDs and dataset metadata.
3. **Macie scan** – Lambda proxy initiates Macie classification; PII hits branch to quarantine and notifications.
4. **Size-based routing** – Step Functions evaluates object size: `<5 GB` → Lambda validation; `≥5 GB` → Glue validation job (optionally cron batched at 2 AM).
5. **Validation & standardization** – Lambda or Glue enforces data contracts, converts formats, and materializes partitioned Parquet in `system-curated-{env}`.
6. **Distribution** – Validated outputs are registered in the Glue Data Catalog and copied to `system-download-{env}` for DA extraction; Athena views back Power BI dashboards.
7. **Observability** – CloudWatch logs, metrics, and SES/SNS notifications capture status; metadata persisted to `system-validation-logs-{env}`.

## Error Branches & Recovery

- **PII detected** – Object moved to `system-quarantine-{env}`, uploader and security notified, auto-delete scheduled at seven days.
- **Validation failure** – Errors recorded to validation logs, object flagged, remediation email sent with top failing rows, no curated output generated.
- **Systemic failure** – Step Functions publishes to SQS DLQ; `retry_dlq.py` Lambda executes up to three retries (~$0.02 per attempt) before escalating to operations.
- **Glue timeout** – Job metrics piped to alarms; runbook covers manual re-run or workload partitioning.

## Data Storage Layout

```
s3://system-upload-{env}/{org}/{dataset}/{frequency}/{yyyy}/{mm}/{dd}/file.{csv|xlsx|xml}
s3://system-validation-logs-{env}/{org}/{dataset}/{ingest_id}/error.json
s3://system-curated-{env}/{dataset}/ingest_date=YYYY-MM-DD/region={value}/part-*.snappy.parquet
s3://system-download-{env}/{org}/{dataset}/{yyyy}/{mm}/{dd}/validated_file.csv
s3://system-quarantine-{env}/{org}/{dataset}/{ingest_id}/file.{csv|xlsx|xml}
```

## Interfaces & Access Patterns

- **Ingestion** – S3 console/CLI, automation via presigned URLs (future phase).
- **Orchestration** – Step Functions executions initiated by S3 events or manual replays via console/API.
- **Analytics** – Athena queries curated datasets; Power BI connects through Athena ODBC using parameterized `.pbit` templates.
- **Operations** – CloudWatch dashboards, SNS/SES notifications, and GitHub workflows provide monitoring and change traceability.

## Assumptions & Dependencies

- Dataset metadata (org, dataset, frequency, ingest ID, contract version) applied via S3 object tags for routing.
- Service quotas for Macie, Step Functions, Lambda, Glue, and SQS sized for 1,000+ concurrent uploads with DLQ replays.
- All buckets encrypted with customer-managed KMS keys; VPC endpoints enforce private data plane access.
- IAM roles (uploader, validator, operations) provisioned via Terraform modules and governed by AWS SSO.

## Open Actions for Data Engineering Squad

- Finalize Glue harmonization logic for dataset-specific transformations and disclosure rules.
- Implement XML/XLSX conversion pathways within Lambda and Glue validators.
- Parameterize bucket prefixes, Step Functions state machine ARNs, and DLQ ARNs across environments in IaC.
- Define automated quality dashboards (pass/fail, latency) and include them in the operational handover pack.
- Align runbooks with retry behaviors and ensure audit logging meets compliance expectations.
