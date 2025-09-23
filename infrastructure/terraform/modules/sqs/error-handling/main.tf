variable "environment" {
  type        = string
  description = "Environment name"
}

variable "alarm_topic_arn" {
  type        = string
  description = "SNS topic ARN for operational alarms"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_sqs_queue" "validation_dlq" {
  name                       = "system-validation-dlq-${var.environment}"
  message_retention_seconds  = 1209600
  visibility_timeout_seconds = 300

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

resource "aws_cloudwatch_metric_alarm" "dlq_alarm" {
  alarm_name          = "system-validation-dlq-depth-${var.environment}"
  alarm_description   = "Alerts when DLQ accumulates messages"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = aws_sqs_queue.validation_dlq.name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
  ok_actions          = [var.alarm_topic_arn]
}

output "validation_dlq_arn" {
  description = "SQS queue ARN for the validation DLQ"
  value       = aws_sqs_queue.validation_dlq.arn
}

output "validation_dlq_name" {
  description = "SQS queue name"
  value       = aws_sqs_queue.validation_dlq.name
}
