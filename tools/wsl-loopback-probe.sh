#!/bin/bash
# Check whether this WSL's firewall allows a local HTTP server and client to talk over loopback.
set -euo pipefail
port="${1:-57132}"
python3 -m http.server "$port" --bind 127.0.0.1 >/tmp/dsh-loopback-probe.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
sleep 1
if curl --noproxy '*' -fsS --max-time 5 -o /dev/null "http://127.0.0.1:$port/"; then
  echo "loopback OK on port $port"
else
  echo "loopback BLOCKED on port $port"
  exit 1
fi
