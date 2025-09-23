# Operations Runbook

This runbook provides guidance for maintaining the UKHSA data-sharing platform. It covers monitoring, incident response, replays, and maintenance. All references assume `{env}` as dev/test/prod.

## Daily Checks
- Review CloudWatch dashboard `system-validation-{env}` for anomalies: Lambda errors (>1/hour), Step Functions failures (>5% rate), SQS DLQ depth (>0).
- Inspect Macie findings dashboard; resolve any unresolved HIGH-severity alerts within four hours.
- Verify previous day's Glue job metrics: duration vs. baseline (<10 minutes for 5 GB files), success rate (>95%).
- Check validation pass rates (>95%) and latency (<15 minutes end-to-end) across datasets.

## Batch Processing Checks
- Confirm daily Glue cron runs (EventBridge schedule `0 2 * * ?`): review logs for large-file batches; alert if no runs or >20% failures.
- Monitor for month-end spikes: ensure concurrency limits (Lambda: 100 reserved, Glue: 10 DPUs max) remain within guardrails.

## Incident Response

### PII Detection
- Alert arrives via SNS/SES with subject `UKHSA ingestion quarantined due to PII`; includes execution ID and findings.
- Locate Step Functions execution in CloudWatch Logs; filter by execution ID.
- Confirm object moved to `system-quarantine-{env}/{org}/{dataset}/{ingest_id}/`; verify deletion from `system-upload-{env}`.
- Notify data provider using remediation template (`docs/email-templates/pii-remediation.md`); include top findings (e.g., "Email detected in notes").
- Close Macie finding after confirmation; log resolution in the validation-logs bucket.

### Validation Failure
- Alert subject `UKHSA ingestion validation failed`; includes error codes and top 10 row issues.
- Retrieve summary from `system-validation-logs-{env}/{org}/{dataset}/{ingest_id}/error.json` (export if needed).
- If rule issue suspected, replicate locally with `tests/unit/test_validation.py` or the integration harness.
- Update data contracts (`docs/contracts/`) or thresholds in GitHub; redeploy Lambda/Glue via CI/CD.
- Notify uploader with failure template (`docs/email-templates/validation-failure.md`); provide resubmission guidance.

### Glue Job Timeout
- Step Functions transitions to `SystemFailure`; view Glue job run logs in CloudWatch.
- Check dataset size versus thresholds (>5 GB routes to Glue); if >10 GB, recommend manual sharding.
- Temporarily increase worker type to `G.2X` (override in console); rerun job via Step Functions replay.
- If cron-related (e.g., batch overload), adjust EventBridge schedule or DPU caps.

### Analytics Issues (Athena/Power BI)
- Alert on Athena query timeouts (>5 minutes) or spend >$5/day (workgroup budgets).
- Check views for disclosure control failures (e.g., unsuppressed `<5` counts); review query history.
- Refresh Power BI connections; if dataset mismatch occurs, align with curated Parquet partitions.
- Escalate to data engineers for view updates in `src/glue/`; test changes in dev.

## Replay Procedure
- Export messages from SQS `system-validation-dlq-{env}` via AWS Console → SQS → Export.
- Inspect payload; confirm `original_event` (e.g., S3 upload details) is intact.
- Invoke the DLQ processor Lambda with the message to retry (up to three automatic attempts); triggers Step Functions replay.
- Monitor execution in CloudWatch; on success, purge DLQ message and close the ticket.

## Maintenance Tasks
- **Security**: Rotate KMS CMKs every six months; update IaC references in `infrastructure/`. Refresh Macie custom identifiers quarterly (e.g., new PII regex for NHS numbers/postcodes).
- **Code/Governance**: Review data contract thresholds monthly; data engineers update Python rules in GitHub (`src/lambda/`, `src/glue/`); run pytest suites before deployment.
- **FinOps**: Verify S3 lifecycles monthly (upload bucket: 30 days to IA/delete); check AWS Cost Anomaly Detection for spikes in Glue/Macie/Athena spend.
- **Notifications**: Validate SES identities and suppression lists monthly; test fan-out to Slack/Teams.
- **Phase 2 Prep**: Monitor requirements for direct DB integrations; add test triggers in dev.

## On-Call Reference
- Escalate to Platform Lead if Step Functions failure rate exceeds 5% over 30 minutes or DLQ depth >10 messages.
- Engage Security Operations for PII incidents or Macie HIGH findings (resolve within four hours).
- Contact Data Contract Owner (UKHSA data engineers) for schema blocks on production datasets; raise Jira tickets for changes.
