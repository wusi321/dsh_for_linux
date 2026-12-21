#!/bin/bash
# WSL helper: run the installed-package smoke with the Node 24 toolchain on PATH and keep evidence.
set -euo pipefail
export PATH="$HOME/.local/share/dsh-for-linux-toolchain/node-v24.24.0-linux-x64/bin:$HOME/.local/share/dsh-for-linux-toolchain/npm-global/bin:$PATH"
export DSH_DEB_TEST_DIR="${DSH_DEB_TEST_DIR:-$HOME/dsh-for-linux-build/deb-test-output}"
rm -rf -- "$DSH_DEB_TEST_DIR"
mkdir -p "$DSH_DEB_TEST_DIR"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export CDP_SCRIPT="$here/cdp-capture.mjs"
bash "$here/smoke-installed-deb.sh" 2>&1 | tee "$DSH_DEB_TEST_DIR/smoke.txt"
