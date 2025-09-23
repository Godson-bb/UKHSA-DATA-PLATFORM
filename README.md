# UKHSA Data Sharing Platform

## Project Overview
This platform enables secure, governed sharing of non-PII aggregate communicable disease data between UKHSA teams and Devolved Administrations (DAs). Data is currently extracted from source databases by UKHSA teams and DAs, then manually uploaded (with future Phase-2 development for direct integrations from UKHSA systems). It supports varying upload frequencies (weekly, monthly, quarterly, annual) per dataset requirements. Key features include PII detection with Macie, validation via Lambda (small files) or Glue (large files >5 GB), orchestration with Step Functions, error handling via SQS DLQs, standardization to Parquet, querying via Athena, visualization in Power BI, and notifications for issues. The architecture emphasizes defense-in-depth security, scalability, and cost efficiency through batch processing (event-driven for real-time, cron-scheduled for batches via Glue at 2 AM daily), retries, and lifecycle policies.

The pipeline fully incorporates Step Functions as the central orchestrator, SQS DLQs for error resilience (e.g., timeouts and retries), and hybrid processing (Lambda for small files <5 GB, Glue for large files >5 GB with cron batching). Core flow: Upload → Orchestrate (Step Functions) → Scan → Validate/Load (branch by size) → Consume, with DLQs routing failures to a low-priority Lambda for automated retries. This design handles 1,000+ uploads, delivers cost savings (~$0.50/month avoided processing), and improves reliability by preventing data loss through retries.

## Architecture Components

### Ingestion
- S3 upload bucket (`system-upload-{env}`) stores raw files (CSV, XLSX, XML) and standardizes formats during processing.
- S3 events invoke Step Functions and respect dataset frequency configurations (e.g., prefix-based weekly or monthly folders).

### Security
- AWS Macie for PII scanning with custom UK health identifiers.
- AWS SSO with MFA enforcing role-based IAM (e.g., uploader role limited to PutObject on its own prefix).
- SSE-KMS encryption, VPC endpoints, and CloudTrail auditing.
- Defense-in-depth combining Macie scanning with Lambda/Glue regex checks.

### Orchestration & Processing
- Step Functions orchestrates the workflow: Macie scan → branch on PII (quarantine and notify) → file-size check → Lambda path (small) or Glue path (large) for validation and ETL. Each state includes three retries with exponential backoff, 10-minute timeouts, and failure branches that publish to DLQs.
- Lambda validation for small files (<5 GB) enforces data contracts (schemas, rules, timeliness) and typically completes within five minutes.
- Glue ETL/validation for large files (>5 GB) uses PySpark to validate, standardize, and load data. Jobs run event-driven via Step Functions or via a daily 2 AM cron schedule (`0 2 * * ?`), partition data by ingest date and dataset, and complete within 10 minutes for 5 GB files.
- Error handling routes systemic issues (timeouts, throttling) to SQS DLQs; a low-priority Lambda retries up to three times (~$0.02 per retry) before sending final notifications and optionally deleting failed items.

### Storage
- Upload bucket: `system-upload-{env}` storing raw uploads at `{org}/{dataset}/{frequency}/{yyyy}/{mm}/{dd}/file.{csv|xlsx|xml}`.
- Validation-logs bucket: `system-validation-logs-{env}` storing JSON logs at `{org}/{dataset}/{ingest_id}/error.json`, including standardizations, substitutions, and dropped records.
- Curated bucket: `system-curated-{env}` storing partitioned Parquet outputs at `{dataset}/ingest_date=YYYY-MM-DD/region={value}/part-*.snappy.parquet`.
- Download bucket: `system-download-{env}` exposing validated files for DA extraction at `{org}/{dataset}/{yyyy}/{mm}/{dd}/validated_file.csv`.
- Quarantine bucket: `system-quarantine-{env}` isolating PII or validation failures with automated deletion after seven days.

### Analytics
- Athena queries curated data via the Glue catalog, with views applying disclosure controls (counts <5 represented as `<5>`) and enriched metadata.
- Power BI dashboards connect through Athena ODBC using parameterized `.pbit` templates and dataset-level row-level security.

### Monitoring & Notifications
- CloudWatch captures logs and metrics (pass rates, latency), drives alarms on high failure rates, and provides dashboards for platform and dataset views.
- SNS and SES deliver fan-out notifications (e.g., PII alerts, validation failures) with sample failing rows and remediation guidance.
- GitHub stores the validation logic and Glue scripts maintained by UKHSA data engineers.

### Governance & Compliance
- Data contracts (versioned JSON per dataset) define schemas, quality rules, and SLAs.
- Retention policies: upload bucket (30 days), validation logs (400 days), curated data (3 years).
- FinOps controls: S3 lifecycle transitions (IA/Glacier), Athena query budgets, Glue DPU caps.
- Operational playbooks guide failure handling (e.g., PII detection → quarantine, notify stakeholders, initiate audit).

## Development Timeline
- **Sprint 0 (Week 0.5)**: Assumptions/NFRs, DSA, Terraform initialization (buckets such as `system-upload-dev`, DLQs, Step Functions stub), data contracts.
- **Sprint 1 (Weeks 1–2)**: S3 setup (`system-upload-dev`, etc.), security (Macie, SSO/MFA), SNS/SES, Step Functions base, GitHub CI.
- **Sprint 2 (Weeks 3–4)**: Lambda validation for small files, Glue pipeline for large files/cron scheduling, Macie integration, DLQ setup with retry Lambda.
- **Sprint 3 (Weeks 5–6)**: Athena/Power BI enablement, operational playbooks, FinOps lifecycle policies, dashboards/alarms.
- **Sprint 4 (Weeks 7–8)**: Disaster recovery (CRR), tuning (concurrency/DLQs), handover artifacts (runbooks/ADRs).
- **Post-handover**: Data engineers own the code; Phase 2 introduces direct database pushes to Step Functions. Incidents are handled through runbooks or ticketing.

## Repository Structure
```
├── docs/                # Architecture diagrams, ADRs, runbooks, onboarding guides
│   ├── architecture/    # Flows, scenarios (including DLQ branches), handover
│   └── contracts/       # JSON templates per dataset
├── infrastructure/      # Terraform IaC (S3, Step Functions, SQS DLQs, IAM)
│   ├── modules/         # e.g., s3_bucket (system-upload-{env}), dlq_setup
│   └── environments/    # dev/test/prod (e.g., system-upload-dev)
├── src/                 # Source code
│   ├── lambda/          # Validation (validate_small.py), retry_dlq.py
│   └── glue/            # ETL/validation (standardize_large.py)
├── tests/               # Pytest for Lambda/Glue, fixtures
├── deployment/          # GitHub Actions CI/CD (lint, deploy)
└── tickets/             # Stories/epics with AC/DoD
```
