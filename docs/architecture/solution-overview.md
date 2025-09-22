# Solution Overview

This document summarises the design that will be handed to the data engineering squad for build-out. It captures the scope, responsibilities, and key decisions that underpin the happy-path ingestion flow.

## Objectives

- Securely ingest aggregate disease datasets from UKHSA and Data Authorities (DAs).
- Enforce data contracts and eliminate uploads that contain PII or schema breaches.
- Standardise validated data to curated, analytics-ready Parquet with governance controls.
- Provide reliable distribution mechanisms for downstream dashboards and partner extractions.
- Deliver operational visibility, traceability, and compliance artefacts for audit.

## Primary Actors

| Actor | Responsibilities |
|-------|------------------|
| Data Providers (UKHSA teams, DAs) | Upload datasets to the S3 ingestion bucket via SSO + MFA. |
| Data Engineers | Maintain validation rules, Glue scripts, and orchestration. |
| Platform Operations | Monitor Step Functions executions, alarms, costs, and DLQs. |
| Compliance & Security | Manage Macie classifiers, IAM, audit evidence. |

## End-to-End Workflow (Happy Path)

1. **Upload** – Authenticated user writes to `s3://ukhsa-data-{env}/upload/{org}/{dataset}/{yyyy}/{mm}/{dd}/file.csv`.
2. **Orchestration start** – S3 event maps to Step Functions execution with correlation IDs.
3. **Macie scan** – Lambda fronting Macie performs PII scan; failures branch to quarantine.
4. **Validation** – Lambda validates contract adherence for standard sized files; >5 GB flows to Glue validation job.
5. **Standardisation ETL** – Glue transforms and stores Parquet, partitioned by ingest date and region, catalogued for Athena.
6. **Distribution prep** – Lambda copies curated outputs to the download bucket for DA extraction.
7. **Notifications** – SNS/SES informs uploaders + ops of success metrics; CloudWatch retains execution artefacts.

## Error Branches

- PII detected → quarantine prefix, delete upload, notify security.
- Validation failed → mark upload `validated=false`, move to `failed/`, send remediation email.
- Glue/ETL failure → DLQ + ops notification, manual replay instructions in runbook.

## Data Storage Layout

```
s3://ukhsa-data-{env}/
  upload/{org}/{dataset}/yyyy/mm/dd/file.csv
  quarantine/{org}/{dataset}/...
  failed/{org}/{dataset}/...
  curated/{dataset}/ingest_date=yyyy-mm-dd/region=REGION/part-*.snappy.parquet
  download/{org}/{dataset}/yyyy/mm/dd/file.csv
```

## Interfaces

- **API**: Step Functions start execution via S3 events or manual replays.
- **Access**: Upload via S3 consoles/CLI, download through presigned URLs or console read-only roles.
- **BI**: Power BI ↔ Athena (ODBC) hitting pre-defined views.

## Assumptions

- Dataset metadata includes `org`, `dataset`, `region`, and data contract version in S3 object tags.
- Macie & Glue service quotas sized for concurrent workloads (limit requests submitted).
- All buckets encrypted with KMS CMKs managed by the platform team.

## Open Items for Data Engineering Squad

- Finalise dataset-specific harmonisation logic inside Glue scripts.
- Configure Macie custom identifiers for dataset-specific sensitive fields.
- Parameterise curated/download bucket naming conventions in IaC values files.
- Extend validation engine to support XML/XLSX conversions (skeleton provided).

See the runbook, security posture, and test strategy documents for operational detail.
