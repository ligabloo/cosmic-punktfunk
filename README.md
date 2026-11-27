# cosmic-punktfunk

Automated patch & `.deb` build monorepo tracking:
1. **`packages/cosmic-comp`** (`pop-os/cosmic-comp`) — adds software-paced offscreen GPU virtual displays, automatic headless fallback, `com.system76.CosmicComp.VirtualOutput` D-Bus API (including direct EIS input + DPMS + focus), and `/usr/bin/cosmic-virtual-output`.
2. **`packages/punktfunk`** (`punktfunk/punktfunk`) — adds first-class COSMIC desktop support (`Compositor::Cosmic`), driving `cosmic-comp`'s virtual display D-Bus API, zero-copy `ext-image-copy-capture-v1`, `zwlr_output_manager_v1`, and zero-prompt `libei` input.

## How It Works

1. Each package has its own `packages/<pkg>/upstream.env` pinning `UPSTREAM_VERSION`.
2. **`renovate.json`** watches all `packages/*/upstream.env` files against upstream git tags (`epoch-*` for `cosmic-comp`, `v*` for `punktfunk`) and opens independent PRs.
3. Per-package GitHub Actions test workflows (`cosmic-comp-test.yml`, `punktfunk-test.yml`) clone upstream, apply `packages/<pkg>/patches/*.patch`, compile, and run tests.
4. Green Renovate PRs auto-merge into `main`, triggering per-package release workflows (`cosmic-comp-release.yml`, `punktfunk-release.yml`) to build `.deb` packages and publish to GitHub Releases.

## One-Time GitHub Setup

1. Create a GitHub repository and push this repo to `main`.
2. Install the [Renovate GitHub App](https://github.com/apps/renovate) on the repository.
3. In **Settings → General**, enable **Allow auto-merge**.
4. In **Settings → Rules → Rulesets** (on `main`), require `verify-cosmic-comp` and `verify-punktfunk` status checks (or configure path-conditional required checks).
5. Enable the **GitHub Pages APT Repository**:
   - In **Settings → Pages**, set **Source** to **GitHub Actions**.
   - Generate a signing key locally and add it as `APT_GPG_PRIVATE_KEY` in **Settings → Secrets and variables → Actions**:
     ```bash
     gpg --quick-generate-key "cosmic-punktfunk APT Repo <apt@local>" rsa4096 sign 0
     gpg --armor --export-secret-keys "cosmic-punktfunk APT Repo"
     ```
     *(If you set a passphrase on the key, also add `APT_GPG_PASSPHRASE` as an Actions secret; otherwise leave it unset.)*

## Installing via APT (Recommended)

Once the `Publish APT Repository (GitHub Pages)` workflow has run, you can set up the repo (with `Pin-Priority: 1001` so patched `cosmic-comp` takes precedence over stock Pop!_OS packages) and install both packages in one step:

```bash
# Hosted one-liner (once Pages is deployed):
curl -fsSL https://ligabloo.github.io/cosmic-punktfunk/install.sh | bash

# Or directly from main (raw GitHub):
curl -fsSL https://raw.githubusercontent.com/ligabloo/cosmic-punktfunk/main/scripts/install.sh | bash -s -- --url https://ligabloo.github.io/cosmic-punktfunk

# Or locally from a clone of this repo:
./scripts/install.sh
# (Also supports --url <URL>, --cosmic-only, --punktfunk-only, --no-install)
```

## Local Patch Workflow

```bash
# Clone upstream and apply patches for a package
./scripts/apply-patches.sh cosmic-comp
./scripts/apply-patches.sh punktfunk

# Make commits inside packages/<pkg>/src, then re-export patches
./scripts/export-patches.sh cosmic-comp
./scripts/export-patches.sh punktfunk

# Build .deb locally (or inside a Podman container)
./packages/cosmic-comp/scripts/build-deb.sh
./packages/punktfunk/scripts/build-deb.sh
```

## Using Virtual Displays on COSMIC

### With Punktfunk
Install both `.deb` packages (`cosmic-comp` and `punktfunk-host`), log back into COSMIC, and Punktfunk will auto-detect `cosmic-comp` (`PUNKTFUNK_COMPOSITOR=cosmic`), dynamically create `PF-*` virtual displays matching each client's resolution & refresh rate, capture via zero-copy `ext-image-copy-capture-v1`, and inject input via `libei`.

### Standalone CLI / Headless Mode
```bash
cosmic-virtual-output add 1920x1080@60
cosmic-virtual-output add --name VIRTUAL-TABLET 2560x1600@120
cosmic-virtual-output list
cosmic-virtual-output remove VIRTUAL-TABLET
```
* **Automatic headless fallback:** Starting `cosmic-comp` with 0 physical monitors automatically spawns a `1920x1080@60Hz` `VIRTUAL-1` output.
* **Static startup displays:** Set `COSMIC_VIRTUAL_OUTPUTS="1920x1080@60,VIRTUAL-TABLET:2560x1600@120"`.
