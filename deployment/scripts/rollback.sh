#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-dev}"
TF_DIR="$(dirname "$0")/../../infrastructure/terraform"
TF_DIR="$(cd "${TF_DIR}" && pwd)"
TF_VARS_FILE="${TF_DIR}/${ENVIRONMENT}.tfvars"

if [[ ! -f "${TF_VARS_FILE}" ]]; then
  echo "Terraform vars file not found: ${TF_VARS_FILE}" >&2
  exit 1
fi

echo "Destroying Terraform resources for environment '${ENVIRONMENT}'"
terraform -chdir="${TF_DIR}" init -upgrade
terraform -chdir="${TF_DIR}" destroy -var-file="${ENVIRONMENT}.tfvars"

echo "Rollback complete"
