"""jobs.py name rows-json : clip jobs with people of one's own"""
import json,sys,os
os.makedirs('/tmp/style/clip',exist_ok=True); rows=json.loads(sys.argv[2]); L=[]
for r in rows:
    who,t,b,s,sh=r[:5]; P=dict(face="f3" if who=="female" else "m2",skin=0,eyes="brown",hair="bun" if who=="female" else "crop",tint="Jet",makeup="",beard="",shape=sh,height=0,tune=[0]*6)
    j=dict(name=f"{who[0]}_{t}_{b}_{sh}",who=who,person=P,clothes=dict(top=t,bottom=b,shoes=s),worn={},out=f"/tmp/style/clip/{who[0]}_{t}_{b}_{sh}"); 
    if len(r)>5: j["clips"]=r[5]
    L.append(j)
json.dump(L,open(f'/tmp/style/clip/{sys.argv[1]}.json','w'))
