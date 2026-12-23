"""sit.py out.json who top bottom shoes : seated closeups, average and plus"""
import json,sys
o,who,t,b,s=sys.argv[1:6]
P=lambda sh: dict(face="f3" if who=="female" else "m2",skin=3,eyes="brown",hair="bun" if who=="female" else "crop",tint="Chestnut",makeup="",beard="",shape=sh,height=0,tune=[0]*6)
json.dump(dict(out=o[:-5]+'.png',cols=5,cell=[300,300],cells=[dict(who=who,clothes=dict(top=t,bottom=b,shoes=s),person=P(sh),act="sit",t=1.0,angle=a,y=.55,zoom=1.7) for sh,a in (('average',2.5),('average',1.6),('average',3.14),('plus',2.5),('curvy',.6))]),open(o,'w'))
