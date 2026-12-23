cd /home/claude/wt/people; export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d)
[ "$1" = paint ] && timeout 590 python3 tools/people_paint.py /tmp/people/raw /tmp/people/build 2>&1 | grep -i "error\|Trace"
python3 tools/people_build.py /tmp/people/raw /tmp/people/build 2>&1 | grep -i "error\|Trace"; python3 tools/people_faces.py /tmp/people/build /tmp/people/build/people.bin | grep -i "error\|KB"
[ "$1" = paint ] && timeout 300 godot --headless --path client --import 2>&1 | grep "ERROR"
timeout 60 godot --headless --path client -s ../tools/build_people.gd 2>&1 | tail -1
