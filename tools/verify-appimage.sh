#!/bin/bash
# Verify the structure and embedded metadata of a DSH AppImage without installing it.
# Usage: bash tools/verify-appimage.sh /path/to/deepseek-harness-*.AppImage
set -euo pipefail
app="${1:?usage: verify-appimage.sh /path/to/deepseek-harness-*.AppImage}"
app="$(readlink -f -- "$app")"
[ -f "$app" ] || { echo "not a file: $app" >&2; exit 2; }
work="$(mktemp -d "${TMPDIR:-/tmp}/dsh-appimage-verify.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
fail=0
pass() { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1" >&2; fail=1; }
maybe_bad() { if [ -n "${1:-}" ]; then bad "$2: $1"; fi; }

echo "== AppImage file =="
ls -l "$app"
sha256sum "$app"
file "$app" || true
magic="$(od -An -tx1 -N4 "$app" | tr -d ' \n')"
[ "$magic" = 7f454c46 ] && pass 'ELF executable header' || bad "unexpected ELF magic: $magic"
appimage_magic="$(od -An -tx1 -j8 -N3 "$app" | tr -d ' \n')"
[ "$appimage_magic" = 414902 ] && pass 'AppImage type 2 magic (AI\\x02)' || bad "unexpected AppImage magic: $appimage_magic"
[ -x "$app" ] && pass 'executable bit set' || bad 'AppImage is not executable (chmod +x it)'

echo
echo "== extract =="
cd "$work"
"$app" --appimage-extract > "$work/extract.log" 2>&1 || { cat "$work/extract.log" >&2; bad '--appimage-extract failed'; exit 1; }
root="$work/squashfs-root"
[ -d "$root" ] || { bad 'squashfs-root missing after extraction'; exit 1; }
pass 'extracted with the AppImage runtime'

echo
echo "== payload =="
[ -x "$root/AppRun" ] && pass 'AppRun executable' || bad 'AppRun missing or not executable'
[ -x "$root/deepseek-harness" ] && pass 'desktop executable (deepseek-harness)' || bad 'desktop executable missing'
for path in resources/app.asar resources/runtime/cli/bin/dsh resources/runtime/primary-runtime/dependencies/node/bin/node resources/runtime/primary-runtime/runtime.json; do
  [ -e "$root/$path" ] && pass "payload: $path" || bad "payload missing: $path"
done
[ "$(stat -c '%a' "$root/resources/runtime/cli/bin/dsh" 2>/dev/null || echo missing)" = 755 ] \
  && pass 'bundled CLI is executable (755)' || bad 'bundled CLI mode is not 755'
world_writable="$(find "$root" -type f -perm -0002 -print | head -20)"
maybe_bad "$world_writable" 'world-writable payload files'
[ -z "$world_writable" ] && pass 'no world-writable payload files'
apprun_has_probe=0
grep -q 'unshare' "$root/AppRun" && apprun_has_probe=1
[ "$apprun_has_probe" = 1 ] && pass 'AppRun keeps the user-namespace sandbox probe' || bad 'AppRun sandbox probe missing'
grep -q -- '--no-sandbox' "$root/AppRun" && pass 'AppRun keeps the --no-sandbox fallback' || bad 'AppRun sandbox fallback missing'

echo
echo "== embedded CLI =="
cli_home="$work/cli-home"
mkdir -p "$cli_home"
DSH_HOME="$cli_home" XDG_CONFIG_HOME="$cli_home/config" XDG_CACHE_HOME="$cli_home/cache" XDG_STATE_HOME="$cli_home/state" \
  "$root/resources/runtime/cli/bin/dsh" --version | tee "$work/cli-version.txt"
cli_version="$(cat "$work/cli-version.txt")"
[ "$cli_version" = '0.3.0-rc.4' ] && pass 'bundled CLI reports 0.3.0-rc.4' || bad "unexpected bundled CLI version: $cli_version"

echo
echo "== embedded desktop entry and icon =="
desktop="$root/deepseek-harness.desktop"
if [ -f "$desktop" ]; then
  cat "$desktop"
  grep -qx 'Name=DeepSeek Harness' "$desktop" && pass 'desktop Name' || bad 'desktop Name mismatch'
  grep -q '^Exec=.*AppRun.* %U$' "$desktop" && pass 'desktop Exec launches AppRun with %U' || bad 'desktop Exec unexpected'
  grep -qx 'StartupWMClass=deepseek-harness' "$desktop" && pass 'StartupWMClass=deepseek-harness' || bad 'StartupWMClass mismatch'
  grep -qx 'MimeType=x-scheme-handler/dsh;' "$desktop" && pass 'dsh:// URL scheme registered' || bad 'dsh:// scheme missing'
  grep -qx 'Categories=Development;' "$desktop" && pass 'desktop category Development' || bad 'desktop category unexpected'
  grep -qx 'Icon=deepseek-harness' "$desktop" && pass 'desktop Icon=deepseek-harness' || bad 'desktop Icon unexpected'
else bad 'deepseek-harness.desktop missing from AppDir'; fi
icon="$root/deepseek-harness.png"
if [ -e "$icon" ]; then
  icon_target="$(readlink -f -- "$icon")"
  case "$icon_target" in "$root"/*) icon_path="${icon_target#"$root"/}" ;; *) icon_path="$icon_target" ;; esac
  [ -s "$icon_target" ] && pass "embedded icon: ${icon#$root/} -> $icon_path" || bad 'embedded icon symlink is broken'
else bad 'embedded deepseek-harness.png icon missing'; fi

echo
echo "== file inventory =="
printf 'payload files: %s\n' "$(find "$root" -type f | wc -l)"
ls -lh "$root/AppRun" "$root/deepseek-harness" "$root/deepseek-harness.desktop" 2>/dev/null || true

echo
if [ "$fail" -eq 0 ]; then echo 'RESULT: all AppImage structural checks passed'; else echo 'RESULT: FAILED' >&2; fi
exit "$fail"
