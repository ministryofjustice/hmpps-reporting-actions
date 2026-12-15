#!/usr/bin/env bash
set -euo pipefail

MODE="${MODE:?}"
REF_NAME="${REF_NAME:?}"

curl -fsSL -o semtag.tar.gz \
  https://github.com/nico2sh/semtag/archive/refs/tags/v0.1.1.tar.gz
tar -xzf semtag.tar.gz
mv semtag-0.1.1/semtag .
chmod +x semtag
./semtag --version

VERSION=""

case "${MODE}" in
  preview)
    if [ "${REF_NAME}" = "main" ]; then
      VERSION="$(./semtag final -s patch -o)"
    else
      VERSION="$(./semtag getcurrent)"
    fi
    echo "Preview version: ${VERSION}"
    ;;
  tag)
    if [ "${REF_NAME}" != "main" ]; then
      echo "tag mode only runs on main (ref=${REF_NAME}); skipping"
      VERSION="$(./semtag getcurrent)"
    else
      ./semtag final -s patch
      VERSION="$(./semtag getlast)"
      echo "Pushed tag: ${VERSION}"
    fi
    ;;
  *)
    echo "::error::Unknown MODE '${MODE}' (expected preview|tag)"
    exit 1
    ;;
esac

if [ -z "${VERSION}" ]; then
  echo "::error::semtag produced an empty version"
  exit 1
fi

RAW_VERSION="${VERSION#v}"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "version=${RAW_VERSION}" >> "$GITHUB_OUTPUT"
  echo "tag=${VERSION}" >> "$GITHUB_OUTPUT"
fi
echo "version=${RAW_VERSION} tag=${VERSION}"
