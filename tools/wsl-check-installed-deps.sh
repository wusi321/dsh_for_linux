#!/bin/bash
# Report whether the Debian runtime dependency groups are already installed on this host.
set -u
for group in \
  'libgtk-3-0t64|libgtk-3-0' libnotify4 libnss3 libxss1 libxtst6 xdg-utils \
  'libatspi2.0-0t64|libatspi2.0-0' libuuid1 libsecret-1-0 libgbm1 \
  'libasound2t64|libasound2' 'libcups2t64|libcups2'; do
  found=''
  IFS='|' read -ra alternatives <<< "$group"
  for p in "${alternatives[@]}"; do
    if dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed'; then found="$p"; break; fi
  done
  if [ -n "$found" ]; then echo "INSTALLED  $group  -> $found"; else echo "MISSING    $group"; fi
done
