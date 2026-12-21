#!/bin/bash
# Re-run the focused packaging tests and the modified documentation pairing check in WSL,
# recording each real exit code. The host TypeScript aggregate check runs inside the package
# build pipeline (`run-gates: PASS host aggregate check`), which is the record we keep.
set -uo pipefail
export PATH="$HOME/.local/share/dsh-for-linux-toolchain/node-v24.24.0-linux-x64/bin:$HOME/.local/share/dsh-for-linux-toolchain/npm-global/bin:$PATH"
cd "$HOME/dsh-for-linux-build/src"
log="${1:-$HOME/dsh-for-linux-build/final-checks.log}"
{
  echo '== focused packaging tests =='
  pnpm exec vitest run apps/desktop/tests/package-target.spec.ts apps/desktop/tests/installer-packaging.spec.ts apps/desktop/tests/package-target-stages.spec.ts
  echo "exit_code=$?"
  echo
  echo '== packaging README translation pairing =='
  pnpm run verify-translation-pairing apps/desktop/packaging/README.md
  echo "exit_code=$?"
} > "$log" 2>&1
cat "$log"
