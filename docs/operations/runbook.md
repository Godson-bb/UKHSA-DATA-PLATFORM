# Operations Runbook

## Daily Checks
- Review CloudWatch dashboard `ukhsa-validation-{env}` for anomaly in Lambda errors, Step Function failures, DLQ depth.
- Inspect Macie findings dashboard; confirm no unresolved `HIGH` severity alerts.
- Verify previous day's Glue job duration vs baseline (<8 minutes for typical file) via Glue job metrics.

## Incident Response

### PII Detection
1. Alert arrives via SNS/SES subject `UKHSA ingestion quarantined due to PII`.
2. Locate related Step Functions execution ID in CloudWatch Logs.
3. Confirm quarantined object copied to `quarantine/` prefix; ensure upload bucket key removed.
4. Notify data provider with remediation template (stored in `docs/email-templates/pii-remediation.md`).
5. Close Macie finding once remediation confirmed.

### Validation Failure
1. Alert subject `UKHSA ingestion validation failed` includes top-level error codes.
2. Retrieve validation summary from `validation-logs/{execution-id}.json` (export job).
3. If rule misfire suspected, replicate locally using `tests/unit/test_validation.py` harness.
4. Update data contract or rule thresholds if necessary; redeploy via Terraform.

### Glue Job Timeout
1. Step function transitions to `SystemFailure`; view Glue job run logs.
2. Validate dataset size vs thresholds; if >10 GB consider manual sharding.
3. Increase worker type to `G.2X` (temporary override) and rerun.

## Replay Procedure
1. Export DLQ messages using AWS Console -> SQS -> *ukhsa-validation-dlq* -> Export.
2. Inspect payload; ensure `original_event` present.
3. Trigger replay Lambda (dlq_processor) with message to start Step Functions execution.
4. Monitor state machine; on success, close incident ticket.

## Maintenance Tasks
- Rotate KMS CMK aliases every 6 months; update references in environment configs.
- Refresh Macie custom data identifiers quarterly to cover new PII patterns.
- Rebaseline Glue job metrics after significant code changes; update thresholds.
- Validate SES identities and suppression list monthly.

## On-Call Reference
- Escalate to Platform Lead if Step Functions failure rate >5% over 30 minutes.
- Engage Security Ops for PII incidents or Macie `HIGH` findings.
- Engage Data Contract Owner when schema enforcement blocks production datasets.
