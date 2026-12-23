"""j.py out who top bottom shoes [dyes-json] [mode]: standard sheet for one outfit"""
import json,sys
o,who,top,bottom,shoes=sys.argv[1:6]; dy=json.loads(sys.argv[6]) if len(sys.argv)>6 and sys.argv[6] else {}; mode=sys.argv[7] if len(sys.argv)>7 else 'full'
P=lambda s,sk=3,f=None: dict(face=f or ("f3" if who=="female" else "m2"),skin=sk,eyes="brown",hair="bun" if who=="female" else "crop",tint="Chestnut",makeup="",beard="",shape=s,height=0,tune=[0]*6)
C=dict(top=top,bottom=bottom,shoes=shoes); b=dict(who=who,clothes=C,dyes=dy)
if mode=='full':
    cells=[dict(b,person=P('average'),act=a,t=t,angle=g) for a,t,g in (("idle",.5,.35),("idle",.5,1.75),("idle",.5,3.4),("walk",.3,.9),("walk",.75,2.6),("run",.4,1.2),("dance",1.0,.3),("sit",1.0,.9),("sit",1.0,1.6),("sit",1.0,3.6))]
    cells+=[dict(b,person=P(s,k),act="idle",angle=.35) for s,k in (("slim",0),("athletic",6),("curvy",8),("plus",2))]+[dict(b,person=P('plus',2),act=a,t=t,angle=g) for a,t,g in (("idle",.5,2.6),("walk",.3,.9),("run",.4,2.2),("sit",1.0,.9))]+[dict(b,person=P('curvy',8),act=a,t=t,angle=g) for a,t,g in (("walk",.5,1.2),("sit",1.0,1.3))]
    json.dump(dict(out=o,cols=10,cell=[190,400],cells=cells),open(o[:-4]+'.json','w'))
elif mode=='two':
    cells=[dict(b,person=P('average'),act="idle",t=.5,angle=g,zoom=1.0) for g in (.3,1.6,3.3)]
    json.dump(dict(out=o,cols=3,cell=[420,840],cells=cells),open(o[:-4]+'.json','w'))
