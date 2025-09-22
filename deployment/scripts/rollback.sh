#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-dev}"
REGION="${AWS_REGION:-eu-west-2}"
STACK_PREFIX="ukhsa-data-platform"

STACKS=(
  "${STACK_PREFIX}-workflow-${ENVIRONMENT}"
  "${STACK_PREFIX}-distribution-${ENVIRONMENT}"
  "${STACK_PREFIX}-notifications-${ENVIRONMENT}"
  "${STACK_PREFIX}-pii-${ENVIRONMENT}"
  "${STACK_PREFIX}-lambda-${ENVIRONMENT}"
  "${STACK_PREFIX}-layers-${ENVIRONMENT}"
  "${STACK_PREFIX}-glue-standardisation-${ENVIRONMENT}"
  "${STACK_PREFIX}-glue-largefile-${ENVIRONMENT}"
  "${STACK_PREFIX}-s3-${ENVIRONMENT}"
)

echo "Rolling back stacks for ${ENVIRONMENT}"
for stack in "${STACKS[@]}"; do
  if aws cloudformation describe-stacks --stack-name "$stack" --region "$REGION" >/dev/null 2>&1; then
    echo "Deleting $stack"
    aws cloudformation delete-stack --stack-name "$stack" --region "$REGION"
  else
    echo "Stack $stack does not exist; skipping"
  fi
done

echo "Waiting for deletions to complete"
for stack in "${STACKS[@]}"; do
  aws cloudformation wait stack-delete-complete --stack-name "$stack" --region "$REGION" >/dev/null 2>&1 || true
done

echo "Rollback complete"
