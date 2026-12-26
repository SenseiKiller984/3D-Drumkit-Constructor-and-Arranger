#!/usr/bin/env bash
# Render the app to a PNG: [RES=1600x900] tools/shot.sh out.png [--kit="Rock 5-piece"] [--view=front|drummer|side|top] [--stage|--outdoor] [--day] [--build=decks] [--canopy] [--wings] [--hoist] [--walls|--walls=tips] [--tips] [--room] [--mics] [--micup|--micup=basics] [--select=<type>] [--drummer] [--reach] [--parts] [--measure=x1,y1,z1,x2,y2,z2] [--detail=high] [--effects=all|none|a,b]
# --tips, --room and --mics open the Tips, Room and Mics pages; --micup
# presses Mic up the kit at the start (--micup=basics: its basics choice).
# Or the four touch layouts, the whole window each, with the Parts tab open
# and the snare selected: tools/shot.sh --touch-layouts [more app args]
#   build/shots/touch-phone-upright.png     412x915, phone layout
#   build/shots/touch-phone-sideways.png    915x412, phone layout
#   build/shots/touch-tablet-upright.png    800x1280, phone layout
#   build/shots/touch-tablet-sideways.png   1280x800, tablet layout
# Fails unless the app saves each picture and then quits by itself within SHOT_TIMEOUT seconds (default 300).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

# shoot <WxH> <out.png> <--screenshot|--screenshot-ui> [app args...]
shoot() {
  local res="$1" out="$2" flag="$3"
  shift 3
  local log status
  mkdir -p "$(dirname "$out")"
  log="$(mktemp)"
  timeout "${SHOT_TIMEOUT:-300}" xvfb-run -a -s "-screen 0 ${res}x24" "$GODOT" --path . --audio-driver Dummy --resolution "$res" -- "$flag=$(realpath -m "$out")" "$@" >"$log" 2>&1
  status=$?
  grep -vE "ALSA|^$" "$log" | grep -E "screenshot saved|ERROR|SCRIPT" || true
  rm -f "$log"
  if [ $status -ne 0 ]; then echo "shot failed: the app exited with $status (124 = did not quit in time)"; return 1; fi
  test -s "$out"
}

if [ "${1:-}" = "--touch-layouts" ]; then
  shift
  failed=0
  for spec in phone-upright:412x915 phone-sideways:915x412 tablet-upright:800x1280 tablet-sideways:1280x800; do
    shoot "${spec#*:}" "build/shots/touch-${spec%%:*}.png" --screenshot-ui --touch --ui-scale=1 --tab=parts --select=snare_drum "$@" || failed=1
  done
  exit $failed
fi

out="$1"; shift
shoot "${RES:-1600x900}" "$out" --screenshot "$@"
