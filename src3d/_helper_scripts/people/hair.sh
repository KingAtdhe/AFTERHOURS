cd /home/claude/wt/people; export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d)
python3 tools/people_hair.py /tmp/people/build /tmp/people/build/hair.bin
[ "$1" = import ] && timeout 300 godot --headless --path client --import 2>&1 | grep "ERROR"
timeout 60 godot --headless --path client -s ../tools/build_hair.gd 2>&1 | tail -1
