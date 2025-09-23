variable "environment" {
  type        = string
  description = "Environment name"
}

variable "layer_s3_bucket" {
  type        = string
  description = "Bucket hosting the packaged layer artifact"
}

variable "layer_s3_key" {
  type        = string
  description = "S3 key for the layer ZIP"
}

variable "compatible_runtimes" {
  type        = list(string)
  default     = ["python3.11"]
  description = "Compatible runtimes"
}

resource "aws_lambda_layer_version" "this" {
  layer_name          = "system-validation-utils-${var.environment}"
  s3_bucket           = var.layer_s3_bucket
  s3_key              = var.layer_s3_key
  compatible_runtimes = var.compatible_runtimes
  description         = "Helper utilities reused across validation Lambdas"
  license_info        = "MIT"
}

output "validation_utilities_layer_arn" {
  description = "ARN of the validation utilities layer"
  value       = aws_lambda_layer_version.this.arn
}
