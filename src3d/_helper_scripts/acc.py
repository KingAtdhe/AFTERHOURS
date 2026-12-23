import json,sys
o=sys.argv[1]; C=[]; F={"eyes":(1.62,5.6,(3.0,2.2)),"ears":(1.60,7.5,(2.4,1.7)),"head":(1.62,4.4,(2.7,1.2)),"neck":(1.46,5.0,(3.14,2.4)),"wrist":(.95,7.0,(1.2,2.2)),"back":(1.15,2.1,(3.0,.6))}
P=lambda w: dict(face="f6" if w=="female" else "m8",skin=4,eyes="brown",hair="ponytail" if w=="female" else "taper",tint="Chestnut",makeup="",beard="",shape="average",height=0,tune=[0]*6)
for a in sys.argv[2:]:
    slot,n=a.split(':'); y,z,A=F[slot]
    for w in ("female","male"):
        for g in A: C.append(dict(who=w,clothes=dict(top="linen_vest" if slot=="neck" else "polo_shirt" if slot=="wrist" else "suit_jacket",bottom="straight_jeans",shoes="loafers"),worn={slot:n},person=P(w),act="idle",t=.5,angle=g,y=y,zoom=z))
json.dump(dict(out=o[:-5]+'.png',cols=8,cell=[200,200],cells=C),open(o,'w'))
