#!/usr/bin/env bash
# Render the app to a PNG: tools/shot.sh out.png [--kit="Rock 5-piece"] [--view=front|drummer|side|top] [--stage]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
out="$1"; shift
mkdir -p "$(dirname "$out")"
timeout 300 xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" --path . --audio-driver Dummy --resolution 1600x900 -- --screenshot="$(realpath -m "$out")" "$@" 2>&1 \
  | grep -vE "ALSA|^$" | grep -E "screenshot saved|ERROR|SCRIPT" || true
test -s "$out"
