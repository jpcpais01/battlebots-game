#!/usr/bin/env bash
# Run after Gradle has resolved the Android host's ARCore dependency.
set -euo pipefail
cd "$(dirname "$0")"
sdk="${ANDROID_HOME:?Set ANDROID_HOME}/platforms/android-36/android.jar"
cache="${GRADLE_USER_HOME:-$HOME/.gradle}/caches/modules-2/files-2.1/com.google.ar/core"
version=$(sed -n "s/.*com.google.ar:core:\([^']*\)'.*/\1/p" build.gradle)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
unzip -p "$cache/$version"/*/core-"$version".aar classes.jar >"$tmp/core.jar"
cp="$tmp:$tmp/core.jar:$sdk"
javac -cp "$cp" -d "$tmp" {Footprint,SurfaceSearch,RoomLight}Test.java src/main/java/com/godot/game/{Footprint,SurfaceSearch,GroundReach,RoomLight}.java
java -ea -cp "$cp" com.godot.game.FootprintTest
java -ea -cp "$cp" com.godot.game.SurfaceSearchTest
java -ea -cp "$cp" com.godot.game.RoomLightTest
