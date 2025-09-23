variable "environment" {
  type        = string
  description = "Environment name"
}

variable "state_machine_arn" {
  type        = string
  description = "State machine ARN to invoke"
}

variable "package_s3_bucket" {
  type        = string
  description = "Bucket hosting the Lambda package"
}

variable "package_s3_key" {
  type        = string
  description = "S3 key for the Lambda zip"
}

variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "this" {
  name = "system-orchestrator-starter-${var.environment}-role"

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

resource "aws_iam_role_policy" "start_execution" {
  name = "StepFunctionsStartExecution"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect   = "Allow",
      Action   = ["states:StartExecution"],
      Resource = var.state_machine_arn
    }]
  })
}

resource "aws_lambda_function" "this" {
  function_name = "system-orchestrator-starter-${var.environment}"
  description   = "Starts the Step Functions orchestration when invoked"
  runtime       = "python3.11"
  handler       = "start.handler"
  s3_bucket     = var.package_s3_bucket
  s3_key        = var.package_s3_key
  role          = aws_iam_role.this.arn
  timeout       = 60
  memory_size   = 256

  environment {
    variables = {
      STATE_MACHINE_ARN = var.state_machine_arn
    }
  }

  tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

output "orchestrator_starter_function_arn" {
  description = "ARN of the orchestrator starter Lambda"
  value       = aws_lambda_function.this.arn
}

output "orchestrator_starter_function_name" {
  description = "Name of the orchestrator starter Lambda"
  value       = aws_lambda_function.this.function_name
}

output "orchestrator_starter_role_arn" {
  description = "Execution role ARN"
  value       = aws_iam_role.this.arn
}
