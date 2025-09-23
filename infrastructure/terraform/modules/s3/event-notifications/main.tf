variable "environment" {
  type        = string
  description = "Environment name"
}

variable "upload_bucket_name" {
  type        = string
  description = "Name of the upload bucket"
}

variable "upload_bucket_arn" {
  type        = string
  description = "ARN of the upload bucket"
}

variable "lambda_function_arn" {
  type        = string
  description = "ARN of the Lambda function to invoke"
}

variable "lambda_function_name" {
  type        = string
  description = "Name of the Lambda function to invoke"
}

variable "filter_prefix" {
  type        = string
  default     = ""
  description = "Optional key prefix filter"
}

resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  principal     = "s3.amazonaws.com"
  source_arn    = var.upload_bucket_arn
}

resource "aws_s3_bucket_notification" "this" {
  bucket = var.upload_bucket_name

  lambda_function {
    lambda_function_arn = var.lambda_function_arn
    events              = ["s3:ObjectCreated:Put"]
    filter_prefix       = var.filter_prefix != "" ? var.filter_prefix : null
  }

  depends_on = [aws_lambda_permission.allow_s3]
}

output "notification_id" {
  description = "ID of the S3 bucket notification configuration"
  value       = aws_s3_bucket_notification.this.id
}
