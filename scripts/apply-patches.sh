#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <package> [--keep-src]" >&2
  exit 1
fi

PKG="$1"
shift

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$ROOT_DIR/packages/$PKG"

if [ ! -f "$PKG_DIR/upstream.env" ]; then
  echo "Error: unknown package '$PKG' (missing $PKG_DIR/upstream.env)" >&2
  exit 1
fi

cd "$PKG_DIR"
# shellcheck disable=SC1091
source ./upstream.env

if [ "${1:-}" != "--keep-src" ]; then
  rm -rf src
  git clone --filter=blob:none --branch "$UPSTREAM_TAG" "$UPSTREAM_REPO" src
elif [ ! -d src/.git ]; then
  git clone --filter=blob:none --branch "$UPSTREAM_TAG" "$UPSTREAM_REPO" src
else
  git -C src fetch origin "refs/tags/${UPSTREAM_TAG}:refs/tags/${UPSTREAM_TAG}"
  git -C src checkout --force "$UPSTREAM_TAG"
  git -C src clean -fd
fi

shopt -s nullglob
patches=("$PKG_DIR"/patches/*.patch)

if [ ${#patches[@]} -gt 0 ]; then
  git -C src config user.name "${GIT_AUTHOR_NAME:-CI Bot}"
  git -C src config user.email "${GIT_AUTHOR_EMAIL:-ci@example.com}"
  echo "[$PKG] Applying ${#patches[@]} patch(es) onto ${UPSTREAM_TAG}..."
  git -C src am --3way "${patches[@]}"
else
  echo "[$PKG] No patches found in patches/; checked out clean ${UPSTREAM_TAG}."
fi
