#!/bin/bash
# Copy the Windows-side DSH Linux source checkout into a native ext4 directory for fast, reliable builds.
# Usage (inside WSL): bash tools/sync-to-wsl.sh [destination]
set -euo pipefail

DEST="${1:-$HOME/dsh-for-linux-build/src}"
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$(cd "$TOOLS/.." && pwd)/upstream/deepseek-harness"
if [ ! -d "$SOURCE" ]; then
  echo "[dsh-deb] cannot locate $SOURCE" >&2
  exit 1
fi
mkdir -p "$DEST"
echo "[dsh-deb] syncing $SOURCE -> $DEST"
# drvfs makes every Windows file appear as 0777. Never propagate those modes: keep the modes
# already present in the ext4 build copy and restore them from the git index below.
rsync -rlt --delete --no-perms \
  --exclude node_modules \
  --exclude .desktop-build \
  --exclude .git \
  "$SOURCE"/ "$DEST"/
# The upstream build reads its commit with git; keep the shallow .git directory in sync too.
if [ -d "$SOURCE/.git" ]; then
  rsync -rlt --delete --no-perms "$SOURCE/.git/" "$DEST/.git/"
fi
python3 "$TOOLS/fix-source-modes.py" "$DEST"
echo "[dsh-deb] synced"
