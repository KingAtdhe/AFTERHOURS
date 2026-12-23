export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d); cd /home/claude/wt/style
timeout -s KILL ${2:-280} xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 --resolution 1280x720 -s ${1:-/tmp/style/ui.gd} 2>&1 | grep -v "^Godot\|OpenGL\|^$\|WARN" | head -40
