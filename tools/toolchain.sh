#!/usr/bin/env bash
# Installs the Android build tools and the headless browser the cloud computer needs.
set -u
SDK="${ANDROID_SDK_ROOT:-/home/runner/android-sdk}"
export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}}"
export PATH="$JAVA_HOME/bin:$PATH"
export VENV=/home/runner/venv
export PLAYWRIGHT_BROWSERS_PATH=/home/runner/pw-browsers
mkdir -p "$PLAYWRIGHT_BROWSERS_PATH"
if [ -x "$SDK/build-tools/34.0.0/aapt2" ] && [ -f "$SDK/platforms/android-34/android.jar" ]; then
  echo "android tools already here"
else
  mkdir -p "$SDK/cmdline-tools"
  cd /tmp
  if [ ! -d "$SDK/cmdline-tools/latest" ]; then
    curl -sSLo cmdtools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip || exit 1
    unzip -q cmdtools.zip -d "$SDK/cmdline-tools"
    mv "$SDK/cmdline-tools/cmdline-tools" "$SDK/cmdline-tools/latest"
  fi
  export ANDROID_SDK_ROOT="$SDK"
  yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" --licenses >/dev/null 2>&1
  "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" "platform-tools" "build-tools;34.0.0" "platforms;android-34" 2>&1 | tail -2
fi
# the browser lives outside the repository, so nothing huge is ever committed
if [ ! -x "$VENV/bin/python" ]; then
  python3 -m venv "$VENV" || exit 1
fi
"$VENV/bin/pip" install --quiet --disable-pip-version-check playwright 2>&1 | tail -2
if [ ! -d "$PLAYWRIGHT_BROWSERS_PATH/chromium-1148" ] && [ -z "$(ls -A "$PLAYWRIGHT_BROWSERS_PATH" 2>/dev/null)" ]; then
  "$VENV/bin/python" -m playwright install --with-deps chromium 2>&1 | tail -3
fi
echo "toolchain ready"
