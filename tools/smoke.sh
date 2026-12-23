#!/usr/bin/env bash
# Start the real app under Xvfb and drive it: once on the desktop
# (SmokeRunner), again briefly with the walls on, then in touch mode
# (TouchSmoke) as a phone held upright and sideways, a tablet held upright
# (phone layout) and a tablet held sideways.
# Prints "SMOKE OK" only when all six runs pass.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
# A guard against a hung app, not a speed check: the desktop run takes about
# two minutes on a desktop but 3-5 minutes on GitHub's runners, whose software
# renderer is slower and varies from run to run.
limit="${SMOKE_TIMEOUT:-600}"
failed=0

# run <label> <window WxH> <Xvfb screen WxH> <app args after --smoke...>
run() {
  local label="$1" res="$2" screen="$3"
  shift 3
  local log status
  log="$(mktemp)"
  echo "== $label"
  timeout "$limit" xvfb-run -a -s "-screen 0 ${screen}x24" "$GODOT" --path . --audio-driver Dummy --resolution "$res" -- --smoke "$@" >"$log" 2>&1
  status=$?
  grep -vE "ALSA|^$" "$log" | grep -E "SMOKE|ERROR|SCRIPT" | grep -v "^SMOKE OK$" || true
  # A script error aborts the section it happens in without failing a check.
  if [ $status -ne 0 ] || ! grep -q "SMOKE OK" "$log" || grep -q "SCRIPT ERROR" "$log"; then
    [ $status -eq 124 ] && echo "smoke timed out after ${limit}s"
    echo "smoke failed: $label (exit $status)"; tail -20 "$log"
    failed=1
  else
    echo "passed: $label"
  fi
  rm -f "$log"
}

run "desktop 1600x900" 1600x900 1600x900
# A start with the walls on: only the Room catalog's check.
run "desktop walls on" 1600x900 1600x900 --walls
# The screen is square so the touch runs can turn the window round.
for spec in 412x915:phone 915x412:phone 800x1280:phone 1280x800:tablet; do
  res="${spec%%:*}"
  layout="${spec##*:}"
  w="${res%x*}"
  h="${res#*x}"
  s=$(( w > h ? w : h ))
  run "touch $res ($layout)" "$res" "${s}x${s}" --touch --ui-scale=1 --expect-layout="$layout"
done

if [ $failed -ne 0 ]; then
  echo "SMOKE FAILED"
  exit 1
fi
echo "SMOKE OK"
