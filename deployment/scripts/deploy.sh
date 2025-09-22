#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-dev}"
REGION="${AWS_REGION:-eu-west-2}"
ARTIFACT_BUCKET="${ARTIFACT_BUCKET:-ukhsa-artifacts-${ENVIRONMENT}}"
PACKAGE_ROOT=".aws-build/${ENVIRONMENT}"

mkdir -p "${PACKAGE_ROOT}"

function package_lambda() {
  local name="$1"
  local src_dir="$2"
  local zip_path="${PACKAGE_ROOT}/${name}.zip"
  echo "Packaging ${name} lambda from ${src_dir}"
  (cd "${src_dir}" && zip -qr "${OLDPWD}/${zip_path}" .)
  local s3_key="functions/${name}/${ENVIRONMENT}.zip"
  aws s3 cp "${zip_path}" "s3://${ARTIFACT_BUCKET}/${s3_key}"
  echo "s3://${ARTIFACT_BUCKET}/${s3_key}"
}

function package_glue_script() {
  local filename="$1"
  local s3_key="glue/${filename}"
  aws s3 cp "src/glue/${filename}" "s3://${ARTIFACT_BUCKET}/${s3_key}"
  echo "s3://${ARTIFACT_BUCKET}/${s3_key}"
}

echo "Uploading Lambda layer"
zip -qr "${PACKAGE_ROOT}/validation-utils-layer.zip" src/layers/validation_utils
aws s3 cp "${PACKAGE_ROOT}/validation-utils-layer.zip" "s3://${ARTIFACT_BUCKET}/layers/validation-utils-${ENVIRONMENT}.zip"

VALIDATION_PACKAGE=$(package_lambda "validation" "src/functions/validation")
PII_PACKAGE=$(package_lambda "pii-detection" "src/functions/pii_detection")
DLQ_PACKAGE=$(package_lambda "dlq-processor" "src/functions/error_handling")
NOTIFICATIONS_PACKAGE=$(package_lambda "notifications" "src/functions/notifications")
DISTRIBUTION_PACKAGE=$(package_lambda "distribution" "src/functions/distribution")

LARGE_FILE_SCRIPT=$(package_glue_script "large_file_validation.py")
STANDARDISATION_SCRIPT=$(package_glue_script "standardisation_job.py")

cat <<SUMMARY

Artifacts ready for deployment:
- Lambda Layer: s3://${ARTIFACT_BUCKET}/layers/validation-utils-${ENVIRONMENT}.zip
- Validation Lambda: ${VALIDATION_PACKAGE}
- PII Detection Lambda: ${PII_PACKAGE}
- DLQ Processor Lambda: ${DLQ_PACKAGE}
- Notifications Lambda: ${NOTIFICATIONS_PACKAGE}
- Distribution Lambda: ${DISTRIBUTION_PACKAGE}
- Glue Large File Script: ${LARGE_FILE_SCRIPT}
- Glue Standardisation Script: ${STANDARDISATION_SCRIPT}

Next steps (manual):
1. Deploy Lambda layer via infrastructure/cloudformation/lambda/layers.yaml.
2. Deploy Lambda functions using corresponding templates in infrastructure/cloudformation/lambda/ (provide S3 bucket/key params above).
3. Deploy Glue jobs using templates in infrastructure/cloudformation/glue/.
4. Deploy Step Functions workflow once function ARNs are known (state-machine.yaml parameters).
5. Update environment config with deployed ARNs to keep documentation in sync.

SUMMARY
