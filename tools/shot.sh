#!/usr/bin/env bash
# Render the app to a PNG: [RES=1600x900] tools/shot.sh out.png [--kit="Rock 5-piece"] [--view=front|drummer|side|top] [--stage] [--select=<type>] [--drummer] [--reach] [--parts] [--measure=x1,y1,z1,x2,y2,z2] [--detail=high] [--effects=all|none|a,b]
# Fails unless the app saves the picture and then quits by itself within SHOT_TIMEOUT seconds (default 300).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
RES="${RES:-1600x900}"
out="$1"; shift
mkdir -p "$(dirname "$out")"
log="$(mktemp)"
timeout "${SHOT_TIMEOUT:-300}" xvfb-run -a -s "-screen 0 ${RES}x24" "$GODOT" --path . --audio-driver Dummy --resolution "$RES" -- --screenshot="$(realpath -m "$out")" "$@" >"$log" 2>&1
status=$?
grep -vE "ALSA|^$" "$log" | grep -E "screenshot saved|ERROR|SCRIPT" || true
rm -f "$log"
if [ $status -ne 0 ]; then echo "shot failed: the app exited with $status (124 = did not quit in time)"; exit 1; fi
test -s "$out"
