#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <package>" >&2
  exit 1
fi

PKG="$1"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$ROOT_DIR/packages/$PKG"

if [ ! -f "$PKG_DIR/upstream.env" ]; then
  echo "Error: unknown package '$PKG' (missing $PKG_DIR/upstream.env)" >&2
  exit 1
fi

cd "$PKG_DIR"
# shellcheck disable=SC1091
source ./upstream.env

if [ ! -d src/.git ]; then
  echo "Error: $PKG_DIR/src is not a git repository. Run ./scripts/apply-patches.sh $PKG first." >&2
  exit 1
fi

mkdir -p patches
rm -f patches/*.patch

count=$(git -C src rev-list --count "${UPSTREAM_TAG}..HEAD")
if [ "$count" -eq 0 ]; then
  echo "[$PKG] No commits found above ${UPSTREAM_TAG} in src/."
  exit 0
fi

git -C src format-patch "${UPSTREAM_TAG}..HEAD" -o "$PKG_DIR/patches"
echo "[$PKG] Exported ${count} patch(es) to packages/${PKG}/patches/."
