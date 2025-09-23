variable "environment" {
  type        = string
  description = "Environment name"
}

variable "kms_key_arn" {
  type        = string
  description = "ARN of the KMS key for SSE-KMS encryption"
}

variable "replication_destination_bucket" {
  type        = string
  default     = ""
  description = "Destination bucket ARN for cross-region replication"
}

variable "replication_role_arn" {
  type        = string
  default     = ""
  description = "IAM role ARN used for S3 replication"
}

variable "tags" {
  type    = map(string)
  default = {}
}

data "aws_region" "current" {}

locals {
  base_tags = merge({
    Service     = "ukhsa-data-platform"
    Environment = var.environment
  }, var.tags)
}

resource "aws_s3_bucket" "upload" {
  bucket = "system-upload-${var.environment}"
  tags   = local.base_tags
}

resource "aws_s3_bucket_versioning" "upload" {
  bucket = aws_s3_bucket.upload.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "upload" {
  bucket = aws_s3_bucket.upload.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "upload" {
  bucket                  = aws_s3_bucket.upload.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "upload" {
  bucket = aws_s3_bucket.upload.id
  rule {
    id     = "TransitionToIA"
    status = "Enabled"
    filter { prefix = "" }
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
    expiration {
      days = 60
    }
  }
}

resource "aws_s3_bucket" "validation_logs" {
  bucket = "system-validation-logs-${var.environment}"
  tags   = local.base_tags
}

resource "aws_s3_bucket_versioning" "validation_logs" {
  bucket = aws_s3_bucket.validation_logs.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "validation_logs" {
  bucket = aws_s3_bucket.validation_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "validation_logs" {
  bucket                  = aws_s3_bucket.validation_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "validation_logs" {
  bucket = aws_s3_bucket.validation_logs.id
  rule {
    id     = "ArchiveToGlacier"
    status = "Enabled"
    filter { prefix = "" }
    transition {
      days          = 400
      storage_class = "GLACIER"
    }
  }
}

resource "aws_s3_bucket" "curated" {
  bucket = "system-curated-${var.environment}"
  tags   = local.base_tags
}

resource "aws_s3_bucket_versioning" "curated" {
  bucket = aws_s3_bucket.curated.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "curated" {
  bucket = aws_s3_bucket.curated.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "curated" {
  bucket                  = aws_s3_bucket.curated.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "curated" {
  bucket = aws_s3_bucket.curated.id
  rule {
    id     = "RetainWithLock"
    status = "Enabled"
    filter { prefix = "" }
    transition {
      days          = 1095
      storage_class = "STANDARD_IA"
    }
  }
}

resource "aws_s3_bucket" "download" {
  bucket = "system-download-${var.environment}"
  tags   = local.base_tags
}

resource "aws_s3_bucket_versioning" "download" {
  bucket = aws_s3_bucket.download.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "download" {
  bucket = aws_s3_bucket.download.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "download" {
  bucket                  = aws_s3_bucket.download.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "download" {
  bucket = aws_s3_bucket.download.id
  rule {
    id     = "TransitionToIA"
    status = "Enabled"
    filter { prefix = "" }
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }
  }
}

resource "aws_s3_bucket" "quarantine" {
  bucket = "system-quarantine-${var.environment}"
  tags   = local.base_tags
}

resource "aws_s3_bucket_versioning" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "quarantine" {
  bucket                  = aws_s3_bucket.quarantine.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id
  rule {
    id     = "ExpireQuarantined"
    status = "Enabled"
    filter { prefix = "" }
    expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket_replication_configuration" "curated" {
  count = var.replication_destination_bucket != "" && var.replication_role_arn != "" ? 1 : 0

  role   = var.replication_role_arn
  bucket = aws_s3_bucket.curated.id

  rule {
    id     = "CuratedDR"
    status = "Enabled"

    destination {
      bucket        = var.replication_destination_bucket
      storage_class = "STANDARD"
    }
  }
}

output "upload_bucket_name" {
  value       = aws_s3_bucket.upload.bucket
  description = "Upload bucket name"
}

output "upload_bucket_arn" {
  value       = aws_s3_bucket.upload.arn
  description = "Upload bucket ARN"
}

output "validation_logs_bucket_name" {
  value       = aws_s3_bucket.validation_logs.bucket
  description = "Validation logs bucket name"
}

output "validation_logs_bucket_arn" {
  value       = aws_s3_bucket.validation_logs.arn
  description = "Validation logs bucket ARN"
}

output "curated_bucket_name" {
  value       = aws_s3_bucket.curated.bucket
  description = "Curated bucket name"
}

output "curated_bucket_arn" {
  value       = aws_s3_bucket.curated.arn
  description = "Curated bucket ARN"
}

output "download_bucket_name" {
  value       = aws_s3_bucket.download.bucket
  description = "Download bucket name"
}

output "download_bucket_arn" {
  value       = aws_s3_bucket.download.arn
  description = "Download bucket ARN"
}

output "quarantine_bucket_name" {
  value       = aws_s3_bucket.quarantine.bucket
  description = "Quarantine bucket name"
}

output "quarantine_bucket_arn" {
  value       = aws_s3_bucket.quarantine.arn
  description = "Quarantine bucket ARN"
}
