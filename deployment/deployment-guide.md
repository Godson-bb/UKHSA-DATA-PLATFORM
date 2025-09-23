# Deployment Guide

## Prerequisites
- AWS CLI and Terraform 1.6+
- Terraform state backend configured (local or remote)
- AWS credentials with permissions to manage Lambda, Glue, S3, Step Functions, SNS, SQS, IAM, and CloudWatch

## Packaging Artifacts
Use `deployment/scripts/deploy.sh <environment>` to package Lambda functions, layers, and Glue scripts into the `ukhsa-artifacts-<env>` bucket. The script prints a summary of the uploaded keys for reference.

## Terraform Deployment
```bash
cd infrastructure/terraform
terraform init
terraform apply -var-file=dev.tfvars   # staging.tfvars / prod.tfvars as required
```

### Notes
- Update the `*.tfvars` files with the artifact URIs produced by the packaging script before running `terraform apply`.
- `terraform destroy -var-file=<env>.tfvars` can be used for rollbacks (the helper script `deployment/scripts/rollback.sh` wraps this command).
- State machine roles, Step Functions state machine, Lambda functions, Glue jobs, S3 buckets, SNS topics, and SQS queues are all managed by Terraform modules.

## Post-Deployment Verification
1. Upload a synthetic file to the `system-upload-<env>` bucket and confirm Step Functions execution.
2. Verify Macie scanning, validation logs, and curated Parquet creation.
3. Check notifications (SNS/SES), CloudWatch dashboards, and alarms.
4. Run end-to-end integration tests (`pytest tests/integration`).

## Rollback
```bash
./deployment/scripts/rollback.sh <environment>
```
This destroys the Terraform-managed resources for the specified environment. Use with caution, especially in production environments.
