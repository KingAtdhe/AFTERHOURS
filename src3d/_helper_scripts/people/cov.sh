cd /home/claude/wt/people; export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d)
python3 tools/people_covers.py /tmp/people/build /tmp/people/build/covers.json 2>&1 | grep -v "Warn\|bary\|inver"
timeout 60 godot --headless --path client -s ../tools/build_covers.gd 2>&1 | tail -1
