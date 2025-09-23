variable "environment" {
  type        = string
  description = "Environment name"
}

variable "state_machine_role_arn" {
  type        = string
  description = "IAM role ARN for the state machine"
}

variable "macie_scan_function_arn" {
  type        = string
  description = "Lambda ARN for Macie scan task"
}

variable "validation_function_arn" {
  type        = string
  description = "Lambda ARN for validation task"
}

variable "large_file_validation_job_name" {
  type        = string
  description = "Glue job name for large-file validation"
}

variable "standardisation_job_name" {
  type        = string
  description = "Glue job name for standardisation"
}

variable "distribution_function_arn" {
  type        = string
  description = "Lambda ARN for distribution task"
}

variable "notification_topic_arn" {
  type        = string
  description = "SNS topic ARN for workflow notifications"
}

resource "aws_sfn_state_machine" "this" {
  name     = "system-data-ingestion-${var.environment}"
  role_arn = var.state_machine_role_arn
  type     = "STANDARD"

  tracing_configuration {
    enabled = true
  }

  definition = jsonencode({
    Comment = "UKHSA Data Sharing Workflow",
    StartAt = "MacieScan",
    States = {
      MacieScan = {
        Type       = "Task",
        Resource   = var.macie_scan_function_arn,
        InputPath  = "$",
        ResultPath = "$.pii",
        Retry = [{
          ErrorEquals     = ["Lambda.ServiceException", "Lambda.AWSLambdaException", "Lambda.SdkClientException"],
          IntervalSeconds = 2,
          MaxAttempts     = 3,
          BackoffRate     = 2.0
        }],
        Catch = [{
          ErrorEquals = ["States.ALL"],
          ResultPath  = "$.error",
          Next        = "NotifyGenericFailure"
        }],
        Next = "CheckPiiResult"
      },
      CheckPiiResult = {
        Type = "Choice",
        Choices = [{
          Variable     = "$.pii.status",
          StringEquals = "PII_FOUND",
          Next         = "NotifyPiiDetected"
        }],
        Default = "RouteBySize"
      },
      NotifyPiiDetected = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = var.notification_topic_arn,
          Message = {
            status   = "PII_DETECTED",
            object   = "$.object",
            findings = "$.pii.findings"
          },
          Subject = "UKHSA ingestion quarantined due to PII"
        },
        ResultPath = "$.notification",
        Next       = "FailDueToPii"
      },
      FailDueToPii = {
        Type  = "Fail",
        Error = "PiiDetectionFailure",
        Cause = "Macie identified PII in uploaded file"
      },
      RouteBySize = {
        Type = "Choice",
        Choices = [{
          Variable                 = "$.object.sizeBytes",
          NumericGreaterThanEquals = 5368709120,
          Next                     = "ValidateLargeFile"
        }],
        Default = "ValidateSmallFile"
      },
      ValidateSmallFile = {
        Type       = "Task",
        Resource   = var.validation_function_arn,
        InputPath  = "$",
        ResultPath = "$.validation",
        Catch = [{
          ErrorEquals = ["ValidationFailedException"],
          ResultPath  = "$.error",
          Next        = "NotifyValidationFailure"
          }, {
          ErrorEquals = ["States.ALL"],
          ResultPath  = "$.error",
          Next        = "NotifyGenericFailure"
        }],
        Next = "RunStandardisationJob"
      },
      ValidateLargeFile = {
        Type     = "Task",
        Resource = "arn:aws:states:::glue:startJobRun.sync",
        Parameters = {
          JobName = var.large_file_validation_job_name,
          Arguments = {
            "--s3_uri.$"   = "$.object.uri",
            "--metadata.$" = "States.JsonToString($.object)"
          }
        },
        Catch = [{
          ErrorEquals = ["Glue.AWSGlueException", "Glue.EntityNotFoundException", "States.ALL"],
          ResultPath  = "$.error",
          Next        = "NotifyValidationFailure"
        }],
        Next = "RunStandardisationJob"
      },
      RunStandardisationJob = {
        Type     = "Task",
        Resource = "arn:aws:states:::glue:startJobRun.sync",
        Parameters = {
          JobName = var.standardisation_job_name,
          Arguments = {
            "--source_uri.$" = "$.object.uri",
            "--validated.$"  = "States.JsonToString($.validation)"
          }
        },
        Catch = [{
          ErrorEquals = ["Glue.AWSGlueException", "Glue.EntityNotFoundException", "States.ALL"],
          ResultPath  = "$.error",
          Next        = "NotifyGenericFailure"
        }],
        Next = "PrepareDownload"
      },
      PrepareDownload = {
        Type       = "Task",
        Resource   = var.distribution_function_arn,
        InputPath  = "$",
        ResultPath = "$.distribution",
        Catch = [{
          ErrorEquals = ["States.ALL"],
          ResultPath  = "$.error",
          Next        = "NotifyGenericFailure"
        }],
        Next = "NotifySuccess"
      },
      NotifySuccess = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = var.notification_topic_arn,
          Message = {
            status       = "SUCCESS",
            object       = "$.object",
            pii          = "$.pii",
            validation   = "$.validation",
            distribution = "$.distribution"
          },
          Subject = "UKHSA ingestion completed"
        },
        End = true
      },
      NotifyValidationFailure = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = var.notification_topic_arn,
          Message = {
            status = "VALIDATION_FAILED",
            object = "$.object",
            error  = "$.error"
          },
          Subject = "UKHSA ingestion validation failed"
        },
        Next = "FailDueToValidation"
      },
      FailDueToValidation = {
        Type  = "Fail",
        Error = "ValidationFailure",
        Cause = "Data validation failed"
      },
      NotifyGenericFailure = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = var.notification_topic_arn,
          Message = {
            status = "FAILED",
            object = "$.object",
            error  = "$.error"
          },
          Subject = "UKHSA ingestion failure"
        },
        Next = "FailDueToSystem"
      },
      FailDueToSystem = {
        Type  = "Fail",
        Error = "SystemFailure",
        Cause = "Unexpected system failure"
      }
    }
  })

  tags = {
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }
}

output "state_machine_arn" {
  description = "ARN of the Step Functions state machine"
  value       = aws_sfn_state_machine.this.arn
}
