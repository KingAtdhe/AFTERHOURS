cd /home/claude/wt/style; export PATH=/home/claude/godot:$PATH
python3 -W ignore tools/people_wigs.py glam | tail -1; timeout 100 godot --headless --path client -s ../tools/build_hair.gd 2>&1 | grep ERR
timeout 300 godot --headless --path client --import 2>&1 | grep -E "SCRIPT" | head; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- dump 2>&1 | grep ERR; python3 -W ignore tools/people_body2.py clothes | grep rror; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- pack 2>&1 | grep ERROR
SPEC=${SPEC:-f:f10:glam:Chestnut::3,f:f10:glam:Blonde:soft:1} bash /tmp/style/ui.sh /tmp/glam/faces.gd 2>&1 | grep -E "SCRIPT|Invalid"
