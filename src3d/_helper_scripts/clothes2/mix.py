"""mix.py out.json: several outfits, each a row of 7 views"""
import json,sys
o=sys.argv[1]; rows=json.loads(sys.argv[2]); cells=[]
for r in rows:
    who=r[0]; C=dict(top=r[1],bottom=r[2],shoes=r[3]); sh=r[4] if len(r)>4 else 'average'; dy=r[5] if len(r)>5 else {}
    if sh=='studio': P={}
    else: P=dict(face="f3" if who=="female" else "m2",skin=3 if sh=='average' else 6,eyes="brown",hair="bun" if who=="female" else "crop",tint="Chestnut",makeup="",beard="",shape=sh,height=0,tune=[0]*6)
    for a,t,g in (("idle",.5,3.0),("idle",.5,1.75),("idle",.5,.2),("walk",.3,2.3),("run",.4,1.2),("dance",1.0,3.2),("sit",1.0,2.4)): cells.append(dict(who=who,clothes=C,dyes=dy,person=P,act=a,t=t,angle=g))
json.dump(dict(out=o[:-5]+'.png',cols=7,cell=[230,420],cells=cells),open(o,'w'))
