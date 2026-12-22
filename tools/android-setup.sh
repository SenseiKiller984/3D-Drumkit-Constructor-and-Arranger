#!/usr/bin/env bash
# Installs what the Android export needs, once:
# - the Android SDK command-line tools, platform-tools, build-tools 36.1.0 and
#   the android-36 platform (the versions Godot 4.8 asks for), in
#   $ANDROID_HOME (default $HOME/android-sdk);
# - Godot 4.8's Android export templates (android_debug.apk,
#   android_release.apk and android_source.zip) next to the desktop ones;
# - Godot's editor settings pointing at that SDK and at the JDK.
# Safe to run again: it skips whatever is already there.
# Needs curl, unzip, sha1sum, sha512sum and a JDK 17 or newer (javac on PATH,
# or JAVA_HOME). Uses $GODOT, defaulting to `godot`, only if Godot's editor
# settings file doesn't exist yet.
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
GODOT_VERSION=4.8
SDK="${ANDROID_HOME:-$HOME/android-sdk}"
TOOLS_ZIP=commandlinetools-linux-17093898_latest.zip
TOOLS_SHA1=004febf4fc1c08a429c3a8bb9811ce5b48c69652
TPZ="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
TPZ_SHA512=1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
TPZ_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/$TPZ"
TEMPLATES="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-${GODOT_VERSION}.tres"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- The Android SDK -----------------------------------------------------------
sdkmanager="$SDK/cmdline-tools/latest/bin/sdkmanager"
if [ -x "$sdkmanager" ]; then
  echo "Android command-line tools: already in $SDK"
else
  echo "Downloading the Android command-line tools..."
  curl -fL --retry 3 -o "$work/tools.zip" "https://dl.google.com/android/repository/$TOOLS_ZIP"
  echo "$TOOLS_SHA1  $work/tools.zip" | sha1sum -c --quiet -
  unzip -q "$work/tools.zip" -d "$work/tools"
  mkdir -p "$SDK/cmdline-tools"
  rm -rf "$SDK/cmdline-tools/latest"
  mv "$work/tools/cmdline-tools" "$SDK/cmdline-tools/latest"
fi

need=()
[ -x "$SDK/platform-tools/adb" ] || need+=("platform-tools")
[ -x "$SDK/build-tools/36.1.0/apksigner" ] || need+=("build-tools;36.1.0")
[ -f "$SDK/platforms/android-36/android.jar" ] || need+=("platforms;android-36")
if [ ${#need[@]} -eq 0 ]; then
  echo "Android SDK packages: already installed"
else
  echo "Installing ${need[*]}..."
  # `yes` stops with a broken pipe once the licences are accepted.
  (yes || true) | "$sdkmanager" --sdk_root="$SDK" --licenses >/dev/null
  "$sdkmanager" --sdk_root="$SDK" "${need[@]}" >/dev/null
fi

# --- Godot's Android export templates ------------------------------------------
android_files=(android_debug.apk android_release.apk android_source.zip)
missing=()
for f in "${android_files[@]}"; do
  [ -s "$TEMPLATES/$f" ] || missing+=("templates/$f")
done
[ -s "$TEMPLATES/version.txt" ] || missing+=("templates/version.txt")
if [ ${#missing[@]} -eq 0 ]; then
  echo "Godot $GODOT_VERSION Android templates: already installed"
else
  echo "Downloading Godot $GODOT_VERSION's export templates (1.3 GB) for the Android ones..."
  curl -fL --retry 3 -o "$work/$TPZ" "$TPZ_URL"
  echo "$TPZ_SHA512  $work/$TPZ" | sha512sum -c --quiet -
  mkdir -p "$TEMPLATES"
  unzip -q -o -j "$work/$TPZ" "${missing[@]}" -d "$TEMPLATES"
  rm -f "$work/$TPZ"
fi

# --- Godot's editor settings -----------------------------------------------------
java_home="${JAVA_HOME:-}"
if [ -z "$java_home" ]; then
  javac_path="$(command -v javac || true)"
  [ -n "$javac_path" ] || { echo "No JDK found: install JDK 17 or newer, or set JAVA_HOME."; exit 1; }
  java_home="$(dirname "$(dirname "$(readlink -f "$javac_path")")")"
fi
if [ ! -f "$SETTINGS" ]; then
  echo "Creating Godot's editor settings..."
  "$GODOT" --headless --editor --quit --path . >/dev/null 2>&1 || true
fi
[ -f "$SETTINGS" ] || { echo "Godot's editor settings were not created at $SETTINGS"; exit 1; }

# set_setting <key> <path>: replaces the key's line, or adds it to [resource].
set_setting() {
  if grep -q "^$1 = " "$SETTINGS"; then
    sed -i "s|^$1 = .*|$1 = \"$2\"|" "$SETTINGS"
  else
    printf '%s = "%s"\n' "$1" "$2" >>"$SETTINGS"
  fi
}
set_setting export/android/android_sdk_path "$SDK"
set_setting export/android/java_sdk_path "$java_home"

echo "Ready: SDK in $SDK, JDK in $java_home, templates in $TEMPLATES."
echo "Now run tools/export.sh."
