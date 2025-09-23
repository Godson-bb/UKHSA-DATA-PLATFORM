# 10-Minute Presentation Summary

## Slide 1: Problem Understanding (1 min)
- **Challenge**: Secure sharing of non-PII aggregate communicable disease data between UKHSA teams and Devolved Administrations (DAs), with manual uploads from source databases (Phase 2 enables direct integrations) and varying frequencies (weekly, monthly, quarterly, annual).
- **Key Requirements**: Automated PII detection (Macie + regex), strict validation (data contracts with schemas/enums/timeliness), role-based access (SSO/MFA, least-privilege IAM), full audit trails (CloudTrail, validation-logs bucket).
- **Success Criteria**: Scalable platform with >95% validation pass rate, <15-minute end-to-end latency, 99.9% availability; ready for DE handover with no rework.

## Slide 2: Technical Approach (2 mins)
- **Event-Driven Architecture**: S3 uploads to `system-upload-{env}` trigger Step Functions for orchestration (Macie scan → size-based branch: Lambda for <5 GB validation, Glue for >5 GB); errors flow to SQS DLQ with retries.
- **Security-First Design**: Macie with custom UK identifiers (NHS numbers, postcodes); SSO/MFA enforced; role-based IAM (uploader: PutObject only on own prefix); quarantine to `system-quarantine-{env}` on failures.
- **Serverless Strategy**: Lambda/Glue auto-scale (Lambda 100 concurrent, Glue 10 DPUs max); hybrid scheduling (event-driven + cron `0 2 * * ?` for off-peak batches); minimal operations via CloudWatch dashboards/alarms.
- **Infrastructure as Code**: Terraform modules in `infrastructure/` for reproducible environments (dev/test/prod); CI/CD via GitHub Actions with `tfsec` scans.

## Slide 3: Technology Rationale (2 mins)
- **AWS Step Functions**: Central orchestration with branching (PII quarantine, size routing), retries (three per step), and visibility; supports 1,000+ concurrent executions for spikes.
- **Lambda**: Cost-effective small-file validation (~$0.0000002 per ms); fast regex/schema checks with `pandera`; integrates DLQ for resilience.
- **Glue**: Serverless ETL for large files (>5 GB in <10 minutes); PySpark standardization to Parquet (Snappy, 128–512 MB partitions by `ingest_date`/`region`); auto-cataloged for Athena.
- **S3**: Durable multi-bucket storage (`system-upload-{env}`, `system-curated-{env}`, `system-download-{env}`) with Intelligent-Tiering/lifecycles (30 days IA for upload, 400 days Glacier for logs); cross-region replication for DR.
- **Athena/Power BI**: Serverless querying with views (harmonized enums, suppress `<5` as `'<5>'` for disclosure); ODBC to `.pbit` templates; workgroup budgets ($5/day).
- **Macie**: ML-powered PII detection scoped to upload prefixes; layered with Lambda regex for defense-in-depth.

## Slide 4: Engineering Handover Strategy (2 mins)
- **Structured Tickets**: 15+ stories across six epics (e.g., Foundation: IaC/S3, Validation: Lambda/Macie); templates capture context, contract (JSON schema), paths (bucket prefixes), tests (`pytest`), observability (metrics/alarms); acceptance criteria in Gherkin, definition of done with ≥95% coverage.
- **Documentation Package**: Specs/epics in `tickets/`, contracts in `docs/contracts/`, IaC in `infrastructure/`, runbooks in `docs/operations/` (PII response, DLQ replay); handover artifacts (Jira bundle, SES templates, READMEs).
- **Knowledge Transfer**: Sessions on architecture (flows/diagrams), security (IAM/Macie), data (contracts/validation), operations/FinOps (dashboards/lifecycles); one-month shadow support.
- **Quality Gates**: Pull-request reviews (two approvers), CI tests (unit/integration/system/performance/security via `pytest`/`tfsec`), scans (Dependabot, GitHub Advanced Security); dry runs in staging.

## Slide 5: Risk Mitigation & Success Metrics (2 mins)
- **Data Protection**: Multi-bucket isolation (`system-validation-logs-{env}` for audits), versioning/cross-region replication for DR, SSE-KMS encryption; quarantine/delete on PII with 30-day retention.
- **Performance**: Auto-scaling (Lambda reserved 100, Glue DPU caps); partition optimization (`ingest_date`/`region`) for 50% faster Athena scans; benchmarks (<10 minutes for 5 GB files).
- **Cost Control**: S3 lifecycles/Intelligent-Tiering ($10–50/year savings), Glue off-peak cron (~$0.44/hour saved), Athena budgets; Cost Anomaly Detection for alerts.
- **Compliance**: Full audits (CloudTrail 400 days, access logs); GDPR minimization (PII scans), NHS DSP (MFA, incident response); quarterly IAM reviews, annual penetration tests.
- **Success Metrics**: >95% pass rate, <5% PII false positives, 99.9% uptime; post-go-live monitoring of failure rates and costs via CloudWatch.

## Slide 6: Next Steps & Timeline (1 min)
- **Phase 1 (Weeks 1–2)**: Infrastructure setup (Terraform for buckets/IAM/Step Functions/Macie/SNS/SES).
- **Phase 2 (Weeks 3–5)**: Data processing pipeline (Lambda validation, Glue ETL/cron, DLQ integration, Athena views).
- **Phase 3 (Weeks 6–7)**: Monitoring/optimization (dashboards/alarms, FinOps lifecycles, Power BI templates); hardening (DR, performance tuning).
- **Phase 4 (Week 8)**: Handover/knowledge transfer; go-live Q4 2025 with phased DA rollout (start with pilot dataset like `weekly_incidence`).

## Key Talking Points
- **Problem-Solving**: Automated Macie + regex for PII, data contracts for quality (enums/timeliness), quarantine/notify for compliance.
- **Scalability**: Handles spikes (1,000+ executions), large files (>5 GB to Glue), varying frequencies via prefixes/cron.
- **Developer Experience**: Ready tickets with acceptance criteria/definition of done, IaC for environment parity, tests for confidence (≥95% coverage).
- **Operational Excellence**: Dashboards for pass rates/latency, runbooks for incidents, FinOps guardrails for sustainability.
