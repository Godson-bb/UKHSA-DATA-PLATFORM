# Troubleshooting Guide

This guide covers common issues in the UKHSA data-sharing platform. Use CloudWatch for initial triage; reference runbooks for escalations (e.g., >5% failure rate).

## Validation Lambda Failures
- Check CloudWatch Logs for the function `system-validation-{env}`; filter by affected `object_uri` or execution ID.
- If schema-related, compare file headers/values against the JSON contract in `docs/contracts/{dataset}_v1.2.json` (enforced via `pandera` in Python).
- For access errors (e.g., `S3ReadFailure`), verify upload completion, confirm the KMS key policy permits Lambda access (SSE-KMS), and ensure IAM role attachments are intact.

> Tip: Replicate locally with `tests/unit/test_validation.py` using sample fixtures; review regex checks for forbidden patterns.

## DLQ Growth
- Open the `system-validation-dlq-{env}` depth alarm in CloudWatch to confirm the spike (>10 messages).
- Review DLQ processor Lambda logs; confirm automatic retries (up to three). Messages with `retried=true` indicate reprocessing attempts.
- If replays fail, export messages via the SQS console to an analysis bucket; examine root causes (e.g., persistent timeouts) and attempt manual replay via Step Functions.

> Tip: Purge the DLQ after resolution and watch for patterns (e.g., repeated PII hits driving quarantines).

## Glue Job Timeouts
- Inspect run history for the `system-large-file-validation-{env}` job in the Glue console.
- Review Spark driver/executor logs in CloudWatch; timeouts often stem from memory exhaustion—check dataset size (>5 GB routes here).
- Temporarily increase worker type to `G.2X` or DPUs to 10 (update in Terraform); rerun the job via Step Functions replay.

> Tip: For cron-related timeouts (daily 2 AM batch `0 2 * * ?`), verify EventBridge schedules; if malformed rows stall schema inference, pre-filter in the validation Lambda.

## Notification Delivery Issues
- SNS publishes but no emails: confirm email subscriptions in the SNS console and verify SES identities/domains for `ukhsa.gov.uk`.
- SES throttling: request production limit increases via AWS Support; batch notifications by severity or route critical alerts to Slack/Teams only.
- Missing details: check SES templates in `docs/email-templates/` for placeholders (e.g., top 10 errors); run end-to-end tests with sample failures.

## Step Functions Execution Failures
- Use the Step Functions console to inspect execution graphs; Lambda/Glue errors include JSON in the `Cause` field (e.g., validation summary with row errors).
- For systemic issues, deploy the latest Lambda layers (`src/lambda/`) via CI/CD; ensure rule logic is consistent across environments.

> Tip: Filter CloudWatch logs by execution ID and cross-check with the validation-logs bucket (`system-validation-logs-{env}/{ingest_id}/error.json`).

## Macie Scan Issues
- Review the Macie findings dashboard; if false positives exceed 5%, tune custom identifiers (e.g., regex for NHS numbers) quarterly.
- If scans fail (e.g., job limits), inspect the `MacieScan` state in Step Functions and trigger a replay.
- For integration errors, verify VPC endpoints and IAM permissions for Macie in Terraform configurations.

## S3-Related Errors
- For upload failures, inspect CloudTrail for access denied events (e.g., incorrect prefix `{org}/{dataset}/{yyyy}/{mm}/{dd}/`, missing MFA).
- Encryption issues: confirm SSE-KMS key rotation; test with `aws s3 cp --sse aws:kms`.
- If quarantine/download objects are inaccessible, review bucket policies on `system-quarantine-{env}` or `system-download-{env}`.

## Athena/Power BI Problems
- For query timeouts, review Athena workgroup metrics (>5 minute alarms); enforce partition usage (`ingest_date`, `region`) and avoid `SELECT *`.
- Budget overruns: monitor spend (>$5/day); optimize views with suppression logic and targeted column selection.
- Power BI refresh failures: validate ODBC connections to Athena; align `.pbit` templates with curated schemas; test row-level security.

## FinOps Cost Spikes
- Use AWS Cost Anomaly Detection alerts; drill into tags (dataset/env) to identify culprits (e.g., increased Macie scans).
- Review S3 lifecycles and Intelligent-Tiering settings; prune aged logs in `system-validation-logs-{env}`.
- For compute spikes, scale down temporary DPU/concurrency increases; monitor post-deployment impacts via GitHub workflows.

For code or rule updates, data engineers manage changes via GitHub pull requests with pytest validation; escalate persistent issues to Jira.
