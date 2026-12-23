cd /home/claude/wt/style; export PATH=/home/claude/godot:$PATH
python3 -W ignore tools/people_wigs.py "$@" || exit 1
for n in "$@"; do F=client/assets/people/wig_$n.png.import; [ -f $F ] || sed "s/hair_strands\.png/wig_$n.png/g; /^uid=/d; s/wig_$n.png-[0-9a-f]*/wig_$n.png-x/g" client/assets/people/hair_strands.png.import > $F; done
timeout 60 godot --headless --path client -s ../tools/build_hair.gd 2>&1 | tail -1; timeout 300 godot --headless --path client --import >/tmp/heads/imp.log 2>&1; grep ERROR /tmp/heads/imp.log | head -3
