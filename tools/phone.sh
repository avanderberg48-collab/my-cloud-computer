#!/usr/bin/env bash
# A real virtual Android phone on My Cloud, with root.
# usage: phone.sh start | stop | install <apk> | shot <out.png> | cmd "<shell command>" | info
set -u
SDK="${ANDROID_SDK_ROOT:-/home/runner/android-sdk}"
export ANDROID_SDK_ROOT="$SDK"
export ANDROID_HOME="$SDK"
IMAGE="system-images;android-30;google_apis;x86_64"
AVD="mycloudphone"
EMU="$SDK/emulator/emulator"
ADB="$SDK/platform-tools/adb"
export ANDROID_AVD_HOME="${ANDROID_AVD_HOME:-/home/runner/avd}"
export ANDROID_EMULATOR_HOME=/home/runner/.android
export PATH="$SDK/platform-tools:$SDK/emulator:$SDK/cmdline-tools/latest/bin:$PATH"

say() { echo "$@"; }

ensure_parts() {
  if [ ! -x "$EMU" ] || [ ! -x "$ADB" ] || [ ! -d "$SDK/system-images/android-30/google_apis/x86_64" ]; then
    say "installing the phone parts, this takes a few minutes the first time"
    yes | sdkmanager --sdk_root="$SDK" --licenses >/dev/null 2>&1 || true
    sdkmanager --sdk_root="$SDK" "platform-tools" "emulator" "$IMAGE" 2>&1 | tail -3
  fi
  if [ ! -x "$EMU" ]; then say "PHONE FAILED: the emulator could not be installed"; exit 1; fi
  if [ ! -d "$SDK/system-images/android-30/google_apis/x86_64" ]; then say "PHONE FAILED: the Android system image is missing"; exit 1; fi
}

ensure_avd() {
  mkdir -p "$ANDROID_AVD_HOME"
  cfg="$ANDROID_AVD_HOME/$AVD.avd/config.ini"
  if [ -f "$cfg" ]; then
    sed -i "s|^image.sysdir.1=.*|image.sysdir.1=$SDK/system-images/android-30/google_apis/x86_64/|" "$cfg"
  fi
  if [ ! -f "$ANDROID_AVD_HOME/$AVD.ini" ]; then
    say "creating the virtual phone"
    echo no | avdmanager create avd -n "$AVD" -k "$IMAGE" --force --abi x86_64 2>&1 | tail -3
  fi
  if [ ! -f "$ANDROID_AVD_HOME/$AVD.ini" ]; then
    say "PHONE FAILED: the virtual phone could not be created"
    ls -l "$ANDROID_AVD_HOME" 2>&1 | head -5
    exit 1
  fi
}

start() {
  ensure_parts
  ensure_avd
  if [ -e /dev/kvm ]; then
    sudo chmod 666 /dev/kvm 2>/dev/null || true
    say "hardware acceleration: yes"
  else
    say "hardware acceleration: no, the phone will be slow"
  fi
  if "$ADB" devices | grep -q "emulator-"; then
    say "the phone is already running"
  else
    say "starting the phone"
    nohup "$EMU" -avd "$AVD" -no-window -no-audio -no-boot-anim -no-snapshot \
      -sysdir "$SDK/system-images/android-30/google_apis/x86_64" -gpu swiftshader_indirect -netdelay none -netspeed full > /tmp/phone.log 2>&1 &
    disown || true
  fi
  "$ADB" start-server >/dev/null 2>&1
  timeout 300 "$ADB" wait-for-device || true
  n=0
  while [ $n -lt 40 ]; do
    b=$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
    if [ "$b" = "1" ]; then break; fi
    n=$((n+1)); sleep 8
  done
  b=$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  if [ "$b" != "1" ]; then
    say "PHONE FAILED: the phone did not finish booting"
    tail -25 /tmp/phone.log 2>&1; echo "--- adb ---"; "$ADB" devices 2>&1
    exit 1
  fi
  "$ADB" root >/dev/null 2>&1 || true
  sleep 3
  timeout 300 "$ADB" wait-for-device || true
  who=$("$ADB" shell id 2>/dev/null | tr -d '\r')
  say "phone ready: $who"
  say "android $("$ADB" shell getprop ro.build.version.release | tr -d '\r'), sdk $("$ADB" shell getprop ro.build.version.sdk | tr -d '\r')"
  say "screen $("$ADB" shell wm size | tr -d '\r')"
  case "$who" in
    *uid=0*) say "root: yes, automatic" ;;
    *) say "root: no, but adb can still install and control apps" ;;
  esac
}

case "${1:-start}" in
  start) start ;;
  stop)
    "$ADB" emu kill >/dev/null 2>&1 || true
    sleep 2
    pkill -f qemu-system >/dev/null 2>&1 || true
    pkill -f "emulator -avd" >/dev/null 2>&1 || true
    "$ADB" kill-server >/dev/null 2>&1 || true
    say "PHONE STOPPED"
    ;;
  install)
    apk="${2:?give the apk path}"
    "$ADB" install -r -g "$apk" 2>&1 | tail -3
    ;;
  shot)
    out="${2:-phone.png}"
    "$ADB" exec-out screencap -p > "$out" 2>/dev/null
    if [ -s "$out" ]; then say "screenshot saved: $out ($(stat -c%s "$out") bytes)"; else say "PHONE FAILED: no screenshot"; exit 1; fi
    ;;
  cmd)
    shift
    "$ADB" shell "$@" 2>&1 | tr -d '\r'
    ;;
  info)
    "$ADB" devices
    "$ADB" shell getprop ro.product.model 2>/dev/null | tr -d '\r'
    "$ADB" shell id 2>/dev/null | tr -d '\r'
    ;;
  *) say "usage: phone.sh start | stop | install <apk> | shot <out.png> | cmd \"<shell>\" | info" ;;
esac
