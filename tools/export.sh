#!/usr/bin/env bash
# Export the Windows and Linux builds (PCK embedded) and zip each into
# build/dist/, then the Android APK when its SDK and templates are installed
# (tools/android-setup.sh).
# Needs Godot 4.8 and its export templates; uses $GODOT, defaulting to `godot`.
# The APK is signed with the keystore in DRUMKIT_KEYSTORE (its alias in
# DRUMKIT_KEYSTORE_USER, its password in DRUMKIT_KEYSTORE_PASS), or else with
# a throwaway key made in build/android/.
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

# --- Android ---------------------------------------------------------------------
apk=build/dist/DrumkitConstructor-android-arm64.apk
sdk="${ANDROID_HOME:-$HOME/android-sdk}"
build_tools="$sdk/build-tools/36.1.0"
templates="$HOME/.local/share/godot/export_templates/4.8.stable"
if [ ! -s "$templates/android_release.apk" ] || [ ! -x "$build_tools/apksigner" ]; then
  # Windows and Linux are built; the APK needs the Android tools.
  echo "No Android SDK or templates: skipped the APK. Run tools/android-setup.sh first."
  ls -l build/dist
  exit 0
fi

if [ -n "${DRUMKIT_KEYSTORE:-}" ]; then
  : "${DRUMKIT_KEYSTORE_USER:?set DRUMKIT_KEYSTORE_USER to the key's alias}"
  : "${DRUMKIT_KEYSTORE_PASS:?set DRUMKIT_KEYSTORE_PASS to the keystore's password}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(realpath "$DRUMKIT_KEYSTORE")"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$DRUMKIT_KEYSTORE_USER"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$DRUMKIT_KEYSTORE_PASS"
else
  mkdir -p build/android
  throwaway=build/android/throwaway.keystore
  pass_file=build/android/throwaway.pass
  if [ ! -s "$throwaway" ] || [ ! -s "$pass_file" ]; then
    rm -f "$throwaway"
    head -c 24 /dev/urandom | base64 | tr -d '/+=' >"$pass_file"
    keytool -genkeypair -keystore "$throwaway" -alias throwaway -keyalg RSA -keysize 2048 -validity 10000 \
      -storepass "$(cat "$pass_file")" -keypass "$(cat "$pass_file")" \
      -dname "CN=Drumkit Constructor throwaway key" >/dev/null 2>&1
  fi
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(realpath "$throwaway")"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=throwaway
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$pass_file")"
  echo "WARNING: Signed with a throwaway key: phones with an earlier build must uninstall it first."
fi

# Every build installs over the last: its version code is the commit count.
# The preset is edited for this export only, and put back however it ends.
count="$(git rev-list --count HEAD)"
cp export_presets.cfg build/android-presets.backup
trap 'mv -f build/android-presets.backup export_presets.cfg' EXIT
sed -i -e "/^\[preset.2.options\]/,/^\[/ s/^version\/code=.*/version\/code=$count/" \
  -e "/^\[preset.2.options\]/,/^\[/ s/^version\/name=.*/version\/name=\"1.0.$count\"/" export_presets.cfg
"$GODOT" --headless --path . --export-release "Android" "$apk"
[ -s "$apk" ] || { echo "export failed: $apk is missing"; exit 1; }
rm -f "$apk.idsig"  # the v4 signature is only for installing over adb

"$build_tools/apksigner" verify "$apk"
listing="$(unzip -l "$apk")"
grep -q " lib/arm64-v8a/" <<<"$listing" || { echo "export failed: no arm64-v8a library in the APK"; exit 1; }
grep -qE " assets/(project.binary|.*\.pck)$" <<<"$listing" || { echo "export failed: no game data in the APK"; exit 1; }
# build/ holds the exports and screenshots, never part of the game.
if grep -q " assets/build/" <<<"$listing"; then echo "export failed: the APK holds files from build/"; exit 1; fi
echo "APK signed and checked: $apk (version 1.0.$count, code $count)"
ls -l build/dist
