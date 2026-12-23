#!/bin/bash
# clip.sh jobs.json
export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) JOBS=$1
cd /home/claude/wt/style
timeout -s KILL 590 xvfb-run -a -s "-screen 0 640x360x24" godot --path client --rendering-driver opengl3 --resolution 640x360 -s ../tools/check_clipping.gd 2>&1 | grep -E "drawn|ERROR|SCRIPT|at:" | tail -${2:-12}
