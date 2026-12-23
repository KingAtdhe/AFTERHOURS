export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) OUT=$2; cd $1
timeout -s KILL 280 xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 --resolution 1280x720 -s /tmp/style/views.gd 2>&1 | grep -E "texmem|SCRIPT"
