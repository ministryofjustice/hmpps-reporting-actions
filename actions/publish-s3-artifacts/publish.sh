#!/usr/bin/env bash
set -euo pipefail

APP="${APP:?}"
VERSION="${VERSION:?}"
BUCKET_PREFIX="${BUCKET_PREFIX:?}"
ENVIRONMENT="${ENVIRONMENT:?}"
SOURCE_DIR="${SOURCE_DIR:?}"
MODE="${MODE:?}"
REF_NAME="${REF_NAME:?}"
PATH_SUFFIX="${PATH_SUFFIX:-}"
EXCLUDE_APP_NAME="${EXCLUDE_APP_NAME:-false}"
DEPLOY_SCRIPT="${DEPLOY_SCRIPT:-false}"
SYNC_DELETE="${SYNC_DELETE:-false}"
DRY_RUN="${DRY_RUN:-false}"
INCLUDE_PATTERN="${INCLUDE_PATTERN:-}"
EXCLUDE_PATTERN="${EXCLUDE_PATTERN:-}"

BUCKET="${BUCKET_PREFIX}-${ENVIRONMENT}"
IS_MAIN=false
if [ "${REF_NAME}" = "main" ] || [[ "${REF_NAME}" == v* ]]; then
  IS_MAIN=true
fi

if [ "${APP}" = "digital-prison-reporting-domain-builder" ]; then
  APP="domain-builder"
fi

echo "APP=${APP} VERSION=${VERSION} BUCKET=${BUCKET} MODE=${MODE} REF_NAME=${REF_NAME} IS_MAIN=${IS_MAIN}"

build_sync_args() {
  SYNC_ARGS=()
  if [ -n "${EXCLUDE_PATTERN}" ]; then
    SYNC_ARGS+=(--exclude "${EXCLUDE_PATTERN}")
  fi
  if [ -n "${INCLUDE_PATTERN}" ]; then
    SYNC_ARGS+=(--include "${INCLUDE_PATTERN}")
  fi
  if [ "${SYNC_DELETE}" = "true" ] || [ "${SYNC_DELETE}" = "1" ]; then
    SYNC_ARGS+=(--delete)
  fi
}

run_aws() {
  if [ "${DRY_RUN}" = "true" ] || [ "${DRY_RUN}" = "1" ]; then
    echo "DRY_RUN: aws $*"
  else
    aws "$@"
  fi
}

case "${MODE}" in
  gradle)
    if [ "${IS_MAIN}" = true ]; then
      DEST="s3://${BUCKET}/build-artifacts/${APP}/jars"
      SCRIPT_DEST="s3://${BUCKET}/build-artifacts/${APP}/scripts"
    else
      DEST="s3://${BUCKET}/build-artifacts/dev-sandbox/${APP}/jars"
      SCRIPT_DEST="s3://${BUCKET}/build-artifacts/dev-sandbox/${APP}/scripts"
    fi

    BUILD_PATH="${SOURCE_DIR}"
    echo "Listing artifacts in ${BUILD_PATH}"
    ls -la "${BUILD_PATH}" || true

    shopt -s nullglob
    for JAR_FILE in "${BUILD_PATH}/${APP}-"*"${VERSION}"*.jar; do
      LATEST_JAR_FILE=${JAR_FILE//${VERSION}/vLatest}
      echo "Tagging: ${JAR_FILE} -> ${LATEST_JAR_FILE}"
      cp -v "${JAR_FILE}" "${LATEST_JAR_FILE}"
    done
    shopt -u nullglob

    if [ -z "${INCLUDE_PATTERN}" ]; then
      SYNC_ARGS=(--exclude '*' --include '*-all*jar')
    else
      build_sync_args
    fi
    echo "Publishing jars to ${DEST}"
    run_aws s3 sync "${BUILD_PATH}" "${DEST}" "${SYNC_ARGS[@]}"

    if [ "${DEPLOY_SCRIPT}" = "true" ] || [ "${DEPLOY_SCRIPT}" = "1" ]; then
      SCALA_SCRIPT="${SCRIPT_DEST}/${APP}-vLatest.scala"
      if [ "${DRY_RUN}" = "true" ] || [ "${DRY_RUN}" = "1" ]; then
        echo "DRY_RUN: ensure placeholder script ${SCALA_SCRIPT}"
      else
        if aws s3 ls "${SCALA_SCRIPT}" >/dev/null 2>&1; then
          echo "Script already exists, skipping: ${SCALA_SCRIPT}"
        else
          echo "Creating placeholder script ${SCALA_SCRIPT}"
          echo "${APP}" | aws s3 cp - "${SCALA_SCRIPT}"
        fi
      fi
    fi
    ;;

  python)
    if [ "${IS_MAIN}" = true ]; then
      DEST="s3://${BUCKET}/build-artifacts/${APP}/zips"
    else
      DEST="s3://${BUCKET}/build-artifacts/dev-sandbox/${APP}/zips"
    fi

    BUILD_PATH="${SOURCE_DIR}"
    echo "Listing zips in ${BUILD_PATH}"
    ls -la "${BUILD_PATH}" || true

    shopt -s nullglob
    for ZIP_FILE in "${BUILD_PATH}/${APP}-"*"${VERSION}"*.zip; do
      LATEST_ZIP_FILE=${ZIP_FILE//${VERSION}/vLatest}
      echo "Tagging: ${ZIP_FILE} -> ${LATEST_ZIP_FILE}"
      cp -v "${ZIP_FILE}" "${LATEST_ZIP_FILE}"
    done
    shopt -u nullglob

    if [ -z "${INCLUDE_PATTERN}" ]; then
      SYNC_ARGS=(--exclude '*' --include '*zip')
    else
      build_sync_args
    fi
    echo "Publishing zips to ${DEST}"
    run_aws s3 sync "${BUILD_PATH}" "${DEST}" "${SYNC_ARGS[@]}"
    ;;

  files)
    if [ "${IS_MAIN}" = true ] || [ "${ENVIRONMENT}" = "production" ]; then
      if [ "${EXCLUDE_APP_NAME}" = "true" ] || [ "${EXCLUDE_APP_NAME}" = "1" ]; then
        DEST="s3://${BUCKET}/${PATH_SUFFIX}"
      else
        DEST="s3://${BUCKET}/${APP}/${PATH_SUFFIX}"
      fi
    else
      if [ "${EXCLUDE_APP_NAME}" = "true" ] || [ "${EXCLUDE_APP_NAME}" = "1" ]; then
        DEST="s3://${BUCKET}/dev-sandbox/${PATH_SUFFIX}"
      else
        DEST="s3://${BUCKET}/${APP}/dev-sandbox/${PATH_SUFFIX}"
      fi
    fi

    build_sync_args
    echo "Publishing files from ${SOURCE_DIR} to ${DEST}"
    run_aws s3 sync "${SOURCE_DIR}" "${DEST}" "${SYNC_ARGS[@]}"
    ;;

  *)
    echo "::error::Unknown MODE '${MODE}' (expected gradle|python|files)"
    exit 1
    ;;
esac

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "destination=${DEST}" >> "$GITHUB_OUTPUT"
fi
echo "Publish complete → ${DEST}"
