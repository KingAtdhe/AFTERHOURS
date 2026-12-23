cd /home/claude/wt/people; export PATH=/home/claude/godot:$PATH XDG_DATA_HOME=$(mktemp -d)
timeout 300 godot --headless --path client --import 2>&1 | grep "ERROR"; python3 tools/optimise_assets.py | tail -2; timeout 300 godot --headless --path client --import 2>&1 | grep "ERROR"
