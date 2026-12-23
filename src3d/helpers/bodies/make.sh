cd /home/claude/wt/style; export PATH=/home/claude/godot:$PATH
python3 -W ignore tools/people_body2.py | grep -E "crotch|rror"; python3 -W ignore tools/people_body2.py clothes | grep rror; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- pack 2>&1 | grep -E "ERROR|SCRIPT"; bash /tmp/style/ui.sh /tmp/heads/prop2.gd 2>&1 | grep -E "SCRIPT|Invalid"
