terraform {
  required_version = ">= 1.4.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

locals {
  base_tags = {
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }

  dlq_lambda_config = coalesce(var.dlq_processor_lambda, {
    s3_bucket = "ukhsa-artifacts-${var.environment}"
    s3_key    = "functions/dlq-processor/latest.zip"
  })
}

module "s3_buckets" {
  source = "./modules/s3/buckets"

  environment                    = var.environment
  kms_key_arn                    = var.kms_key_arn
  replication_destination_bucket = var.replication_destination_bucket
  replication_role_arn           = var.replication_role_arn
  tags                           = local.base_tags
}

module "sns_notifications" {
  source = "./modules/sns/notifications"

  environment    = var.environment
  ops_email      = var.monitoring.ops_email
  security_email = var.monitoring.security_email
  tags           = local.base_tags
}

module "lambda_validation_utils_layer" {
  source = "./modules/lambda/validation-utilities-layer"

  environment         = var.environment
  layer_s3_bucket     = var.validation_lambda.layer_s3_bucket
  layer_s3_key        = var.validation_lambda.layer_s3_key
  compatible_runtimes = ["python3.11"]
}

module "sqs_error_handling" {
  source = "./modules/sqs/error-handling"

  environment     = var.environment
  alarm_topic_arn = module.sns_notifications.validation_notifications_topic_arn
  tags            = local.base_tags
}

module "lambda_dlq_processor" {
  source = "./modules/lambda/dlq-processor"

  environment       = var.environment
  package_s3_bucket = local.dlq_lambda_config.s3_bucket
  package_s3_key    = local.dlq_lambda_config.s3_key
  alarm_topic_arn   = module.sns_notifications.validation_notifications_topic_arn
  dlq_queue_arn     = module.sqs_error_handling.validation_dlq_arn
  tags              = local.base_tags
}

module "lambda_validation" {
  source = "./modules/lambda/validation-function"

  environment                  = var.environment
  validation_package_s3_bucket = var.validation_lambda.s3_bucket
  validation_package_s3_key    = var.validation_lambda.s3_key
  validation_layer_arn         = module.lambda_validation_utils_layer.validation_utilities_layer_arn
  dlq_arn                      = module.sqs_error_handling.validation_dlq_arn
  environment_variables        = var.validation_lambda.env
  kms_key_arn                  = ""
  uploads_bucket_name          = module.s3_buckets.upload_bucket_name
  reference_bucket_name        = var.validation_lambda.env["REFERENCE_BUCKET"]
  tags                         = local.base_tags
}

module "lambda_pii_detection" {
  source = "./modules/lambda/pii-detection-function"

  environment       = var.environment
  package_s3_bucket = var.pii_detection_lambda.s3_bucket
  package_s3_key    = var.pii_detection_lambda.s3_key
  macie_role_arn    = var.pii_detection_lambda.macie_role_arn
  tags              = local.base_tags
}

module "glue_large_file_validation" {
  source = "./modules/glue/large-file-validation"

  environment      = var.environment
  script_location  = var.large_file_job.script_location
  job_role_arn     = "arn:aws:iam::${var.account_id}:role/system-glue-job-${var.environment}"
  temp_bucket_name = var.large_file_job.temp_bucket
  tags             = local.base_tags
}

module "glue_standardisation" {
  source = "./modules/glue/standardisation-job"

  environment      = var.environment
  script_location  = var.standardisation_job.script_location
  job_role_arn     = "arn:aws:iam::${var.account_id}:role/system-glue-job-${var.environment}"
  temp_bucket_name = var.standardisation_job.temp_bucket
  tags             = local.base_tags
}

module "lambda_notifications" {
  source = "./modules/lambda/notifications-function"

  environment         = var.environment
  package_s3_bucket   = var.notifications_lambda.s3_bucket
  package_s3_key      = var.notifications_lambda.s3_key
  sns_topic_arn       = module.sns_notifications.validation_notifications_topic_arn
  ses_source_email    = var.notifications_lambda.ses_source
  ses_recipient_email = var.notifications_lambda.ses_recipient
  tags                = local.base_tags
}

module "lambda_distribution" {
  source = "./modules/lambda/distribution-function"

  environment          = var.environment
  package_s3_bucket    = var.distribution.s3_bucket
  package_s3_key       = var.distribution.s3_key
  curated_bucket_name  = var.distribution.curated_bucket
  download_bucket_name = var.distribution.download_bucket
  tags                 = local.base_tags
}

module "step_functions_state_machine" {
  source = "./modules/step-functions/state-machine"

  environment                    = var.environment
  state_machine_role_arn         = var.step_functions.state_machine_role_arn
  macie_scan_function_arn        = module.lambda_pii_detection.pii_detection_function_arn
  validation_function_arn        = module.lambda_validation.validation_function_arn
  large_file_validation_job_name = module.glue_large_file_validation.large_file_validation_job_name
  standardisation_job_name       = module.glue_standardisation.standardisation_job_name
  distribution_function_arn      = module.lambda_distribution.distribution_function_arn
  notification_topic_arn         = module.sns_notifications.validation_notifications_topic_arn
}

module "lambda_orchestrator_starter" {
  source = "./modules/lambda/orchestrator-starter"

  environment       = var.environment
  state_machine_arn = module.step_functions_state_machine.state_machine_arn
  package_s3_bucket = var.step_functions.starter_package_s3_bucket
  package_s3_key    = var.step_functions.starter_package_s3_key
  tags              = local.base_tags
}

module "s3_event_notifications" {
  source = "./modules/s3/event-notifications"

  environment          = var.environment
  upload_bucket_name   = module.s3_buckets.upload_bucket_name
  upload_bucket_arn    = module.s3_buckets.upload_bucket_arn
  lambda_function_arn  = module.lambda_orchestrator_starter.orchestrator_starter_function_arn
  lambda_function_name = module.lambda_orchestrator_starter.orchestrator_starter_function_name
  filter_prefix        = var.s3_event_prefix
}

module "cloudwatch_monitoring" {
  source = "./modules/cloudwatch"

  environment          = var.environment
  lambda_function_name = module.lambda_validation.validation_function_name
  glue_job_name        = module.glue_large_file_validation.large_file_validation_job_name
  dlq_name             = module.sqs_error_handling.validation_dlq_name
  sns_topic_arn        = module.sns_notifications.validation_notifications_topic_arn
}

resource "aws_lambda_event_source_mapping" "dlq_processor" {
  event_source_arn = module.sqs_error_handling.validation_dlq_arn
  function_name    = module.lambda_dlq_processor.dlq_processor_function_name
  batch_size       = 5
  enabled          = true
}
