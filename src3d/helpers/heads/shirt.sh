cd /home/claude/wt/style; export PATH=/home/claude/godot:$PATH
python3 -W ignore tools/flannel_shirt.py | grep -i err
timeout 300 godot --headless --path client --import 2>&1 | grep -E "ERROR" | head -3; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- dump 2>&1 | grep ERR;python3 -W ignore tools/people_body2.py clothes | grep rror; timeout 200 godot --headless --path client -s ../tools/shape_clothes.gd -- pack 2>&1 | grep -E "ERROR|SCRIPT"
for w in male:zm female:zf; do IFS=: read a b <<< $w; WHO=$a TOPS=flannel_shirt OUT=$b bash /tmp/style/ui.sh /tmp/heads/zoom.gd 2>&1 | grep -E "SCRIPT|Invalid"; WHO=$a TOPS=flannel_shirt OUT=$b.m bash /tmp/style/ui.sh /tmp/heads/man.gd 2>&1 | grep -E "SCRIPT|Invalid"; done
python3 -c "
from PIL import Image
o=Image.new('RGB',(1600,500))
o.paste(Image.open('/tmp/heads/zm.png').crop((0,0,500,500)),(0,0)); o.paste(Image.open('/tmp/heads/zf.png').crop((0,0,500,500)),(500,0)); o.paste(Image.open('/tmp/heads/zm.m.png').crop((0,500,300,1000)),(1000,0)); o.paste(Image.open('/tmp/heads/zf.m.png').crop((0,500,300,1000)),(1300,0)); o.save('/tmp/heads/zz.png')"
