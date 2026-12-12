#!/usr/bin/env bash
# Package the Godot export in the Android host with optional ARCore.
# Usage: tools/ar/package.sh input-godot.apk output-ar.apk
set -euo pipefail
: "${ANDROID_HOME:?Set ANDROID_HOME}" "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?}" \
  "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?}" "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?}"
tools="$ANDROID_HOME/build-tools/35.0.0"
base=$(realpath "$1")
out=$(realpath -m "$2")
src=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp -R "$src"/{src,gradle.properties,settings.gradle,build.gradle} "$tmp/"
# Gradle generates its own baseline profile. Reuse Godot's export data and icons.
unzip -q "$base" 'assets/*' 'res/mipmap*/*.webp' -x 'assets/dexopt/*' -d "$tmp/src/main"
javac -d "$tmp/test" "$src"/{FootprintTest.java,src/main/java/com/godot/game/Footprint.java}
java -ea -cp "$tmp/test" com.godot.game.FootprintTest
(
    unset GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
    cd "$tmp"
    gradle assembleRelease
)
unsigned="$tmp/build/outputs/apk/release/BattleBots-release-unsigned.apk"
python3 - "$base" "$unsigned" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as base, zipfile.ZipFile(sys.argv[2]) as app:
    for name in base.namelist():
        if name.startswith('assets/') and not name.startswith('assets/dexopt/'):
            if base.read(name) != app.read(name):
                sys.exit('Asset mismatch ' + name)
PY
badging() { "$tools/aapt" dump badging "$1" | sed -n '1s/ platformBuildVersionCode=.*//p'; }
test "$(badging "$base")" = "$(badging "$unsigned")"
"$tools/zipalign" -c -P 16 4 "$unsigned"
"$tools/apksigner" sign --ks "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" \
    --ks-key-alias "$GODOT_ANDROID_KEYSTORE_RELEASE_USER" \
    --ks-pass env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD \
    --key-pass env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD --out "$out" "$unsigned"
"$tools/apksigner" verify --verbose --print-certs "$out" | grep -E '^Verified|certificate SHA-256 digest'
badging "$out"
