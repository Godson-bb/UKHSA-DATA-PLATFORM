variable "environment" {
  type        = string
  description = "Environment name"
}

variable "script_location" {
  type        = string
  description = "S3 URI for the Glue ETL script"
}

variable "job_role_arn" {
  type        = string
  description = "IAM role ARN assumed by the Glue job"
}

variable "temp_bucket_name" {
  type        = string
  description = "Temporary bucket for Glue job bookmarks and staging"
}

variable "tags" {
  type        = map(string)
  description = "Additional tags to apply"
  default     = {}
}

resource "aws_glue_job" "this" {
  name         = "system-large-file-validation-${var.environment}"
  role_arn     = var.job_role_arn
  glue_version = "4.0"
  max_retries  = 1
  timeout      = 60

  command {
    name            = "glueetl"
    python_version  = "3"
    script_location = var.script_location
  }

  default_arguments = {
    "--job-language"                 = "python"
    "--TempDir"                      = "s3://${var.temp_bucket_name}/glue-temp/"
    "--enable-metrics"               = "true"
    "--enable-continuous-log-filter" = "true"
    "--enable-job-insights"          = "true"
    "--enable-spark-ui"              = "true"
    "--job-bookmark-option"          = "job-bookmark-enable"
  }

  execution_property {
    max_concurrent_runs = 1
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
    Component   = "large-file-validation"
  }, var.tags)
}

output "large_file_validation_job_name" {
  description = "Name of the Glue job"
  value       = aws_glue_job.this.name
}

output "large_file_validation_job_arn" {
  description = "ARN of the Glue job"
  value       = aws_glue_job.this.arn
}
