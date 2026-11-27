#!/usr/bin/env bash
set -euo pipefail

PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PKG_DIR"

# shellcheck disable=SC1091
source ./upstream.env

PATCH_REV="${1:-1}"
ARCH="$(dpkg --print-architecture)"
VERSION="${UPSTREAM_VERSION}+cosmic.${PATCH_REV}"

mkdir -p "$PKG_DIR/dist"

echo "Building punktfunk-host + punktfunk-seats ${VERSION} (${ARCH})..."
(
  cd "$PKG_DIR/src"
  VERSION="$VERSION" ARCH="$ARCH" bash packaging/debian/build-deb.sh
  VERSION="$VERSION" ARCH="$ARCH" bash packaging/debian/build-seats-deb.sh
)

cp "$PKG_DIR/src/dist/"*.deb "$PKG_DIR/dist/"
(
  cd "$PKG_DIR/dist"
  sha256sum *.deb > SHA256SUMS.txt
)

echo "Built artifacts:"
ls -lh "$PKG_DIR/dist"
