#!/bin/bash
# Fetch the pinned official DeepSeek Harness source and apply this repository's Linux packaging patch.
# Run from a normal Linux shell or from WSL when building on Windows.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM="$ROOT/upstream/deepseek-harness"
PATCH="$ROOT/dist/dsh-linux-packages.patch"
TAG="dsh-v0.3.0-rc.4"
REPOSITORY="https://github.com/deepseek-ai/deepseek-harness.git"

if [ -e "$UPSTREAM" ]; then
  if [ -d "$UPSTREAM/.git" ]; then
    echo "[dsh-linux] upstream checkout already exists at $UPSTREAM"
    echo "[dsh-linux] HEAD: $(git -C "$UPSTREAM" rev-parse --short HEAD)"
    exit 0
  fi
  echo "[dsh-linux] $UPSTREAM exists but is not a git checkout; move it away and retry" >&2
  exit 1
fi
if [ ! -f "$PATCH" ]; then
  echo "[dsh-linux] missing $PATCH" >&2
  exit 1
fi

mkdir -p "$ROOT/upstream"
git clone --branch "$TAG" --depth 1 "$REPOSITORY" "$UPSTREAM"
git -C "$UPSTREAM" switch -c feat/linux-packages
git -C "$UPSTREAM" apply --index "$PATCH"
git -C "$UPSTREAM" -c user.name='dsh-for-linux' -c user.email='dsh-for-linux@localhost' \
  commit -q -m 'feat(desktop): add Linux deb and AppImage packaging'
echo "[dsh-linux] prepared $UPSTREAM at $(git -C "$UPSTREAM" rev-parse --short HEAD)"
echo "[dsh-linux] next: bash tools/setup-build-env.sh && bash tools/sync-to-wsl.sh"
