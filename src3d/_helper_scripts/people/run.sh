#!/bin/bash
export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d) AFTERHOURS_TEST=1
cd /home/claude/wt/people && timeout ${T:-300} xvfb-run -a -s "-screen 0 1280x960x24" godot --path client --rendering-driver opengl3 --resolution ${R:-400x400} -s /tmp/people/gd/$1.gd "${@:2}" 2>&1 | grep -i "error\|at:\|script\|warn\|^>" | grep -v "ALSA\|V-Sync\|vsync\|audio" | head -${H:-20}
