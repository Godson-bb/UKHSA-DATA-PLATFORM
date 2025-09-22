# Test Strategy

## Scope
The strategy covers validation logic, orchestration, Glue processing, security controls, and distribution pathways for the UKHSA data-sharing platform.

## Testing Levels

1. **Unit Tests**
   - Lambda validation rules (`tests/unit/test_validation.py`) using synthetic payloads covering required columns, datatype errors, null thresholds.
   - PII detection heuristics with example NHS numbers and email formats.
   - DLQ processor behaviour for replay vs alert flows.
   - Distribution lambda prefix rewrites and failure handling.

2. **Integration Tests**
   - End-to-end Lambda sequence using patched S3 readers to mimic Step Functions payload.
   - Glue validation logic via Spark DataFrame stubs (executed locally where possible).
   - Concurrency tests to confirm Lambda scales under parallel uploads.

3. **System Tests**
   - Deploy to sandbox; trigger actual Step Functions execution with sample files (CSV, XLSX, XML).
   - Verify Macie integration by uploading synthetic PII-laden file; expect quarantine path.
   - Validate Glue standardisation output structure and Athena table registration.

4. **Performance & Load**
   - Benchmark Lambda execution time for 1MB, 50MB, 200MB files using Step Functions test harness.
   - Stress-test Glue with 5GB file to ensure branch to large-file validation job.
   - Observe Power BI refresh time hitting Athena views after ingestion.

5. **Security Testing**
   - IAM policy linting via `iam-live` and `cfn-nag`.
   - Macie findings red-team drills with curated test data.
   - Validate bucket policies against public access using `aws s3api get-bucket-policy-status`.

## Tooling
- CI pipeline runs unit + integration tests on PR.
- Local development uses `.env.sample` for environment variables and `moto` for AWS mocking (to be added by the DE team).
- Glue/system tests executed via feature branch pipeline using AWS Step Functions local or real environment.

## Test Data Management
- Synthetic datasets stored under `tests/data/` (to be populated) with fixtures for each DA dataset.
- Sensitive real-world data prohibited in lower environments.

## Exit Criteria
- 95% unit test coverage across validation rules.
- All critical integration tests passing in CI.
- Successful dry-run ingestion for each dataset contract in staging.
- No outstanding `HIGH` severity findings from security scans.
