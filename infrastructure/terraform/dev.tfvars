environment = "dev"
account_id  = "111111111111"
region      = "eu-west-2"

kms_key_arn = "arn:aws:kms:eu-west-2:111111111111:key/system-data-kms-dev"

validation_lambda = {
  s3_bucket       = "ukhsa-artifacts-dev"
  s3_key          = "functions/validation/latest.zip"
  layer_s3_bucket = "ukhsa-artifacts-dev"
  layer_s3_key    = "layers/validation-utils.zip"
  env = {
    LOG_LEVEL        = "DEBUG"
    REFERENCE_BUCKET = "system-data-ingestion-dev-111111111111"
  }
}

pii_detection_lambda = {
  s3_bucket      = "ukhsa-artifacts-dev"
  s3_key         = "functions/pii/latest.zip"
  macie_role_arn = "arn:aws:iam::111111111111:role/system-macie-access-dev"
}

standardisation_job = {
  script_location = "s3://ukhsa-artifacts-dev/glue/standardisation_job.py"
  temp_bucket     = "ukhsa-artifacts-dev"
}

large_file_job = {
  script_location = "s3://ukhsa-artifacts-dev/glue/large_file_validation.py"
  temp_bucket     = "ukhsa-artifacts-dev"
}

step_functions = {
  state_machine_role_arn    = "arn:aws:iam::111111111111:role/system-step-functions-dev"
  starter_package_s3_bucket = "ukhsa-artifacts-dev"
  starter_package_s3_key    = "functions/orchestrator-starter/latest.zip"
}

monitoring = {
  ops_email      = "ops-dev@example.com"
  security_email = "security-dev@example.com"
}

notifications_lambda = {
  s3_bucket     = "ukhsa-artifacts-dev"
  s3_key        = "functions/notifications/latest.zip"
  ses_source    = "no-reply-dev@example.com"
  ses_recipient = "uploader-dev@example.com"
}

distribution = {
  s3_bucket       = "ukhsa-artifacts-dev"
  s3_key          = "functions/distribution/latest.zip"
  curated_bucket  = "system-curated-dev"
  download_bucket = "system-download-dev"
}

dlq_processor_lambda = {
  s3_bucket = "ukhsa-artifacts-dev"
  s3_key    = "functions/dlq-processor/latest.zip"
}

replication_destination_bucket = ""
replication_role_arn           = ""

s3_event_prefix = "{org}/{dataset}/"
