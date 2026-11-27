#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PKG="${1:-all}"
ENGINE="${CONTAINER_ENGINE:-podman}"

run_cosmic_comp() {
  echo "==> Building cosmic-comp test container (ubuntu:26.04)..."
  "$ENGINE" build -t cosmic-punktfunk-cosmic-comp:latest -f ci/cosmic-comp.Containerfile ci/

  echo "==> Compiling & testing cosmic-comp inside container..."
  "$ENGINE" run --rm \
    -v "$ROOT_DIR:/workspace" \
    -v cosmic-punktfunk-cargo:/usr/local/cargo/registry \
    -v cosmic-punktfunk-cargo-git:/usr/local/cargo/git \
    -v cosmic-comp-target:/target \
    -e CARGO_TARGET_DIR=/target \
    cosmic-punktfunk-cosmic-comp:latest \
    bash -lc 'cd /workspace/packages/cosmic-comp/src && cargo check --all-targets --locked && cargo test --lib --locked'
}

run_punktfunk() {
  echo "==> Building punktfunk test container (ubuntu:26.04)..."
  "$ENGINE" build -t cosmic-punktfunk-punktfunk:latest -f ci/punktfunk.Containerfile ci/

  echo "==> Compiling & testing punktfunk inside container..."
  "$ENGINE" run --rm \
    -v "$ROOT_DIR:/workspace" \
    -v cosmic-punktfunk-cargo:/usr/local/cargo/registry \
    -v cosmic-punktfunk-cargo-git:/usr/local/cargo/git \
    -v punktfunk-target:/target \
    -e CARGO_TARGET_DIR=/target \
    cosmic-punktfunk-punktfunk:latest \
    bash -lc 'cd /workspace/packages/punktfunk/src && cargo test --locked -p punktfunk-core -p pf-vdisplay -p pf-inject && cargo check --locked --features punktfunk-host/nvenc,punktfunk-host/vulkan-encode -p punktfunk-host -p punktfunk-encode-worker'
}

case "$PKG" in
  cosmic-comp) run_cosmic_comp ;;
  punktfunk)   run_punktfunk ;;
  all)
    run_cosmic_comp
    run_punktfunk
    ;;
  *)
    echo "Usage: $0 [cosmic-comp|punktfunk|all]" >&2
    exit 1
    ;;
esac
