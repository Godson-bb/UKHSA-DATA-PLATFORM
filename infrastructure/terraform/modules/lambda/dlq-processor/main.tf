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

variable "alarm_topic_arn" {
  type        = string
  description = "SNS topic ARN for surfacing DLQ processing failures"
}

variable "dlq_queue_arn" {
  type        = string
  description = "ARN of the DLQ to poll"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags"
}

resource "aws_iam_role" "this" {
  name = "system-dlq-processor-${var.environment}-role"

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

resource "aws_iam_role_policy" "dlq_access" {
  name = "DlqAccess"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"],
        Resource = var.dlq_queue_arn
      },
      {
        Effect   = "Allow",
        Action   = "sns:Publish",
        Resource = var.alarm_topic_arn
      }
    ]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-dlq-processor-${var.environment}"
  description   = "Consumes failed validation events, resolves known issues, alerts on unknown ones"
  runtime       = "python3.11"
  handler       = "error_handling.dlq_processor.lambda_handler"
  s3_bucket     = var.package_s3_bucket
  s3_key        = var.package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 300
  memory_size   = 256

  environment {
    variables = {
      ALERT_TOPIC_ARN = var.alarm_topic_arn
    }
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

output "dlq_processor_function_arn" {
  description = "ARN of the DLQ processor Lambda"
  value       = aws_lambda_function.this.arn
}

output "dlq_processor_role_arn" {
  description = "Execution role ARN for the DLQ processor"
  value       = aws_iam_role.this.arn
}

output "dlq_processor_function_name" {
  description = "Name of the DLQ processor Lambda"
  value       = aws_lambda_function.this.function_name
}
