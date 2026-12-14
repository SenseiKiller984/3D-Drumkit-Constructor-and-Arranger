#!/usr/bin/env bash
# Runs the headless GDScript test suite. Usage: tools/test.sh [filename-filter]
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$(command -v godot || echo /opt/godot/godot)}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
log="$(mktemp)"
"$GODOT" --headless --path . -s res://tests/run_tests.gd -- "$@" >"$log" 2>&1
code=$?
grep -v -E "^(ALSA lib|WARNING: All audio drivers|     at: initialize|ERROR: Condition \"status < 0\"|   at: init_output_device)" "$log" | grep -v -E "^(ALL TESTS PASSED|FAILED [0-9]+ of)"
summary="$(grep -E "^(ALL TESTS PASSED|FAILED [0-9]+ of)" "$log" | tail -1)"
rm -f "$log"
if [ -z "$summary" ]; then echo "FAILED 1 of 1 (runner did not finish, exit $code)"; exit 1; fi
echo "$summary"
case "$summary" in ALL*) exit 0;; *) exit 1;; esac
