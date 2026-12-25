cd ${P:-/home/claude/afterhours}; export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d) AFTERHOURS_TEST=1
timeout ${T:-500} xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 -s /home/claude/work/pair.gd 2>&1 | grep -E "ERROR|SCRIPT|at:|done" | head -${N:-12}
