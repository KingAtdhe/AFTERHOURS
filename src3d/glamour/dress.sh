cd /home/claude/wt/style; export PATH=/home/claude/godot:$PATH
timeout 300 godot --headless --path client --import 2>&1 | grep -E "SCRIPT|ERROR" | head -4
python3 -W ignore tools/people_covers.py | tail -1; timeout 100 godot --headless --path client -s ../tools/build_covers.gd 2>&1 | grep -E "ERROR|SCRIPT"
timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- dump 2>&1 | grep ERR; python3 -W ignore tools/people_body2.py | grep rror; python3 -W ignore tools/people_body2.py clothes | grep rror; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- pack 2>&1 | grep ERROR
bash /tmp/style/ui.sh /tmp/glam/full.gd 2>&1 | grep -E "SCRIPT|Invalid"
