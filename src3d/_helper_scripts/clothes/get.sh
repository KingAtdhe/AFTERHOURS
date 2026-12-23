#!/bin/bash
# get.sh name url : download, decode, picture, profile
S=/home/claude/src3d/clothes; cd /tmp/clothes
curl -sSf -o $S/raw_$1.glb "$2" && /tmp/gt/node_modules/.bin/gltf-transform copy $S/raw_$1.glb $S/dec_$1.glb >/dev/null 2>&1; /tmp/gt/node_modules/.bin/gltf-transform dequantize $S/dec_$1.glb /tmp/clothes/view_$1.glb >/dev/null 2>&1
cd /home/claude/afterhours; export PATH=/home/claude/godot:$PATH RAW=$1 XDG_DATA_HOME=$(mktemp -d)
timeout -s KILL 60 xvfb-run -a -s "-screen 0 640x480x24" godot --path client --rendering-driver opengl3 --resolution 320x240 -s /tmp/clothes/raw.gd 2>&1 | grep SCRIPT
python3 -W ignore tools/fit_person.py $1 profile 2>&1 | grep -v Warn
