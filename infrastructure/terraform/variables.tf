variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "account_id" {
  description = "AWS account ID"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "validation_lambda" {
  description = "Configuration for the validation Lambda"
  type = object({
    s3_bucket       = string
    s3_key          = string
    layer_s3_bucket = string
    layer_s3_key    = string
    env             = map(string)
  })
}

variable "pii_detection_lambda" {
  description = "Configuration for the PII detection Lambda"
  type = object({
    s3_bucket      = string
    s3_key         = string
    macie_role_arn = string
  })
}

variable "standardisation_job" {
  description = "Configuration for the Glue standardisation job"
  type = object({
    script_location = string
    temp_bucket     = string
  })
}

variable "large_file_job" {
  description = "Configuration for the large-file validation Glue job"
  type = object({
    script_location = string
    temp_bucket     = string
  })
}

variable "step_functions" {
  description = "Configuration for Step Functions orchestration"
  type = object({
    state_machine_role_arn    = string
    starter_package_s3_bucket = string
    starter_package_s3_key    = string
  })
}

variable "monitoring" {
  description = "Monitoring contact information"
  type = object({
    ops_email      = string
    security_email = string
  })
}

variable "notifications_lambda" {
  description = "Notifications Lambda configuration"
  type = object({
    s3_bucket     = string
    s3_key        = string
    ses_source    = string
    ses_recipient = string
  })
}

variable "distribution" {
  description = "Distribution Lambda configuration"
  type = object({
    s3_bucket       = string
    s3_key          = string
    curated_bucket  = string
    download_bucket = string
  })
}

variable "dlq_processor_lambda" {
  description = "DLQ processor Lambda configuration"
  type = object({
    s3_bucket = string
    s3_key    = string
  })
  default = null
}

variable "kms_key_arn" {
  description = "KMS key ARN for S3 encryption"
  type        = string
  default     = ""
}

variable "replication_destination_bucket" {
  description = "Optional destination bucket ARN for cross-region replication"
  type        = string
  default     = ""
}

variable "replication_role_arn" {
  description = "Optional IAM role ARN for S3 replication"
  type        = string
  default     = ""
}

variable "s3_event_prefix" {
  description = "Optional prefix filter for S3 upload notifications"
  type        = string
  default     = ""
}
