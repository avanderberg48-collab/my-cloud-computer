#!/usr/bin/env bash
# Installs the Android build tools the cloud computer needs to make real APKs.
set -u
SDK="${ANDROID_SDK_ROOT:-/home/runner/android-sdk}"
export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}}"
export PATH="$JAVA_HOME/bin:$PATH"
if [ -x "$SDK/build-tools/34.0.0/aapt2" ] && [ -f "$SDK/platforms/android-34/android.jar" ]; then
  echo "toolchain already here: $SDK"
  exit 0
fi
mkdir -p "$SDK/cmdline-tools"
cd /tmp
if [ ! -d "$SDK/cmdline-tools/latest" ]; then
  echo "downloading command line tools"
  curl -sSLo cmdtools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip || exit 1
  unzip -q cmdtools.zip -d "$SDK/cmdline-tools"
  mv "$SDK/cmdline-tools/cmdline-tools" "$SDK/cmdline-tools/latest"
fi
export ANDROID_SDK_ROOT="$SDK"
yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" --licenses >/dev/null 2>&1
"$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" "platform-tools" "build-tools;34.0.0" "platforms;android-34" 2>&1 | tail -3
ls "$SDK/build-tools/34.0.0/aapt2" "$SDK/platforms/android-34/android.jar"
# browser for logins, forms and downloads
if ! python3 -c "import playwright" >/dev/null 2>&1; then
  pip install --quiet --disable-pip-version-check playwright 2>&1 | tail -2
fi
if [ ! -d "$HOME/.cache/ms-playwright" ] && [ ! -d /home/runner/.cache/ms-playwright ]; then
  python3 -m playwright install --with-deps chromium 2>&1 | tail -3
fi
echo "toolchain ready"
