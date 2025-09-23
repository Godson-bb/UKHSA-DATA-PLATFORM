variable "environment" {
  type        = string
  description = "Environment name"
}

variable "ops_email" {
  type        = string
  description = "Operations email address"
}

variable "security_email" {
  type        = string
  description = "Security email address"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_sns_topic" "validation" {
  name = "system-validation-events-${var.environment}"
  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

resource "aws_sns_topic_subscription" "validation_ops" {
  topic_arn = aws_sns_topic.validation.arn
  protocol  = "email"
  endpoint  = var.ops_email
}

resource "aws_sns_topic" "security" {
  name = "system-security-events-${var.environment}"
  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

resource "aws_sns_topic_subscription" "security" {
  topic_arn = aws_sns_topic.security.arn
  protocol  = "email"
  endpoint  = var.security_email
}

output "validation_notifications_topic_arn" {
  description = "ARN of the validation SNS topic"
  value       = aws_sns_topic.validation.arn
}

output "security_notifications_topic_arn" {
  description = "ARN of the security SNS topic"
  value       = aws_sns_topic.security.arn
}
