#!/bin/bash
# Verify the contents and Debian metadata of the DSH .deb without installing it.
# Usage: bash verify-deb.sh /path/to/deepseek-harness-*.deb
set -euo pipefail
deb="${1:?usage: verify-deb.sh /path/to/deepseek-harness-*.deb}"
deb=$(readlink -f -- "$deb")
[ -f "$deb" ] || { echo "not a file: $deb" >&2; exit 2; }
work=$(mktemp -d "${TMPDIR:-/tmp}/dsh-deb-verify.XXXXXX")
trap 'rm -rf "$work"' EXIT
root="$work/root"
mkdir -p "$root"
dpkg-deb -x "$deb" "$root"
dpkg-deb -e "$deb" "$root/DEBIAN"
fail=0
pass() { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1" >&2; fail=1; }
field() { dpkg-deb -f "$deb" "$1"; }

echo "== package metadata =="
for name in Package Version Architecture Maintainer Section Priority Homepage Depends Recommends; do
  printf '%-13s %s\n' "$name" "$(field "$name")"
done
[ "$(field Package)" = deepseek-harness ] && pass 'Package=deepseek-harness' || bad 'unexpected Package'
[ "$(field Architecture)" = amd64 ] && pass 'Architecture=amd64' || bad 'unexpected Architecture'
[ "$(field Homepage)" = 'https://deepseek.com/harness' ] && pass 'Homepage set' || bad 'unexpected Homepage'
[ "$(field Section)" = devel ] && pass 'Section=devel' || bad 'unexpected Section'
depends=$(dpkg-deb -f "$deb" Depends)
for dep in 'libgtk-3-0t64 | libgtk-3-0' 'libatspi2.0-0t64 | libatspi2.0-0' 'libasound2t64 | libasound2' 'libgbm1' 'libnotify4' 'libnss3' 'xdg-utils'; do
  case "$depends" in *"$dep"*) pass "Depends contains: $dep" ;; *) bad "Depends missing: $dep" ;; esac
done
if [ -n "$(field Recommends)" ]; then bad "unexpected Recommends: $(field Recommends)"; else pass 'no stale appindicator Recommends'; fi

echo
echo "== payload =="
app=$(find "$root/opt" -mindepth 1 -maxdepth 1 -type d | head -1)
[ -n "$app" ] || { bad 'no /opt application directory'; app=/nonexistent; }
[ -x "$app/deepseek-harness" ] && pass "desktop executable: $app/deepseek-harness" || bad 'desktop executable missing'
for path in resources/app.asar resources/runtime/cli/bin/dsh resources/runtime/primary-runtime/dependencies/node/bin/node resources/apparmor-profile resources/runtime/primary-runtime/runtime.json; do
  [ -e "$app/$path" ] && pass "payload: $path" || bad "payload missing: $path"
done
wrapper="$root/usr/bin/dsh"
if [ -f "$wrapper" ]; then
  mode=$(stat -c '%a' "$wrapper")
  [ "$mode" = 755 ] && pass '/usr/bin/dsh mode 755' || bad "/usr/bin/dsh mode $mode"
  grep -q '/usr/bin/deepseek-harness' "$wrapper" && grep -q 'resources/runtime/cli/bin/dsh' "$wrapper" \
    && pass '/usr/bin/dsh reuses the bundled CLI' || bad '/usr/bin/dsh wrapper content is unexpected'
else bad '/usr/bin/dsh missing from package payload'; fi
world_writable=$(find "$root" -path "$root/DEBIAN" -prune -o -type f -perm -0002 -print)
if [ -n "$world_writable" ]; then bad "world-writable payload files: $world_writable"; else pass 'no world-writable payload files'; fi
sandbox_mode=$(stat -c '%a' "$app/chrome-sandbox" 2>/dev/null || echo absent)
echo "INFO  chrome-sandbox mode in archive: $sandbox_mode (postinst sets 4755 only when user namespaces fail)"

echo
echo "== desktop integration =="
desktop="$root/usr/share/applications/deepseek-harness.desktop"
if [ -f "$desktop" ]; then
  cat "$desktop"
  grep -qx 'Name=DeepSeek Harness' "$desktop" && pass 'desktop Name' || bad 'desktop Name mismatch'
  grep -q '^Exec="/opt/DeepSeek Harness/deepseek-harness" %U$' "$desktop" && pass 'desktop Exec uses product launcher' || bad 'desktop Exec unexpected'
  grep -qx 'StartupWMClass=deepseek-harness' "$desktop" && pass 'desktop StartupWMClass matches desktopName' || bad 'StartupWMClass mismatch'
  grep -qx 'MimeType=x-scheme-handler/dsh;' "$desktop" && pass 'dsh:// URL scheme registration' || bad 'dsh:// scheme missing'
  grep -qx 'Categories=Development;' "$desktop" && pass 'desktop category' || bad 'desktop category unexpected'
else bad 'desktop file missing'; fi
icons=$(find "$root/usr/share/icons" -type f -name 'deepseek-harness.png' 2>/dev/null | wc -l)
[ "$icons" -ge 1 ] && pass "$icons installed icon file(s)" || bad 'no application icon installed'

echo
echo "== maintainer scripts =="
for script in postinst postrm; do [ -f "$root/DEBIAN/$script" ] && pass "DEBIAN/$script present" || bad "DEBIAN/$script missing"; done
grep -q 'chrome-sandbox' "$root/DEBIAN/postinst" && pass 'postinst configures the Chromium sandbox' || bad 'postinst sandbox fallback missing'
grep -q 'apparmor' "$root/DEBIAN/postinst" && pass 'postinst installs the AppArmor profile when supported' || bad 'postinst AppArmor handling missing'
grep -q 'update-desktop-database' "$root/DEBIAN/postinst" && pass 'postinst refreshes the desktop database' || bad 'desktop database refresh missing'
grep -q '/usr/bin/dsh' "$root/DEBIAN/postrm" && bad 'postrm still tries to remove the now package-owned /usr/bin/dsh' || pass 'postrm leaves package-owned /usr/bin/dsh to dpkg'

echo
echo "== file inventory =="
printf 'payload files: %s\n' "$(find "$root" -path "$root/DEBIAN" -prune -o -type f -print | wc -l)"
dpkg-deb -c "$deb" | grep -E '(/usr/bin/dsh$|/deepseek-harness$|\.desktop$|chrome-sandbox$|apparmor-profile$)' || true
if [ -f "$root/DEBIAN/md5sums" ]; then pass "md5sums present ($(wc -l < "$root/DEBIAN/md5sums") entries)"; else bad 'md5sums absent'; fi

echo
if [ "$fail" -eq 0 ]; then echo 'RESULT: all structural checks passed'; else echo 'RESULT: FAILED' >&2; fi
exit "$fail"
