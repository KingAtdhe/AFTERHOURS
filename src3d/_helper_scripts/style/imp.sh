#!/bin/bash
export PATH=/home/claude/godot:$PATH; cd /home/claude/wt/style
for m in client/assets/garments/*_mask.png; do
 if ! grep -qs 'importer="image"' $m.import; then printf '[remap]\n\nimporter="image"\ntype="Image"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\n' "${m#client/}" > $m.import; fi; done
timeout 580 godot --headless --path client --import >/tmp/style/imp.log 2>&1
if ! python3 tools/optimise_assets.py --check >/dev/null; then python3 tools/optimise_assets.py | tail -2; timeout 580 godot --headless --path client --import >>/tmp/style/imp.log 2>&1; fi
grep ERROR /tmp/style/imp.log | head
