# worst.py scores.json jobs.json out.png [count] [per]: portraits of the worst views, max `per` for each name+kind+clip
import json,sys,subprocess,collections
from PIL import Image,ImageDraw
rows=json.load(open(sys.argv[1])); jobs={j["name"]:j for j in json.load(open(sys.argv[2]))}; n=int(sys.argv[4]); per=int(sys.argv[5]) if len(sys.argv)>5 else 1
c=collections.Counter(); pick=[]
for r in rows:
    k=(r["name"],r["kind"]); 
    if c[k]>=per: continue
    c[k]+=1; pick.append(r)
    if len(pick)==n: break
L=[]
for i,r in enumerate(pick):
    j=dict(jobs[r["name"]]); j.update(look=r["look"],out=f"/tmp/style/clip/p{i}.png",at=r["at"],size=.75,name=f"p{i}"); L.append(j)
json.dump(L,open("/tmp/style/clip/look.json","w")); print(subprocess.run(["bash","/tmp/style/clip.sh","/tmp/style/clip/look.json","3"],capture_output=True,text=True).stdout)
cols=8 if n>20 else 5; im=Image.new("RGB",(cols*250,-(-len(pick)//cols)*250)); d=ImageDraw.Draw(im)
for i,r in enumerate(pick):
    im.paste(Image.open(f"/tmp/style/clip/p{i}.png").convert("RGB").resize((250,250),3),(i%cols*250,i//cols*250)); d.text((i%cols*250+4,i//cols*250+3),f'{i} {r["name"]}\n{r["kind"]} {r["patch"]} {r["look"][0]} {r["look"][1]}',fill=(255,255,0),stroke_width=1,stroke_fill=(0,0,0))
im.save(sys.argv[3])
