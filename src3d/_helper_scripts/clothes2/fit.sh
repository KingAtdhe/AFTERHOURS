#!/bin/bash
# fit.sh who garment...
cd /home/claude/wt/style; w=$1; shift
for g in "$@"; do f=/home/claude/src3d/dec_$g.glb; [ -f $f ] || f=/tmp/style/dec_$g.glb; python3 -W ignore tools/fit_garment.py $g $f $w | grep -v "push rounds"; done
