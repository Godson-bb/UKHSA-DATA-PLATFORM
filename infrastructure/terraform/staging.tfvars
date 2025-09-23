environment = "staging"
account_id  = "222222222222"
region      = "eu-west-2"

kms_key_arn = "arn:aws:kms:eu-west-2:222222222222:key/system-data-kms-staging"

validation_lambda = {
  s3_bucket       = "ukhsa-artifacts-staging"
  s3_key          = "functions/validation/latest.zip"
  layer_s3_bucket = "ukhsa-artifacts-staging"
  layer_s3_key    = "layers/validation-utils.zip"
  env = {
    LOG_LEVEL        = "INFO"
    REFERENCE_BUCKET = "system-data-ingestion-staging-222222222222"
  }
}

pii_detection_lambda = {
  s3_bucket      = "ukhsa-artifacts-staging"
  s3_key         = "functions/pii/latest.zip"
  macie_role_arn = "arn:aws:iam::222222222222:role/system-macie-access-staging"
}

standardisation_job = {
  script_location = "s3://ukhsa-artifacts-staging/glue/standardisation_job.py"
  temp_bucket     = "ukhsa-artifacts-staging"
}

large_file_job = {
  script_location = "s3://ukhsa-artifacts-staging/glue/large_file_validation.py"
  temp_bucket     = "ukhsa-artifacts-staging"
}

step_functions = {
  state_machine_role_arn    = "arn:aws:iam::222222222222:role/system-step-functions-staging"
  starter_package_s3_bucket = "ukhsa-artifacts-staging"
  starter_package_s3_key    = "functions/orchestrator-starter/latest.zip"
}

monitoring = {
  ops_email      = "ops-staging@example.com"
  security_email = "security-staging@example.com"
}

notifications_lambda = {
  s3_bucket     = "ukhsa-artifacts-staging"
  s3_key        = "functions/notifications/latest.zip"
  ses_source    = "no-reply-staging@example.com"
  ses_recipient = "uploader-staging@example.com"
}

distribution = {
  s3_bucket       = "ukhsa-artifacts-staging"
  s3_key          = "functions/distribution/latest.zip"
  curated_bucket  = "system-curated-staging"
  download_bucket = "system-download-staging"
}

dlq_processor_lambda = {
  s3_bucket = "ukhsa-artifacts-staging"
  s3_key    = "functions/dlq-processor/latest.zip"
}

replication_destination_bucket = ""
replication_role_arn           = ""

s3_event_prefix = "{org}/{dataset}/"
