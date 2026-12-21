#!/bin/bash
# Install the frozen workspace dependencies inside the WSL ext4 build copy.
set -euo pipefail
export PATH="$HOME/.local/share/dsh-for-linux-toolchain/node-v24.24.0-linux-x64/bin:$HOME/.local/share/dsh-for-linux-toolchain/npm-global/bin:$PATH"
cd "$HOME/dsh-for-linux-build/src"
export PNPM_HOME="$HOME/.local/share/dsh-for-linux-toolchain/pnpm-home"
export PNPM_STORE_DIR="${DSH_LINUX_PNPM_STORE:-$HOME/.cache/dsh-for-linux/pnpm-store}"
mkdir -p "$PNPM_HOME" "$PNPM_STORE_DIR"
echo "[dsh-deb] node=$(node --version) pnpm=$(pnpm --version) cwd=$(pwd)"
pnpm install --frozen-lockfile --store-dir "$PNPM_STORE_DIR"
