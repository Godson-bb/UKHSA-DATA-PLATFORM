variable "environment" {
  type        = string
  description = "Environment name"
}

variable "package_s3_bucket" {
  type        = string
  description = "Bucket hosting the Lambda deployment package"
}

variable "package_s3_key" {
  type        = string
  description = "S3 key for the Lambda deployment artifact"
}

variable "curated_bucket_name" {
  type        = string
  description = "Name of the curated bucket"
}

variable "download_bucket_name" {
  type        = string
  description = "Name of the download bucket"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags"
}

resource "aws_iam_role" "this" {
  name = "system-distribution-${var.environment}-role"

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

resource "aws_iam_role_policy" "copy_access" {
  name = "DistributionCopyAccess"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = ["s3:GetObject", "s3:GetObjectTagging"],
        Resource = "arn:aws:s3:::${var.curated_bucket_name}/*"
      },
      {
        Effect   = "Allow",
        Action   = ["s3:PutObject", "s3:PutObjectAcl", "s3:CopyObject"],
        Resource = "arn:aws:s3:::${var.download_bucket_name}/*"
      }
    ]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-distribution-${var.environment}"
  description   = "Copies curated datasets into download locations and returns metadata"
  runtime       = "python3.11"
  handler       = "copy_handler.lambda_handler"
  s3_bucket     = var.package_s3_bucket
  s3_key        = var.package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 120
  memory_size   = 256

  environment {
    variables = {
      DOWNLOAD_BUCKET = var.download_bucket_name
      CURATED_BUCKET  = var.curated_bucket_name
    }
  }

  tracing_config {
    mode = "Active"
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

output "distribution_function_arn" {
  description = "ARN of the distribution Lambda"
  value       = aws_lambda_function.this.arn
}

output "distribution_function_role_arn" {
  description = "Role ARN for the distribution Lambda"
  value       = aws_iam_role.this.arn
}

output "distribution_function_name" {
  description = "Name of the distribution Lambda"
  value       = aws_lambda_function.this.function_name
}
