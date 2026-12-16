#!/usr/bin/env bash
# Start the real app under Xvfb, drive it through SmokeRunner, expect "SMOKE OK".
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
# A guard against a hung app, not a speed check: the run takes about two
# minutes on a desktop but 3-5 minutes on GitHub's runners, whose software
# renderer is slower and varies from run to run.
limit="${SMOKE_TIMEOUT:-600}"
log="$(mktemp)"
timeout "$limit" xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" --path . --audio-driver Dummy --resolution 1600x900 -- --smoke >"$log" 2>&1
status=$?
grep -vE "ALSA|^$" "$log" | grep -E "SMOKE|ERROR|SCRIPT" || true
# A script error aborts the section it happens in without failing a check.
if [ $status -ne 0 ] || ! grep -q "SMOKE OK" "$log" || grep -q "SCRIPT ERROR" "$log"; then
  [ $status -eq 124 ] && echo "smoke timed out after ${limit}s"
  echo "smoke failed (exit $status)"; tail -20 "$log"; rm -f "$log"; exit 1
fi
rm -f "$log"
