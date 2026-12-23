"""zoom.py out.json who top bottom shoes shape y zoom [dyes]: 4 angles close"""
import json,sys
o,who,t,b,s,sh,y,z=sys.argv[1:9]; dy=json.loads(sys.argv[9]) if len(sys.argv)>9 else {}
P={} if sh=='studio' else dict(face="f3" if who=="female" else "m2",skin=3,eyes="brown",hair="bun" if who=="female" else "crop",tint="Chestnut",makeup="",beard="",shape=sh,height=0,tune=[0]*6)
json.dump(dict(out=o[:-5]+'.png',cols=4,cell=[360,360],cells=[dict(who=who,clothes=dict(top=t,bottom=b,shoes=s),dyes=dy,person=P,act="idle",angle=a,y=float(y),zoom=float(z)) for a in (3.14,2.2,1.5,0)]),open(o,'w'))
