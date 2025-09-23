# Sprint 01 Delivery Plan

## Goal
Deploy MVP ingestion path (upload → Macie → validation → standardisation → download prep) in dev environment with observability and automated tests.

## Stories In Scope
- STORY-001: S3 bucket configuration (dev) – include upload, quarantine, failed, curated, download prefixes.
- STORY-004: Lambda validation function baseline with CSV rule engine and unit test coverage.
- STORY-005 (partial): Glue validation job for >5 GB datasets; schedule runbook dry run.
- STORY-008 (partial): CloudWatch dashboard for ingestion metrics via Terraform module.
- STORY-009 (partial): SNS success/failure notifications with SES templates.

## Task Breakdown
1. **Infra Bootstrap**
   - Package artifacts via `deployment/scripts/deploy.sh` and update `infrastructure/terraform/dev.tfvars`.
   - Apply Terraform (`terraform -chdir infrastructure/terraform apply -var-file=dev.tfvars`).
   - Configure Macie session and Step Functions execution role trust policies.
2. **Validation Lambda Build**
   - Implement schema checks from `docs/data-contracts/weekly_incidence_v1.2.json`.
   - Wire telemetry to CloudWatch (structured logs, metrics).
3. **Step Functions Wiring**
   - Integrate Macie Lambda, validation Lambda, Glue job, distribution Lambda.
   - Wire orchestrator starter Lambda to S3 notification prefix `{org}/{dataset}/` via Terraform module.
   - Validate state transitions using Step Functions local simulator.
4. **Glue Standardisation Job**
   - Package PySpark script `src/glue/standardisation_job.py` and upload artifact.
   - Confirm partition layout and catalog registration.
5. **Notifications**
   - Verify SNS topics and notifications Lambda deployed via Terraform module.
   - Draft SES templates based on `docs/email-templates/pii-remediation.md`.
6. **Testing**
   - Run `pytest` suite, add integration scenario for Macie pass-through.
   - Execute canary ingestion with synthetic dataset.

## Definition of Done
- Step Functions execution completes end-to-end for sample upload without manual intervention.
- PII branch validated by uploading synthetic PII file (Macie triggered).
- CloudWatch dashboard shows invocation, error, DLQ metrics.
- Runbook updated with execution IDs and metrics screenshot.
- All tests passing in CI; deployment script documented usage.
