#!/bin/bash
# Run a command in the WSL build copy with the user-local Node 24 + pnpm toolchain on PATH.
set -euo pipefail
export PATH="$HOME/.local/share/dsh-for-linux-toolchain/node-v24.24.0-linux-x64/bin:$HOME/.local/share/dsh-for-linux-toolchain/npm-global/bin:$PATH"
cd "${DSH_LINUX_SRC:-$HOME/dsh-for-linux-build/src}"
exec "$@"
