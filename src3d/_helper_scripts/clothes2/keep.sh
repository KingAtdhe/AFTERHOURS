#!/bin/bash
# raw models to the branch with the 3D originals
cd /tmp/orig && mkdir -p src3d/clothes && cp /home/claude/src3d/clothes/raw_*.glb /home/claude/src3d/clothes/tripo.csv src3d/clothes/ && mkdir -p src3d/_helper_scripts/style && cp /tmp/style/{wear.gd,wear.sh,mix.py,zoom.py,sit.py,j.py,jobs.py,up.sh,get.sh,raw.gd,raw.sh,loops.py,med.py,sweep.sh,worst.py,clip.sh} src3d/_helper_scripts/style/ && git add -A && git commit -qm "Clothes round three: raw Tripo models and helpers [skip ci]" && git push -q origin source/3d-originals 2>&1 | tail -1; git status -sb | head -1
