#!/bin/bash
# Prepare a user-local Node.js 24 + pnpm toolchain for building the DSH .deb on Debian/Ubuntu.
# No sudo is required; everything is installed below $HOME/.local/share/dsh-for-linux-toolchain.
set -euo pipefail

NODE_VERSION="${NODE_VERSION:-24.24.0}"
PNPM_VERSION="${PNPM_VERSION:-11.28.5}"
TOOLCHAIN_ROOT="${DSH_LINUX_TOOLCHAIN_ROOT:-$HOME/.local/share/dsh-for-linux-toolchain}"
NODE_DIR="$TOOLCHAIN_ROOT/node-v$NODE_VERSION-linux-x64"
NPM_PREFIX="$TOOLCHAIN_ROOT/npm-global"

mkdir -p "$TOOLCHAIN_ROOT" "$NPM_PREFIX"

if [ ! -x "$NODE_DIR/bin/node" ]; then
  archive="$TOOLCHAIN_ROOT/node-v$NODE_VERSION-linux-x64.tar.xz"
  sums="$TOOLCHAIN_ROOT/SHASUMS256-$NODE_VERSION.txt"
  echo "[dsh-deb] downloading Node.js v$NODE_VERSION"
  curl -fsSL --retry 3 -o "$archive" "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz"
  curl -fsSL --retry 3 -o "$sums" "https://nodejs.org/dist/v$NODE_VERSION/SHASUMS256.txt"
  (cd "$TOOLCHAIN_ROOT" && grep "  node-v$NODE_VERSION-linux-x64.tar.xz\$" "$sums" | sha256sum -c -)
  tar -xJf "$archive" -C "$TOOLCHAIN_ROOT"
  rm -f "$archive" "$sums"
fi

export PATH="$NODE_DIR/bin:$NPM_PREFIX/bin:$PATH"
echo "[dsh-deb] node $(node --version) at $(command -v node)"
if [ ! -x "$NPM_PREFIX/bin/pnpm" ]; then
  echo "[dsh-deb] installing pnpm@$PNPM_VERSION"
  npm install --global --prefix "$NPM_PREFIX" "pnpm@$PNPM_VERSION" --no-fund --no-audit
fi
echo "[dsh-deb] pnpm $(pnpm --version) at $(command -v pnpm)"
echo "[dsh-deb] add this to your build shell:"
echo "  export PATH=\"$NODE_DIR/bin:$NPM_PREFIX/bin:\$PATH\""
