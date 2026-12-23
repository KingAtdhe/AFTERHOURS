#!/bin/bash
export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) JOBS=$1
cd /home/claude/afterhours; timeout -s KILL 580 xvfb-run -a -s "-screen 0 640x480x24" godot --path client --rendering-driver opengl3 --resolution 320x240 -s /tmp/clothes/look.gd 2>&1 | grep -E "look|ERROR|SCRIPT|at:" | head -20
