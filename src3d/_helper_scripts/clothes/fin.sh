#!/bin/bash
# fin.sh garment... : fit, import, close look
cd /home/claude/afterhours
for g in "$@"; do python3 -W ignore tools/fit_person.py $g 2>&1| grep "points\|inside [1-9]\|Error\|line "; done; [ -z "$NOCOL" ] && python3 /tmp/clothes/col.py "$@"; /tmp/clothes/imp.sh; python3 /tmp/clothes/z2.py "$@"; /tmp/clothes/look.sh /tmp/clothes/zoom.json | grep SCRIPT
python3 /tmp/style/grid.py /tmp/clothes/zoom.jpg 1 $(for g in "$@"; do echo /tmp/clothes/z_$g.jpg; done)
