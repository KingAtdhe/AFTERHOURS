#!/bin/bash
# render.sh jobs.json [res]
export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) JOBS=$1
R=${2:-1050x640}
cd ${ROOT:-/home/claude/wt/style}
timeout -s KILL 580 xvfb-run -a -s "-screen 0 1600x1000x24" godot --path client --rendering-driver opengl3 --resolution $R -s /tmp/style/sheet.gd 2>&1 | grep -E "sheet|ERROR|SCRIPT" | head -40
