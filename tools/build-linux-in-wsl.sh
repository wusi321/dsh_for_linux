#!/bin/bash
# Build a local unsigned Linux package inside the WSL ext4 checkout.
# Usage (inside WSL): bash tools/build-linux-in-wsl.sh {appimage|deb} [extra pnpm args...]
set -euo pipefail
format="${1:-}"
case "$format" in
  appimage|deb) ;;
  *) echo "usage: $0 {appimage|deb} [extra pnpm args...]" >&2; exit 2 ;;
esac
shift

export PATH="$HOME/.local/share/dsh-for-linux-toolchain/node-v24.24.0-linux-x64/bin:$HOME/.local/share/dsh-for-linux-toolchain/npm-global/bin:$PATH"
SRC="${DSH_LINUX_SRC:-$HOME/dsh-for-linux-build/src}"
cd "$SRC"
export DSH_DESKTOP_PACKAGE_CACHE_DIR="${DSH_LINUX_CACHE_DIR:-$HOME/.cache/dsh-for-linux/package-cache}"
export ELECTRON_BUILDER_CACHE="$DSH_DESKTOP_PACKAGE_CACHE_DIR/electron-builder"
export PNPM_CONFIG_STORE_DIR="$HOME/.cache/dsh-for-linux/pnpm-store"
export DSH_TELEMETRY_DISABLED=1
export NO_COLOR=1
mkdir -p "$DSH_DESKTOP_PACKAGE_CACHE_DIR" "$ELECTRON_BUILDER_CACHE"
LOG="${DSH_LINUX_BUILD_LOG:-$HOME/dsh-for-linux-build/${format}-build.log}"
echo "[dsh-linux] format=$format node=$(node --version) pnpm=$(pnpm --version) commit=$(git rev-parse --short HEAD)"
echo "[dsh-linux] cache=$DSH_DESKTOP_PACKAGE_CACHE_DIR"
echo "[dsh-linux] log=$LOG"
pnpm run "package:desktop:linux:x64:${format}" "$@" 2>&1 | tee "$LOG"
