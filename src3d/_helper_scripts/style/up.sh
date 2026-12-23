#!/bin/bash
export PATH=/home/claude/godot:$PATH; cd /home/claude/wt/style
for m in client/assets/garments/*_mask.png; do
 if ! grep -qs 'importer="image"' $m.import; then printf '[remap]\n\nimporter="image"\ntype="Image"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\n' "${m#client/}" > $m.import; fi; done
python3 -W ignore tools/people_covers.py | grep -E "$1" 
python3 tools/optimise_assets.py | tail -1
timeout 580 godot --headless --path client --import >/tmp/style/imp.log 2>&1
python3 tools/optimise_assets.py | tail -1; timeout 580 godot --headless --path client --import >>/tmp/style/imp.log 2>&1
timeout 60 godot --headless --path client -s ../tools/build_covers.gd 2>&1 | grep -E "covers|ERR"; grep ERROR /tmp/style/imp.log | head -5
