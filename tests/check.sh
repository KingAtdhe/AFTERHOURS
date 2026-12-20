#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
XDG_DATA_HOME="$(mktemp -d)"
export AFTERHOURS_TEST=1 XDG_DATA_HOME
trap 'rm -rf -- "$XDG_DATA_HOME"' EXIT
for script in control/test_player.gd world/test_city.gd ../tests/coast.gd ../tests/avatar.gd ../tests/home.gd ../tests/migration.gd ../tests/session.gd; do
  timeout 45 godot --headless --path client --fixed-fps 60 -s "$script" 2>&1 | tee "$XDG_DATA_HOME/output.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
done
grep -q 'SESSION PASS' "$XDG_DATA_HOME/output.log"
python server/test_room.py -v
python -m unittest -v server.test_economy
