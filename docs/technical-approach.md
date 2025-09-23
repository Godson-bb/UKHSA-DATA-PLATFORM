# UKHSA Data Sharing Platform

## Design Preparation Steps

### 1. Architecture Refinement
- **Data Flow Mapping**: Document the end-to-end journey from manual uploads (extracted from source databases by UKHSA and DAs) to consumption, including Step Functions orchestration, PII scan, validation, ETL, and distribution.
- **Security Model**: Define IAM roles (e.g., uploader: `PutObject` on own prefix), bucket policies enforcing least privilege and Block Public Access, and access patterns with SSO/MFA enforced.
- **Error Handling**: Standardize validation rules (JSON contracts with schemas, enums, timeliness, deduplication, regex forbidden patterns) and failure scenarios (quarantine/delete, DLQ retries, SNS/SES notifications with top 10 errors).
- **Scalability Planning**: Design for varying volumes/frequencies (weekly/monthly/quarterly/annual via prefixes and cron batching), spikes (e.g., 1,000+ Step Functions executions), and large files (>5 GB routed to Glue).

### 2. Technical Specifications
- **File Format Standards**: Accept CSV/XML/XLSX inputs but enforce standardization to CSV during validation (reject others); output Parquet in the curated zone.
- **Validation Rules**: Implement comprehensive checks in Lambda/Glue (datatypes, nulls, enums, timeliness SLAs, forbidden PII patterns); manage data contracts as versioned JSON schemas.
- **Monitoring Metrics**: Establish KPIs (e.g., >95% pass rate, <15-minute end-to-end latency, fail rate >5% alarm) and thresholds for CloudWatch dashboards/alarms.

### 3. Infrastructure as Code
- **Terraform**: Define all AWS resources as code in modules (`infrastructure/modules/` for S3, IAM, Step Functions, etc.).
- **Environment Strategy**: Maintain dev/test/prod parity with separate OUs/regions (eu-west-2 primary, eu-west-1 DR).
- **Deployment Pipeline**: Automate with GitHub Actions CI/CD (lint with `tfsec`/`pylint`, test with `pytest`, plan/apply) and enable rollback via versioning.

## Technology Choices & Rationale

### Core AWS Services
- **S3**: Cost-effective multi-bucket storage (`system-upload-{env}` for raw, `system-curated-{env}` for Parquet, `system-download-{env}` for extraction, `system-validation-logs-{env}` for JSON audits) with Intelligent-Tiering and lifecycle policies.
- **AWS Glue**: Serverless ETL for large files (>5 GB) with PySpark standardization (to Parquet, partitions by `ingest_date`/`region`); hybrid event-driven/cron scheduling (`0 2 * * ?`) for efficiency.
- **Lambda**: Event-driven validation for small files (<5 GB) in Python (`pandera` for schemas, regex for PII); fast and cost-effective (<$0.0000002/ms).
- **Athena**: Serverless querying of curated data; views provide harmonization and disclosure control (suppress counts <5 as `'<5>'`).
- **Macie**: Automated PII detection scoped to upload prefixes with custom UK health patterns (NHS numbers, postcodes); layered with Lambda/Glue regex checks.
- **Step Functions**: Central orchestration for sequential flows (scan → validate → ETL), branching (PII quarantine), retries, and traceability.

### Security & Compliance
- **SSO Integration**: Centralized via AWS Identity Center for UKHSA/DA access.
- **MFA Enforcement**: Required for all sessions; short durations (≤1 hour for DAs).
- **Role-Based Access**: Least-privilege IAM (e.g., deny cross-org reads); quarterly reviews using Access Analyzer.
- **Audit Logging**: CloudTrail for APIs (400 days), S3 access logs, Step Functions history; all exported to the validation-logs bucket.

### Monitoring & Alerting
- **CloudWatch**: Centralized metrics (pass/fail rates, latency, PII hits), logs, dashboards (per dataset + overview), alarms (e.g., `no_data_received` >48 hours).
- **SES**: Email notifications with remediation links and top errors.
- **SNS**: Fan-out alerting to SES/Slack/Teams for critical events (PII detected, validation failed).

### Risk Mitigation
- **Data Loss Prevention**: Multi-bucket isolation with versioning/CRR for DR; quarantine on failures; DLQ for system errors with three retries.
- **Performance**: Auto-scaling (Lambda reserved concurrency 100, Glue DPU caps 10); partition optimization (`ingest_date`/`region`) for faster queries; fault-injection tests.
- **Cost Control**: S3 lifecycles/Intelligent-Tiering ($10–50/year savings), Glue off-peak cron (~$0.44/hour saved), Athena budgets ($5/day); Cost Anomaly Detection for spikes.
