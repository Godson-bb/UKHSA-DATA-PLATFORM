variable "environment" {
  type        = string
  description = "Environment name"
}

variable "lambda_function_name" {
  type        = string
  description = "Name of the Lambda function to monitor"
}

variable "glue_job_name" {
  type        = string
  description = "Name of the Glue job to monitor"
}

variable "dlq_name" {
  type        = string
  description = "Name of the DLQ to monitor"
}

variable "sns_topic_arn" {
  type        = string
  description = "SNS topic ARN for alarm notifications"
}

variable "region" {
  type        = string
  description = "Optional AWS region override for dashboard widgets"
  default     = null
}

data "aws_region" "current" {}

locals {
  widget_region = coalesce(var.region, data.aws_region.current.name)
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "system-validation-${var.environment}"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [["AWS/Lambda", "Errors", "FunctionName", var.lambda_function_name]]
          view    = "timeSeries"
          stacked = false
          region  = local.widget_region
          stat    = "Sum"
          period  = 300
          title   = "Lambda Errors"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [["AWS/Glue", "glue.driver.aggregate.elapsedTime", "JobName", var.glue_job_name, "JobRunId", "ALL", "Type", "driver"]]
          view    = "timeSeries"
          stacked = false
          region  = local.widget_region
          stat    = "Average"
          period  = 300
          title   = "Glue Job Duration"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          metrics = [["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", var.dlq_name]]
          view    = "timeSeries"
          stacked = false
          region  = local.widget_region
          stat    = "Sum"
          period  = 300
          title   = "DLQ Depth"
        }
      }
    ]
  })
}

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "system-lambda-errors-high-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 3600
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Lambda errors exceed 1 per hour"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    FunctionName = var.lambda_function_name
  }
}

resource "aws_cloudwatch_metric_alarm" "dlq_depth" {
  alarm_name          = "system-dlq-depth-high-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 300
  statistic           = "Maximum"
  threshold           = 10
  alarm_description   = "DLQ message depth exceeds 10"
  alarm_actions       = [var.sns_topic_arn]
  ok_actions          = [var.sns_topic_arn]

  dimensions = {
    QueueName = var.dlq_name
  }
}

resource "aws_cloudwatch_metric_alarm" "glue_failures" {
  alarm_name          = "system-glue-failures-high-${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "glue.driver.aggregate.failed"
  namespace           = "AWS/Glue"
  period              = 86400
  statistic           = "Average"
  threshold           = 0.05
  alarm_description   = "Glue job failure rate exceeds 5% over 24 hours"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    JobName  = var.glue_job_name
    JobRunId = "ALL"
    Type     = "driver"
  }
}

output "dashboard_name" {
  description = "Name of the CloudWatch dashboard"
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}

output "lambda_errors_alarm_arn" {
  description = "ARN of the Lambda errors alarm"
  value       = aws_cloudwatch_metric_alarm.lambda_errors.arn
}

output "dlq_depth_alarm_arn" {
  description = "ARN of the DLQ depth alarm"
  value       = aws_cloudwatch_metric_alarm.dlq_depth.arn
}

output "glue_failures_alarm_arn" {
  description = "ARN of the Glue failures alarm"
  value       = aws_cloudwatch_metric_alarm.glue_failures.arn
}
