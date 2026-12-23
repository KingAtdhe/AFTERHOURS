#!/bin/bash
# go.sh garment... : fit, import, sheet of all
cd /home/claude/afterhours
for g in "$@"; do python3 -W ignore tools/fit_person.py $g 2>&1| grep "points\|inside [1-9]\|inner\|seat\|Error\|line "; done; [ -z "$NOCOL" ] && python3 /tmp/clothes/col.py "$@"; /tmp/clothes/imp.sh; python3 /tmp/clothes/std.py "$@"; /tmp/clothes/look.sh /tmp/clothes/std.json | grep "SCRIPT"
python3 /tmp/style/grid.py /tmp/clothes/all.jpg 1 $(for g in "$@"; do echo /tmp/clothes/std_$g.jpg; done) 2>/dev/null
