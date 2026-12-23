#!/bin/bash
# after fitting: covers, import, optimise, import
export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d); cd /home/claude/afterhours
python3 -W ignore tools/people_covers.py >/tmp/clothes/cov.log 2>&1 || tail -3 /tmp/clothes/cov.log
timeout 580 godot --headless --path client --import >/tmp/clothes/imp.log 2>&1
if ! python3 tools/optimise_assets.py --check >/dev/null; then python3 tools/optimise_assets.py | tail -1; timeout 580 godot --headless --path client --import >>/tmp/clothes/imp.log 2>&1; fi
godot --headless --path client -s ../tools/build_covers.gd 2>&1 | grep covers
grep "ERROR" /tmp/clothes/imp.log | head -5
