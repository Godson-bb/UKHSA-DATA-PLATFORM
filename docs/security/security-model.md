# Security & Compliance Model

This model outlines controls for the UKHSA data-sharing platform, ensuring non-PII aggregate data handling aligns with GDPR, the NHS DSP Toolkit, and AWS best practices. Defense-in-depth includes shift-left checks and audits.

## Identity & Access Management
- AWS SSO with MFA enforced for all human access via SCP; roles mapped per group (UKHSA data engineers: full operations, DA providers: upload-only, read-only analytics for Power BI consumers).
- **Uploader role**: Scoped to `s3:PutObject` on `system-upload-{env}/{org}/` prefixes; denies read/delete/list outside the provider’s organisation.
- **Downloader role**: Scoped to `s3:GetObject` on `system-download-{env}/{org}/` prefixes; denies write access.
- **Operations role**: Full access to Step Functions, CloudWatch, Glue, and Macie; no data-plane writes outside remediation workflows (e.g., quarantine moves).
- **Processing roles**: Least privilege for Lambda (invoke rights, S3 `GetObject`/`PutObject` on specific buckets), Glue (start jobs, write to curated), Athena (query execution only).
- IAM policies enforce session duration ≤1 hour for external DA users; IAM Access Analyzer reviews conducted quarterly.

## Network Security
- VPC endpoints for S3, Glue, Athena, Step Functions, Macie, SNS, and SES restrict traffic to the VPC; no public egress.
- TLS 1.2+ enforced for all endpoints; presigned URLs expire within 15 minutes using Signature Version 4.

## Data Protection
- All buckets (`system-upload-{env}`, `system-curated-{env}`, etc.) encrypted with SSE-KMS using CMKs (`system-data-kms-{env}`); key policies restrict access to platform roles.
- S3 Block Public Access enabled account-wide.
- Glue job temporary storage placed in dedicated encrypted bucket `system-glue-temp-{env}`.
- Retention policies: upload/quarantine buckets retain 30 days (then delete or move to IA); validation logs retained 400 days (transition to Glacier); curated/download retained three years with object lock before IA transition.

## PII Detection & Quarantine
- Macie enabled on the upload bucket with custom identifiers (e.g., NHS number `^\d{3}\s?\d{3}\s?\d{4}$`, NI number `[A-Z]{2}\d{6}[A-Z]`, postcode `^[A-Z]{1,2}\d{1,2}[A-Z]?\s?\d[A-Z]{2}$`).
- Defense-in-depth leverages Macie scans plus Lambda/Glue regex checks for forbidden patterns (emails, phone numbers, etc.).
- Findings trigger SNS notifications to the security topic; Step Functions branches to quarantine (`system-quarantine-{env}/{org}/{dataset}/{ingest_id}/`) and deletes the upload object.
- Quarantine retains artifacts for 30 days with access restricted to security/compliance roles; auto-delete executes if unresolved.

## Governance & Audit
- CloudTrail enabled organisation-wide for all API activity; logs stored in S3 for 400 days and exported daily.
- S3 access logs for all buckets retained 400 days in `system-validation-logs-{env}`.
- Step Functions execution history logged to CloudWatch and exported to S3 for lineage (e.g., upload-to-curated traces).
- Data contracts versioned in GitHub (`docs/contracts/`); changes require pull requests with two reviewers and stakeholder sign-off (e.g., DSA affirmation for non-PII scope).

## Code Security
- GitHub repositories enforce branch protection (two approvals required), Dependabot alerts for vulnerabilities, and GitHub Advanced Security scans.
- CI/CD pipelines (GitHub Actions) include `tfsec` for IaC scanning and `pylint` for Python code quality.

## Monitoring & Incident Response
- CloudWatch alarms for anomalies (e.g., >5 PII hits/day, IAM denials) and AWS Cost Anomaly Detection for Glue/Macie spikes.
- Disclosure control: Athena views suppress small counts (`<5` as `'<5>'`) to mitigate re-identification risk.
- Incident playbooks follow referenced runbooks (e.g., PII incident: notify via SES, quarantine, audit via CloudTrail).

## Compliance Alignment
- Supports GDPR (minimisation via PII scanning/quarantine, purpose limitation to aggregate data only) and NHS DSP Toolkit (MFA, audits, incident response, data sharing via DSA).
- Annual penetration testing scheduled; dependency scanning automated through CI.
- Phase 2 preparation: Direct database integrations will incorporate API Gateway authentication with JWT/MFA.

## Outstanding Actions
- Finalise the Data Protection Impact Assessment (DPIA) referencing Macie metadata retention and regex efficacy.
- Configure automated evidence collection (e.g., CloudTrail exports) for quarterly compliance reporting.
- Integrate IAM Access Analyzer reports into security dashboards.
