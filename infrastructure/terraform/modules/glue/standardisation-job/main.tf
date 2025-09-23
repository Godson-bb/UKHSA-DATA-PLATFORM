variable "environment" {
  type        = string
  description = "Environment name"
}

variable "script_location" {
  type        = string
  description = "S3 URI for the Glue standardisation script"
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
  default     = {}
  description = "Additional tags"
}

resource "aws_glue_job" "this" {
  name         = "system-standardisation-${var.environment}"
  role_arn     = var.job_role_arn
  glue_version = "4.0"
  max_retries  = 1
  timeout      = 120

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
    max_concurrent_runs = 2
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
    Component   = "standardisation"
  }, var.tags)
}

output "standardisation_job_name" {
  description = "Name of the Glue standardisation job"
  value       = aws_glue_job.this.name
}

output "standardisation_job_arn" {
  description = "ARN of the Glue standardisation job"
  value       = aws_glue_job.this.arn
}
