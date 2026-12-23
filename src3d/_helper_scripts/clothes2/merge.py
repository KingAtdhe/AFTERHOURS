import json,glob,collections
r=[x for f in sorted(glob.glob('/tmp/style/clip/all_??_s.json')) for x in json.load(open(f))]
def tag(x):
    n=x["name"].split("_",1); return n[0][0]+"_"+n[1]
c=collections.Counter(x["kind"] for x in r); print(len(r),c)
# one entry per character, kind, top-garment, clip: the widest variety of cases
seen=set(); out=[]
for x in sorted(r,key=lambda x:-x["patch"]):
    j=x["name"].split("_",1); T="oxford_shirt hoodie knit_sweater denim_jacket biker_jacket varsity_jacket long_coat trench_coat blazer puffer_jacket turtleneck".split()
    top=next((t for t in T if j[1].startswith(t)),""); k=(j[0][0],x["kind"],top if x["kind"]!="shoes" else j[1][-6:])
    if k in seen: continue
    seen.add(k); out.append(x)
json.dump(out,open('/tmp/style/clip/all_s.json','w')); print(len(out)); print([ (x["kind"],x["name"],x["patch"],x["look"][0]) for x in out[:60]])
