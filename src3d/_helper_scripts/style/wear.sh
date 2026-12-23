#!/bin/bash
export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) JOBS=$(realpath $1)
cd /home/claude/wt/style
timeout -s KILL 150 xvfb-run -a -s "-screen 0 640x360x24" godot --path client --rendering-driver opengl3 --resolution 640x360 -s /tmp/style/wear.gd 2>&1 | grep -E "sheet|ERROR|SCRIPT|at:" | head -20
