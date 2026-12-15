#!/usr/bin/env bash
set -euo pipefail

REFRESH="${REFRESH:-true}"
if [ "${REFRESH}" != "true" ] && [ "${REFRESH}" != "1" ]; then
  echo "refresh=false; skipping lambda update"
  exit 0
fi

FUNCTION_NAME="${FUNCTION_NAME:?}"
APP="${APP:?}"
VERSION="${VERSION:?}"
BUCKET_PREFIX="${BUCKET_PREFIX:?}"
ENVIRONMENT="${ENVIRONMENT:?}"
REF_NAME="${REF_NAME:?}"
ARTIFACT_KIND="${ARTIFACT_KIND:-jar}"
JAR_PREFIX="${JAR_PREFIX:-}"
DRY_RUN_ONLY="${DRY_RUN_ONLY:-false}"

if [ -z "${JAR_PREFIX}" ]; then
  JAR_PREFIX="${APP}"
fi

if [ "${APP}" = "digital-prison-reporting-domain-builder" ]; then
  APP="domain-builder"
fi

BUCKET="${BUCKET_PREFIX}-${ENVIRONMENT}"

if [ "${ARTIFACT_KIND}" = "python" ] || [ "${ARTIFACT_KIND}" = "zip" ]; then
  ARTIFACT_FILE="${JAR_PREFIX}-${VERSION}.zip"
  if [ "${REF_NAME}" = "main" ]; then
    KEY="build-artifacts/${APP}/zips/${ARTIFACT_FILE}"
  else
    KEY="build-artifacts/dev-sandbox/${APP}/zips/${ARTIFACT_FILE}"
  fi
else
  ARTIFACT_FILE="${JAR_PREFIX}-${VERSION}-all.jar"
  if [ "${REF_NAME}" = "main" ]; then
    KEY="build-artifacts/${APP}/jars/${ARTIFACT_FILE}"
  else
    KEY="build-artifacts/dev-sandbox/${APP}/jars/${ARTIFACT_FILE}"
  fi
fi

echo "FUNCTION=${FUNCTION_NAME} BUCKET=${BUCKET} KEY=${KEY}"

echo "Dry-run update-function-code"
aws lambda update-function-code \
  --function-name "${FUNCTION_NAME}" \
  --s3-bucket "${BUCKET}" \
  --s3-key "${KEY}" \
  --dry-run

if [ "${DRY_RUN_ONLY}" = "true" ] || [ "${DRY_RUN_ONLY}" = "1" ]; then
  echo "dry-run-only=true; skipping real update"
  exit 0
fi

echo "Updating function code for real"
aws lambda update-function-code \
  --function-name "${FUNCTION_NAME}" \
  --s3-bucket "${BUCKET}" \
  --s3-key "${KEY}"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "s3-key=${KEY}" >> "$GITHUB_OUTPUT"
  echo "s3-bucket=${BUCKET}" >> "$GITHUB_OUTPUT"
fi
