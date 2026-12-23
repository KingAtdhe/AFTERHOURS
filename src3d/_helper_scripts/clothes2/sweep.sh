# sweep.sh name [portraits] [per]: draw, score, summary, worst portraits
cd /home/claude/wt/style; D=/tmp/style/clip
bash /tmp/style/clip.sh $D/$1.json 400 | grep -E "SCRIPT|gd:|ERROR: [^C]" | sort | uniq -c | head
python3 tools/check_clipping.py $D/$1.json $D/$1_s.json 0
python3 - $D/$1_s.json <<'P'
import json,sys,collections
r=json.load(open(sys.argv[1])); c=collections.defaultdict(dict)
for x in r: v=c[x["name"]].setdefault(x["kind"],[0,0,0]); v[0]+=1; v[1]=max(v[1],x["patch"]); v[2]+=x["pixels"]
for k,v in sorted(c.items()): print(k," ".join(f"{a}:{b[0]}/{b[1]}/{b[2]}" for a,b in sorted(v.items())))
P
python3 /tmp/style/worst.py $D/$1_s.json $D/$1.json $D/w.png ${2:-20} ${3:-1} | grep -E "SCRIPT|gd:"
