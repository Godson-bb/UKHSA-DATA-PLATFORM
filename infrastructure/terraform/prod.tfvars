environment = "prod"
account_id  = "333333333333"
region      = "eu-west-2"

kms_key_arn = "arn:aws:kms:eu-west-2:333333333333:key/system-data-kms-prod"

validation_lambda = {
  s3_bucket       = "ukhsa-artifacts-prod"
  s3_key          = "functions/validation/latest.zip"
  layer_s3_bucket = "ukhsa-artifacts-prod"
  layer_s3_key    = "layers/validation-utils.zip"
  env = {
    LOG_LEVEL        = "WARN"
    REFERENCE_BUCKET = "system-data-ingestion-prod-333333333333"
  }
}

pii_detection_lambda = {
  s3_bucket      = "ukhsa-artifacts-prod"
  s3_key         = "functions/pii/latest.zip"
  macie_role_arn = "arn:aws:iam::333333333333:role/system-macie-access-prod"
}

standardisation_job = {
  script_location = "s3://ukhsa-artifacts-prod/glue/standardisation_job.py"
  temp_bucket     = "ukhsa-artifacts-prod"
}

large_file_job = {
  script_location = "s3://ukhsa-artifacts-prod/glue/large_file_validation.py"
  temp_bucket     = "ukhsa-artifacts-prod"
}

step_functions = {
  state_machine_role_arn    = "arn:aws:iam::333333333333:role/system-step-functions-prod"
  starter_package_s3_bucket = "ukhsa-artifacts-prod"
  starter_package_s3_key    = "functions/orchestrator-starter/latest.zip"
}

monitoring = {
  ops_email      = "ops-prod@example.com"
  security_email = "security-prod@example.com"
}

notifications_lambda = {
  s3_bucket     = "ukhsa-artifacts-prod"
  s3_key        = "functions/notifications/latest.zip"
  ses_source    = "no-reply-prod@example.com"
  ses_recipient = "uploader-prod@example.com"
}

distribution = {
  s3_bucket       = "ukhsa-artifacts-prod"
  s3_key          = "functions/distribution/latest.zip"
  curated_bucket  = "system-curated-prod"
  download_bucket = "system-download-prod"
}

dlq_processor_lambda = {
  s3_bucket = "ukhsa-artifacts-prod"
  s3_key    = "functions/dlq-processor/latest.zip"
}

replication_destination_bucket = ""
replication_role_arn           = ""

s3_event_prefix = "{org}/{dataset}/"
