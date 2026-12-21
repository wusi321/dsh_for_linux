#!/bin/bash
# Verify an installed deepseek-harness .deb as a regular desktop user.
# Run after installing the package. Output stays in DSH_DEB_TEST_DIR (default: a new temp dir),
# and the DSH profile / Electron data are redirected there so the real user data is untouched.
set -euo pipefail
WORK_DIR="${DSH_DEB_TEST_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/dsh-deb-test.XXXXXX")}"
mkdir -p "$WORK_DIR"
export DSH_HOME="$WORK_DIR/dsh-home"
export XDG_CONFIG_HOME="$WORK_DIR/config"
export XDG_CACHE_HOME="$WORK_DIR/cache"
export XDG_STATE_HOME="$WORK_DIR/state"
export WORK_DIR
# Minimal WSL images have no XDG user-dirs config, so xdg-user-dir DOCUMENTS returns $HOME and
# DSH correctly declines to create its first-use workspace there. Simulate a normal desktop's
# Documents directory inside the isolated profile so the GUI smoke follows the first-run path.
mkdir -p "$XDG_CONFIG_HOME" "$WORK_DIR/Documents"
printf 'XDG_DOCUMENTS_DIR="%s"\n' "$WORK_DIR/Documents" > "$XDG_CONFIG_HOME/user-dirs.dirs"

echo "== installed package =="
dpkg-query -W -f='${Package} ${Version} ${Architecture} ${Status}\n' deepseek-harness

echo "== installed launchers =="
ls -l /usr/bin/dsh /usr/bin/deepseek-harness
readlink -f /usr/bin/deepseek-harness
ls -l "$(readlink -f /usr/bin/deepseek-harness)"

echo "== desktop entry =="
desktop-file-validate /usr/share/applications/deepseek-harness.desktop
echo 'desktop-file-validate: OK'
grep -E '^(Name|Exec|Icon|StartupWMClass|MimeType|Categories)=' /usr/share/applications/deepseek-harness.desktop

echo "== bundled CLI =="
/usr/bin/dsh --version | tee "$WORK_DIR/dsh-version.txt"
/usr/bin/dsh --help > "$WORK_DIR/dsh-help.txt"
sed -n '1,18p' "$WORK_DIR/dsh-help.txt"

echo "== desktop window under Xvfb (isolated profile) =="
xvfb-run -a -s '-screen 0 1440x1000x24' bash "$(dirname "$0")/gui-smoke.sh"

echo "== output =="
echo "$WORK_DIR"
ls -lah "$WORK_DIR/screenshot.png" "$WORK_DIR/cdp.txt" "$WORK_DIR/gui.log" 2>/dev/null || true
