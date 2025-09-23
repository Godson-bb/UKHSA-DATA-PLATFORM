variable "environment" {
  type        = string
  description = "Environment name"
}

variable "validation_package_s3_bucket" {
  type        = string
  description = "Bucket hosting the Lambda deployment package"
}

variable "validation_package_s3_key" {
  type        = string
  description = "Key for the Lambda deployment artifact"
}

variable "validation_layer_arn" {
  type        = string
  description = "ARN for the shared validation utilities layer"
}

variable "dlq_arn" {
  type        = string
  description = "ARN of the DLQ to publish validation failures"
}

variable "environment_variables" {
  type        = map(string)
  default     = {}
  description = "Environment variables to inject"
}

variable "kms_key_arn" {
  type        = string
  default     = ""
  description = "Optional KMS key ARN for encrypting environment variables"
}

variable "uploads_bucket_name" {
  type        = string
  description = "Uploads bucket name"
}

variable "reference_bucket_name" {
  type        = string
  description = "Reference data bucket name"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "this" {
  name = "system-validation-${var.environment}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action    = "sts:AssumeRole",
      Effect    = "Allow",
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

resource "aws_iam_role_policy_attachment" "basic_execution" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "s3_access" {
  name = "S3ValidationAccess"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = ["s3:GetObject", "s3:GetObjectAttributes"],
        Resource = "arn:aws:s3:::${var.uploads_bucket_name}/*"
      },
      {
        Effect   = "Allow",
        Action   = ["s3:GetObject"],
        Resource = "arn:aws:s3:::${var.reference_bucket_name}/*"
      },
      {
        Effect   = "Allow",
        Action   = ["states:SendTaskSuccess", "states:SendTaskFailure"],
        Resource = "*"
      },
      {
        Effect   = "Allow",
        Action   = "sqs:SendMessage",
        Resource = var.dlq_arn
      }
    ]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-validation-${var.environment}"
  description   = "Validates uploaded files for schema, quality, and compliance"
  runtime       = "python3.11"
  handler       = "handler.lambda_handler"
  s3_bucket     = var.validation_package_s3_bucket
  s3_key        = var.validation_package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 900
  memory_size   = 512

  layers = [var.validation_layer_arn]

  tracing_config {
    mode = "Active"
  }

  dead_letter_config {
    target_arn = var.dlq_arn
  }

  kms_key_arn = var.kms_key_arn != "" ? var.kms_key_arn : null

  environment {
    variables = var.environment_variables
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

output "validation_function_arn" {
  description = "ARN of the validation Lambda"
  value       = aws_lambda_function.this.arn
}

output "validation_function_role_arn" {
  description = "Execution role ARN for the validation Lambda"
  value       = aws_iam_role.this.arn
}

output "validation_function_name" {
  description = "Name of the validation Lambda"
  value       = aws_lambda_function.this.function_name
}
