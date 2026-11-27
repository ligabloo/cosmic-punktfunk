#!/usr/bin/env bash
set -euo pipefail

PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PKG_DIR"

# shellcheck disable=SC1091
source ./upstream.env

PATCH_REV="${1:-1}"
ARCH="$(dpkg --print-architecture)"
DISTRO_VER="$(. /etc/os-release && echo "${VERSION_ID:-26.04}")"
DEB_VERSION="${UPSTREAM_VERSION}+patched.${PATCH_REV}~ubuntu${DISTRO_VER}"

mkdir -p "$PKG_DIR/dist"

echo "Building cosmic-comp ${DEB_VERSION} (${ARCH})..."
(
  cd "$PKG_DIR/src"
  cargo build --release --locked
)

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

PKG_ROOT="$STAGE/pkg"
mkdir -p "$PKG_ROOT/DEBIAN"

# Install binary, virtual-output helper CLI, & default configs matching upstream justfile
install -Dm0755 "$PKG_DIR/src/target/release/cosmic-comp" \
  "$PKG_ROOT/usr/bin/cosmic-comp"
install -Dm0755 "$PKG_DIR/scripts/cosmic-virtual-output" \
  "$PKG_ROOT/usr/bin/cosmic-virtual-output"
install -Dm0644 "$PKG_DIR/src/data/keybindings.ron" \
  "$PKG_ROOT/usr/share/cosmic/com.system76.CosmicSettings.Shortcuts/v1/defaults"
install -Dm0644 "$PKG_DIR/src/data/tiling-exceptions.ron" \
  "$PKG_ROOT/usr/share/cosmic/com.system76.CosmicSettings.WindowRules/v1/tiling_exception_defaults"

# Compute exact shared-library dependencies for the current distro release
mkdir -p "$STAGE/shlibs/debian"
cp "$PKG_DIR/src/debian/control" "$STAGE/shlibs/debian/control"
SHLIBS_DEPENDS="$(
  cd "$STAGE/shlibs"
  dpkg-shlibdeps -O "$PKG_ROOT/usr/bin/cosmic-comp" | sed -n 's/^shlibs:Depends=//p'
)"

INSTALLED_SIZE="$(du -sk "$PKG_ROOT/usr" | awk '{print $1}')"

cat > "$PKG_ROOT/DEBIAN/control" <<EOF
Package: cosmic-comp
Version: ${DEB_VERSION}
Architecture: ${ARCH}
Maintainer: cosmic-punktfunk
Installed-Size: ${INSTALLED_SIZE}
Section: x11
Priority: optional
Depends: ${SHLIBS_DEPENDS}, libegl1, libwayland-server0
Recommends: cosmic-session, libgl1-mesa-dri
Homepage: https://github.com/pop-os/cosmic-comp
Description: Wayland compositor of Pop!_OS COSMIC shell (patched with virtual display support)
 Built from upstream pop-os/cosmic-comp ${UPSTREAM_TAG} with custom virtual display patches applied.
EOF

DEB_FILE="$PKG_DIR/dist/cosmic-comp_${DEB_VERSION}_${ARCH}.deb"
dpkg-deb --root-owner-group --build "$PKG_ROOT" "$DEB_FILE"

TAR_FILE="$PKG_DIR/dist/cosmic-comp_${DEB_VERSION}_${ARCH}.tar.gz"
tar -C "$PKG_ROOT" -czf "$TAR_FILE" usr

(
  cd "$PKG_DIR/dist"
  sha256sum "$(basename "$DEB_FILE")" "$(basename "$TAR_FILE")" > SHA256SUMS.txt
)

echo "Built artifacts:"
ls -lh "$PKG_DIR/dist"
