# My Cloud computer

This repository IS the cloud computer behind the **My Cloud** Android app.

* Every task is a real shell command on a fresh Ubuntu machine with python3, ffmpeg, git, curl, node and build tools.
* Results land in `out/`. Files you upload from the phone land in `uploads/`. Anything the agent keeps goes in `files/`.
* `HOME` points inside the repository (`home/`), and every change is committed, so files, tools and settings survive even when the machine shuts down.
* A keepalive job wakes the computer every six hours and writes `out/keepalive.txt`.

## Making real APKs

The computer can build genuine Android APKs without Gradle:

1. `bash tools/toolchain.sh` installs the Android build tools (once per machine).
2. Copy `examples/hello_apk` as the starting project and edit `AndroidManifest.xml` and `src/`.
3. `bash tools/make_apk.sh examples/hello_apk files/MyApp.apk` builds, aligns, signs and verifies it.
4. Success looks like `APK BUILD OK` with a package name and a size of at least 8 KB.

Never build an APK by zipping files by hand: an empty zip with a blank manifest is not an app.
