cd /home/claude/wt/style
for f in /tmp/style/clip/all_??.json; do bash /tmp/style/clip.sh $f 1; python3 tools/check_clipping.py $f ${f%.json}_s.json 0; python3 - $f <<'P'
import json,sys,glob,os
for j in json.load(open(sys.argv[1])):
    for x in glob.glob(j["out"]+"_*.png"): os.remove(x)
P
done; echo finished
