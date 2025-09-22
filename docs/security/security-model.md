# Security & Compliance Model

## Identity & Access Management
- **AWS SSO + MFA** required for all human access; roles mapped per organisation (UKHSA core, DA providers, read-only analytics).
- **Upload role**: Scoped `s3:PutObject` to `upload/{org}/` prefix, denies read/delete.
- **Download role**: Scoped `s3:GetObject` to `download/{org}/` prefix, denies write.
- **Operations role**: Full access to Step Functions, CloudWatch, Glue, Macie; no data plane write outside remediation.
- IAM policies enforce session duration ≤ 1 hour for external partners.

## Data Protection
- Buckets encrypted with KMS CMKs (`ukhsa-data-kms-{env}`); policies restrict key usage to platform roles.
- S3 Block Public Access enabled globally.
- TLS enforced for all endpoints; signed URLs use 15-minute expiry.
- Glue job temp storage written to dedicated encrypted bucket.

## PII Detection & Quarantine
- Macie enabled with custom data identifiers (NHS number, NI number, postcode patterns).
- Findings sent to Security SNS topic; Step Functions branches to quarantine on first detection.
- Quarantine bucket retains objects for 30 days with restricted access (security + compliance only).
- Audit log stored in CloudWatch Logs and exported to `validation-logs` bucket daily.

## Governance & Audit
- CloudTrail logging of all API activity across accounts, stored for 7 years.
- S3 access logs for ingestion, curated, and download buckets retained for 400 days.
- Step Functions execution history exported to S3 for lineage tracking.
- Data contracts versioned in Git; changes require change-advisory sign-off.

## Compliance Alignment
- Designed to support GDPR principles (purpose limitation, minimisation) via PII scanning and aggregate data only.
- Supports NHS Data Security and Protection Toolkit controls: MFA, audit, incident response, data sharing agreements.
- Regular penetration testing scheduled annually; dependency scanning via GitHub Advanced Security.

## Outstanding Actions
- Finalise DPIA referencing Macie scanning metadata retention.
- Configure automated evidence collection for quarterly compliance reporting.
- Integrate cost anomaly detection for Macie/Glue spikes.
