#!/usr/bin/env bash
# Render the app to a PNG: [RES=1600x900] tools/shot.sh out.png [--kit="Rock 5-piece"] [--view=front|drummer|side|top] [--stage] [--select=<type>] [--drummer] [--reach] [--parts] [--measure=x1,y1,z1,x2,y2,z2]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
RES="${RES:-1600x900}"
out="$1"; shift
mkdir -p "$(dirname "$out")"
timeout 300 xvfb-run -a -s "-screen 0 ${RES}x24" "$GODOT" --path . --audio-driver Dummy --resolution "$RES" -- --screenshot="$(realpath -m "$out")" "$@" 2>&1 \
  | grep -vE "ALSA|^$" | grep -E "screenshot saved|ERROR|SCRIPT" || true
test -s "$out"
