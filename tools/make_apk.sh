#!/usr/bin/env bash
# Builds a real, signed APK from a simple Android project, with no Gradle.
# usage: make_apk.sh <project_dir> <out.apk>
set -u
PROJ="$1"; OUT="$2"
SDK="${ANDROID_SDK_ROOT:-/home/runner/android-sdk}"
export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}}"
export PATH="$JAVA_HOME/bin:$PATH"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
case "$OUT" in /*) ;; *) OUT="$(pwd)/$OUT" ;; esac
mkdir -p "$(dirname "$OUT")" 2>/dev/null
BT="$SDK/build-tools/34.0.0"
PLAT="$SDK/platforms/android-34"
fail() { echo "APK BUILD FAILED: $1"; exit 1; }
[ -x "$BT/aapt2" ] || fail "toolchain missing, run tools/toolchain.sh first"
[ -f "$PROJ/AndroidManifest.xml" ] || fail "no AndroidManifest.xml in $PROJ"
cd "$PROJ" || fail "cannot enter $PROJ"
rm -rf build
mkdir -p build/classes build/gen build/dex || fail "cannot make build folders"
echo "step 1/7 resources"
if [ -d res ]; then
  "$BT/aapt2" compile --dir res -o build/res.zip || fail "aapt2 compile"
  "$BT/aapt2" link -o build/base.apk -I "$PLAT/android.jar" --manifest AndroidManifest.xml \
    -R build/res.zip --java build/gen --min-sdk-version 23 --target-sdk-version 34 --auto-add-overlay || fail "aapt2 link"
else
  "$BT/aapt2" link -o build/base.apk -I "$PLAT/android.jar" --manifest AndroidManifest.xml \
    --java build/gen --min-sdk-version 23 --target-sdk-version 34 || fail "aapt2 link"
fi
echo "step 2/7 compile java"
SRC=$(find src build/gen -name '*.java' 2>/dev/null | tr '\n' ' ')
[ -n "$SRC" ] || fail "no java sources found in src"
javac -source 8 -target 8 -nowarn -classpath "$PLAT/android.jar" -d build/classes $SRC || fail "javac"
echo "step 3/7 dex"
CLASSES=$(find build/classes -name '*.class')
[ -n "$CLASSES" ] || fail "javac produced no classes"
"$BT/d8" --lib "$PLAT/android.jar" --min-api 23 --output build/dex $CLASSES || fail "d8"
[ -f build/dex/classes.dex ] || fail "no classes.dex"
echo "step 4/7 package"
cp build/base.apk build/unsigned.apk || fail "copy base apk"
(cd build && zip -qj unsigned.apk dex/classes.dex) || fail "zip classes.dex into apk"
echo "step 5/7 signing key"
KS="$SCRIPT_DIR/debug.keystore"
if [ ! -f "$KS" ]; then
  keytool -genkeypair -keystore "$KS" -storepass android -keypass android -alias androiddebugkey \
    -dname "CN=My Cloud Debug,O=My Cloud,C=ZA" -keyalg RSA -keysize 2048 -validity 10000 || fail "keytool could not make a signing key"
fi
echo "step 6/7 align and sign"
"$BT/zipalign" -p -f 4 build/unsigned.apk build/aligned.apk || fail "zipalign"
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --out "$OUT" build/aligned.apk || fail "apksigner"
echo "step 7/7 verify"
SIZE=$(stat -c%s "$OUT")
"$BT/aapt" dump badging "$OUT" | head -2
echo "BUILT $OUT ($SIZE bytes)"
if [ "$SIZE" -lt 8000 ]; then echo "WARNING: that APK is too small to be a real app"; exit 5; fi
echo "APK BUILD OK"
