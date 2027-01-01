# My Cloud computer

This repository IS the cloud computer behind the **My Cloud** Android app.

* Every task is a real shell command on a fresh Ubuntu machine with python3, ffmpeg, git, curl, node and build tools.
* Results land in `out/`. Files you upload from the phone land in `uploads/`. Anything the agent keeps goes in `files/`.
* `HOME` points inside the repository (`home/`), and every change is committed, so files, tools and settings survive even when the machine shuts down.
* A keepalive job wakes the computer every six hours and writes `out/keepalive.txt`.
* Git history is the backup: every job is its own commit, so nothing is ever lost.
