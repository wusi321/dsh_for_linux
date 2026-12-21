#!/bin/bash
# Launch the installed desktop app on the current X display (use xvfb-run for a headless check),
# wait for its renderer through the Chrome DevTools Protocol, print the page state and save a PNG.
# Requires WORK_DIR (output directory), DSH_HOME/XDG_* pointing at an isolated test profile, and node.
set -euo pipefail
: "${WORK_DIR:?WORK_DIR must name an output directory}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CDP_SCRIPT="${CDP_SCRIPT:-$here/cdp-capture.mjs}"
APP_EXEC="${DSH_GUI_EXECUTABLE:-/usr/bin/deepseek-harness}"
extra_args=()
if [ -n "${DSH_GUI_EXTRA_ARGS:-}" ]; then
  read -r -a extra_args <<< "$DSH_GUI_EXTRA_ARGS"
fi
port="${DSH_CDP_PORT:-9333}"
app_pid=''
cleanup() {
  if [ -n "$app_pid" ]; then
    kill -TERM -- "-$app_pid" 2>/dev/null || true
    sleep 1
    kill -KILL -- "-$app_pid" 2>/dev/null || true
    wait "$app_pid" 2>/dev/null || true
  fi
}
trap cleanup EXIT

setsid "$APP_EXEC" "${extra_args[@]}" --remote-debugging-port="$port" --remote-allow-origins='*' \
  >"$WORK_DIR/gui.log" 2>&1 &
app_pid=$!
set +e
timeout 180s node "$CDP_SCRIPT" "$port" "$WORK_DIR/screenshot.png" >"$WORK_DIR/cdp.txt" 2>&1
rc=$?
set -e
cat "$WORK_DIR/cdp.txt"
if [ "$rc" -ne 0 ]; then
  echo "GUI smoke failed (rc=$rc); application log follows:" >&2
  tail -n 80 "$WORK_DIR/gui.log" >&2 || true
  exit "$rc"
fi
if ! kill -0 "$app_pid" 2>/dev/null; then
  echo 'GUI smoke failed: the desktop process exited during capture' >&2
  tail -n 80 "$WORK_DIR/gui.log" >&2 || true
  exit 1
fi
echo "GUI process is still running; application log (tail):"
tail -n 15 "$WORK_DIR/gui.log" || true
