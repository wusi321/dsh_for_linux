#!/bin/bash
# Smoke-test a built AppImage without installing it. Runs the bundled CLI from an extracted copy
# and opens the real GUI as a regular user under Xvfb with an isolated DSH profile.
# Usage: bash tools/smoke-appimage.sh /path/to/deepseek-harness-*.AppImage
set -euo pipefail
APPIMAGE="${1:?usage: smoke-appimage.sh <path/to/AppImage>}"
APPIMAGE="$(readlink -f -- "$APPIMAGE")"
[ -f "$APPIMAGE" ] || { echo "not a file: $APPIMAGE" >&2; exit 2; }
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${DSH_APPIMAGE_TEST_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/dsh-appimage-test.XXXXXX")}"
rm -rf -- "$WORK_DIR"
mkdir -p "$WORK_DIR"
export DSH_HOME="$WORK_DIR/dsh-home"
export XDG_CONFIG_HOME="$WORK_DIR/config"
export XDG_CACHE_HOME="$WORK_DIR/cache"
export XDG_STATE_HOME="$WORK_DIR/state"
export WORK_DIR
# Minimal WSL images lack XDG user directories; give the isolated profile a Documents directory.
mkdir -p "$XDG_CONFIG_HOME" "$WORK_DIR/Documents"
printf 'XDG_DOCUMENTS_DIR="%s"\n' "$WORK_DIR/Documents" > "$XDG_CONFIG_HOME/user-dirs.dirs"

echo "== AppImage file =="
ls -l "$APPIMAGE"
sha256sum "$APPIMAGE" | tee "$WORK_DIR/sha256.txt"

echo "== embedded runtime (extracted) =="
mkdir -p "$WORK_DIR/extract"
(
  cd "$WORK_DIR/extract"
  "$APPIMAGE" --appimage-extract > "$WORK_DIR/extract.log" 2>&1
)
root="$WORK_DIR/extract/squashfs-root"
CLI="$root/resources/runtime/cli/bin/dsh"
[ -x "$CLI" ] || { echo "bundled CLI not found at $CLI" >&2; exit 1; }
"$CLI" --version | tee "$WORK_DIR/cli-version.txt"
"$CLI" --help > "$WORK_DIR/cli-help.txt"
sed -n '1,18p' "$WORK_DIR/cli-help.txt"
echo "== embedded desktop entry =="
desktop-file-validate "$root/deepseek-harness.desktop"
grep -E '^(Name|Exec|Icon|StartupWMClass|MimeType|Categories)=' "$root/deepseek-harness.desktop"

echo "== desktop window under Xvfb (isolated profile) =="
xvfb-run -a -s '-screen 0 1440x1000x24' \
  env DSH_GUI_EXECUTABLE="$APPIMAGE" DSH_GUI_EXTRA_ARGS='--appimage-extract-and-run' \
  bash "$here/gui-smoke.sh"

echo "== output =="
echo "$WORK_DIR"
ls -lah "$WORK_DIR/screenshot.png" "$WORK_DIR/cdp.txt" "$WORK_DIR/gui.log"
