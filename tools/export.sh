#!/usr/bin/env bash
# Export the Windows and Linux builds (PCK embedded), then zip each into build/dist/.
# Needs Godot 4.8 and its export templates; uses $GODOT, defaulting to `godot`.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
win=build/windows/DrumkitConstructor.exe
lin=build/linux/DrumkitConstructor.x86_64
rm -rf build/windows build/linux build/dist
mkdir -p build/windows build/linux build/dist
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Windows Desktop" "$win"
"$GODOT" --headless --path . --export-release "Linux" "$lin"
for f in "$win" "$lin"; do
  [ -s "$f" ] || { echo "export failed: $f is missing"; exit 1; }
done
chmod +x "$lin"
(cd build/windows && zip -q -r ../dist/DrumkitConstructor-windows-x86_64.zip .)
(cd build/linux && zip -q -r ../dist/DrumkitConstructor-linux-x86_64.zip .)
file "$win" "$lin"
ls -l build/dist
