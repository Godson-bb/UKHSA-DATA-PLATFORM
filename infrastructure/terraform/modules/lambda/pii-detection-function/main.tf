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
  description = "Key for the Lambda deployment artifact"
}

variable "macie_role_arn" {
  type        = string
  description = "IAM role ARN that allows the function to interact with Macie"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "this" {
  name = "system-pii-detection-${var.environment}-role"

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

resource "aws_iam_role_policy" "macie_access" {
  name = "MacieAccess"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "macie2:CreateClassificationJob",
          "macie2:DescribeClassificationJob",
          "macie2:GetFindings",
          "macie2:ListFindings",
          "macie2:ListClassificationJobs"
        ],
        Resource = "*"
      },
      {
        Effect   = "Allow",
        Action   = ["s3:GetObject", "s3:GetObjectTagging"],
        Resource = "*"
      },
      {
        Effect   = "Allow",
        Action   = "iam:PassRole",
        Resource = var.macie_role_arn
      }
    ]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-pii-detection-${var.environment}"
  description   = "Invokes Macie to scan uploaded files for PII patterns"
  runtime       = "python3.11"
  handler       = "macie_handler.lambda_handler"
  s3_bucket     = var.package_s3_bucket
  s3_key        = var.package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 300
  memory_size   = 512

  environment {
    variables = {
      MACIE_ROLE_ARN = var.macie_role_arn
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

output "pii_detection_function_arn" {
  description = "ARN of the PII detection Lambda"
  value       = aws_lambda_function.this.arn
}

output "pii_detection_role_arn" {
  description = "Execution role ARN for the PII detection Lambda"
  value       = aws_iam_role.this.arn
}

output "pii_detection_function_name" {
  description = "Name of the PII detection Lambda"
  value       = aws_lambda_function.this.function_name
}
