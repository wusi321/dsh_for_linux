#!/bin/bash
# Fast incremental sync for the iteration loop: stage changes in the Windows git checkout,
# then run this. It copies the git index to the ext4 build copy, asks that copy which paths
# changed (git over /mnt/d is very slow), and copies only those files.
# Use sync-to-wsl.sh for a full refresh (deletions, entire .git) before a release build.
set -euo pipefail

DEST="${1:-$HOME/dsh-for-linux-build/src}"
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$(cd "$TOOLS/.." && pwd)/upstream/deepseek-harness"

rsync -lt --no-perms "$SOURCE/.git/index" "$DEST/.git/index"
cd "$DEST"
git diff --cached --name-only -z HEAD | rsync -rlt --no-perms --from0 --files-from=- "$SOURCE"/ "$DEST"/
python3 "$TOOLS/fix-source-modes.py" "$DEST"
echo "[dsh-deb] changed files:"
git diff --cached --name-only HEAD
echo "[dsh-deb] incremental sync complete"
