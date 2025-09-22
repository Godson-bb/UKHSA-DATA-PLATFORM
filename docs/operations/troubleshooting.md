# Troubleshooting Guide

## Validation Lambda failures

1. Check CloudWatch Logs for the function `ukhsa-validation-<env>` and locate entries containing the affected `object.uri`.
2. If the failure is schema related, compare the incoming file headers against the reference schema stored in the `reference/` prefix.
3. For access errors (`S3ReadFailure`), verify that the uploader has completed the transfer and that the KMS key policy allows Lambda access.

## DLQ growth

1. Open the **Validation DLQ Depth** alarm in CloudWatch to confirm the spike.
2. Use the DLQ processor Lambda logs to identify whether messages were replayed automatically. Messages with the attribute `replayed=true` are reprocessed.
3. If replay fails, export the DLQ messages to an analysis bucket via the SQS export feature and examine root causes manually.

## Glue job timeouts

1. Inspect the Glue job run history for the `ukhsa-large-file-validation-<env>` job.
2. Review the Spark driver logs; timeouts often indicate insufficient worker memory. Increase the worker type or number of workers.
3. Confirm the input file does not contain malformed rows causing Spark to stall during schema inference.

## Notification delivery issues

- SNS publishes but no emails arrive: ensure the email subscription has been confirmed and that the SES identity is verified.
- SES throttling errors: request a production SES account limit increase or batch notifications by severity.

## Step Functions execution failures

- Use the Step Functions console to inspect the execution graph. Errors surfaced from Lambda include structured JSON with the validation summary in `Cause`.
- For systemic errors, deploy the latest Lambda layer utilities to ensure all runtimes use consistent rule logic.
