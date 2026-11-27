#!/usr/bin/env bash
set -euo pipefail

# Sets up the cosmic-punktfunk GitHub Pages APT repository (Pin-Priority 1001) plus the upstream
# punktfunk APT repository (Pin-Priority 500, so ours always wins), and installs cosmic-comp and
# punktfunk-host on Pop!_OS / Ubuntu 26.04.

PAGES_URL="${PAGES_URL:-}"
# Upstream punktfunk APT repo (provides punktfunk-web, -scripting, etc. and the base host deps).
UPSTREAM_PUNKTFUNK_URL="${UPSTREAM_PUNKTFUNK_URL:-https://git.unom.io/api/packages/unom/debian}"
UPSTREAM_PUNKTFUNK_HOST="${UPSTREAM_PUNKTFUNK_URL#https://}"
UPSTREAM_PUNKTFUNK_HOST="${UPSTREAM_PUNKTFUNK_HOST%%/*}"
PACKAGES=("cosmic-comp" "punktfunk-host")
DO_INSTALL=1

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Options:
  --url URL          GitHub Pages APT repo URL (e.g. https://user.github.io/cosmic-punktfunk)
                     (Auto-detected from `git remote get-url origin` when run inside the repo.)
  --cosmic-only      Only install cosmic-comp (skip punktfunk-host)
  --punktfunk-only   Only install punktfunk-host (skip cosmic-comp)
  --no-install       Configure the APT repository and pin priority without installing packages
  -h, --help         Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --url)
      PAGES_URL="${2:?Missing URL for --url}"
      shift 2
      ;;
    --cosmic-only)
      PACKAGES=("cosmic-comp")
      shift
      ;;
    --punktfunk-only)
      PACKAGES=("punktfunk-host")
      shift
      ;;
    --no-install)
      DO_INSTALL=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

# Auto-detect GitHub Pages URL from git origin if not explicitly provided
if [ -z "$PAGES_URL" ] && command -v git >/dev/null 2>&1; then
  REMOTE_URL="$(git remote get-url origin 2>/dev/null || true)"
  if [[ "$REMOTE_URL" =~ github\.com[:/]([^/]+)/([^/.]+)(\.git)?$ ]]; then
    OWNER="${BASH_REMATCH[1]}"
    REPO="${BASH_REMATCH[2]}"
    PAGES_URL="https://${OWNER}.github.io/${REPO}"
  fi
fi

if [ -z "$PAGES_URL" ]; then
  echo "Error: Could not determine APT repository URL." >&2
  echo "Pass --url https://<USER>.github.io/<REPO> (or run inside a git clone with a GitHub origin)." >&2
  exit 1
fi

PAGES_URL="${PAGES_URL%/}"
ORIGIN_HOST="${PAGES_URL#https://}"
ORIGIN_HOST="${ORIGIN_HOST#http://}"
ORIGIN_HOST="${ORIGIN_HOST%%/*}"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if ! command -v sudo >/dev/null 2>&1; then
    echo "Error: This script requires root privileges (sudo not found)." >&2
    exit 1
  fi
  SUDO="sudo"
fi

echo "==> Installing APT signing key from ${PAGES_URL}/archive-key.gpg..."
$SUDO install -d -m 0755 /etc/apt/keyrings
curl -fsSL "${PAGES_URL}/archive-key.gpg" \
  | $SUDO tee /etc/apt/keyrings/cosmic-punktfunk.gpg >/dev/null
$SUDO chmod 0644 /etc/apt/keyrings/cosmic-punktfunk.gpg

echo "==> Configuring /etc/apt/sources.list.d/cosmic-punktfunk.sources..."
$SUDO tee /etc/apt/sources.list.d/cosmic-punktfunk.sources >/dev/null <<EOF
Types: deb
URIs: ${PAGES_URL}/
Suites: stable
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/cosmic-punktfunk.gpg
EOF

echo "==> Configuring upstream punktfunk APT repository (${UPSTREAM_PUNKTFUNK_URL})..."
if [ -e /etc/apt/sources.list.d/punktfunk.list ]; then
  echo "    /etc/apt/sources.list.d/punktfunk.list already exists, leaving it as is."
else
  curl -fsSL "${UPSTREAM_PUNKTFUNK_URL}/repository.key" \
    | $SUDO tee /etc/apt/keyrings/punktfunk.asc >/dev/null
  $SUDO chmod 0644 /etc/apt/keyrings/punktfunk.asc
  $SUDO tee /etc/apt/sources.list.d/punktfunk-upstream.sources >/dev/null <<EOF
Types: deb
URIs: ${UPSTREAM_PUNKTFUNK_URL}
Suites: stable
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/punktfunk.asc
EOF
fi

echo "==> Setting APT pin priorities in /etc/apt/preferences.d/cosmic-punktfunk..."
echo "    ours: 1001 (cosmic-comp, punktfunk-host, punktfunk-seats) / upstream punktfunk: 500"
$SUDO tee /etc/apt/preferences.d/cosmic-punktfunk >/dev/null <<EOF
Package: cosmic-comp punktfunk-host punktfunk-seats
Pin: origin "${ORIGIN_HOST}"
Pin-Priority: 1001

Package: punktfunk-*
Pin: origin "${UPSTREAM_PUNKTFUNK_HOST}"
Pin-Priority: 500
EOF

echo "==> Updating APT package index..."
$SUDO apt-get update

if [ "$DO_INSTALL" -eq 1 ]; then
  echo "==> Installing ${PACKAGES[*]}..."
  $SUDO apt-get install -y "${PACKAGES[@]}"
  echo "==> Done! Log out and back into COSMIC for cosmic-comp changes to take effect."
else
  echo "==> Repository configured. Run 'sudo apt install ${PACKAGES[*]}' when ready."
fi
