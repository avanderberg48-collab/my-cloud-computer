#!/usr/bin/env bash
# Builds a real, signed APK from a simple Android project, with no Gradle.
# usage: make_apk.sh <project_dir> <out.apk>
set -eu
PROJ="$1"; OUT="$2"
SDK="${ANDROID_SDK_ROOT:-/home/runner/android-sdk}"
export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}}"
export PATH="$JAVA_HOME/bin:$PATH"
BT="$SDK/build-tools/34.0.0"
PLAT="$SDK/platforms/android-34"
[ -x "$BT/aapt2" ] || { echo "toolchain missing, run tools/toolchain.sh first"; exit 2; }
cd "$PROJ"
rm -rf build && mkdir -p build/classes build/gen build/dex
if [ -d res ]; then
  "$BT/aapt2" compile --dir res -o build/res.zip
  "$BT/aapt2" link -o build/base.apk -I "$PLAT/android.jar" --manifest AndroidManifest.xml \
    -R build/res.zip --java build/gen --min-sdk-version 23 --target-sdk-version 34 --auto-add-overlay
else
  "$BT/aapt2" link -o build/base.apk -I "$PLAT/android.jar" --manifest AndroidManifest.xml \
    --java build/gen --min-sdk-version 23 --target-sdk-version 34
fi
SRC=$(find src build/gen -name '*.java' 2>/dev/null | tr '\n' ' ')
[ -n "$SRC" ] || { echo "no java sources found"; exit 3; }
javac -source 8 -target 8 -nowarn -classpath "$PLAT/android.jar" -d build/classes $SRC 2>&1 | grep -v "^Note:" || true
CLASSES=$(find build/classes -name '*.class')
[ -n "$CLASSES" ] || { echo "javac produced no classes"; exit 4; }
"$BT/d8" --lib "$PLAT/android.jar" --min-api 23 --output build/dex $CLASSES
cp build/base.apk build/unsigned.apk
(cd build && zip -qj unsigned.apk dex/classes.dex)
KS="$(dirname "$0")/debug.keystore"
if [ ! -f "$KS" ]; then
  keytool -genkeypair -keystore "$KS" -storepass android -keypass android -alias androiddebugkey \
    -dname "CN=My Cloud Debug,O=My Cloud,C=ZA" -keyalg RSA -keysize 2048 -validity 10000 >/dev/null 2>&1
fi
"$BT/zipalign" -p -f 4 build/unsigned.apk build/aligned.apk
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --out "$OUT" build/aligned.apk
SIZE=$(stat -c%s "$OUT")
echo "built $OUT ($SIZE bytes)"
"$BT/aapt" dump badging "$OUT" | head -2
if [ "$SIZE" -lt 8000 ]; then echo "WARNING: that APK is too small to be a real app"; exit 5; fi
