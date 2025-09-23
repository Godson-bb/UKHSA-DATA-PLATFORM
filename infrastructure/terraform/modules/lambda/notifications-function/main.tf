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

variable "sns_topic_arn" {
  type        = string
  description = "Default SNS topic for notifications"
}

variable "ses_source_email" {
  type        = string
  description = "Verified SES identity used for emails"
}

variable "ses_recipient_email" {
  type        = string
  description = "Default recipient for notifications"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "this" {
  name = "system-notifications-${var.environment}-role"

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

resource "aws_iam_role_policy" "publish" {
  name = "NotificationPublish"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = "sns:Publish",
        Resource = var.sns_topic_arn
      },
      {
        Effect   = "Allow",
        Action   = "ses:SendEmail",
        Resource = "*"
      }
    ]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-notifications-${var.environment}"
  description   = "Publishes success/failure notifications to SNS and SES"
  runtime       = "python3.11"
  handler       = "sns_handler.lambda_handler"
  s3_bucket     = var.package_s3_bucket
  s3_key        = var.package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 120
  memory_size   = 256

  environment {
    variables = {
      SNS_TOPIC_ARN = var.sns_topic_arn
      SES_SOURCE    = var.ses_source_email
      SES_RECIPIENT = var.ses_recipient_email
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

output "notifications_function_arn" {
  description = "ARN of the notifications Lambda"
  value       = aws_lambda_function.this.arn
}

output "notifications_function_role_arn" {
  description = "Execution role ARN for the notifications Lambda"
  value       = aws_iam_role.this.arn
}

output "notifications_function_name" {
  description = "Name of the notifications Lambda"
  value       = aws_lambda_function.this.function_name
}
