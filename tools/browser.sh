#!/usr/bin/env bash
# Runs the headless browser with the right python. usage: browser.sh '<json>'
set -u
export PLAYWRIGHT_BROWSERS_PATH=/home/runner/pw-browsers
PY=/home/runner/venv/bin/python
if [ ! -x "$PY" ]; then
  bash "$(dirname "$0")/toolchain.sh" >/dev/null 2>&1
fi
exec "$PY" "$(dirname "$0")/browser.py" "$@"
