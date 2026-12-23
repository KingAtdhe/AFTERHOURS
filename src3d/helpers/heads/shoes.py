import json,sys
# shoes.py out.json name... : each shoe on both people: front, side, back, walking, and with trousers
o=sys.argv[1]; C=[]
P=lambda w: dict(face="f6" if w=="female" else "m8",skin=4,eyes="brown",hair="bun" if w=="female" else "taper",tint="Chestnut",makeup="",beard="",shape="average",height=0,tune=[0]*6)
for n in sys.argv[2:]:
    R=__import__("os").environ.get("LONG")
    for w,b,a,t,g,y in (("female","denim_shorts","idle",.5,2.5,.18),("female","denim_shorts","idle",.5,.6,.18),("female","denim_shorts","idle",.5,4.0,.18),("male","chino_shorts","idle",.5,2.4,.18),("male","chino_shorts","idle",.5,1.57,.18),("male","straight_jeans","idle",.5,2.4,.18)):
        C.append(dict(who=w,clothes=dict(top="",bottom=b,shoes=n),person=P(w),act=a,t=t,angle=g,y=y,zoom=4.6))
json.dump(dict(out=o[:-5]+'.png',cols=6,cell=[250,240],cells=C),open(o,'w'))
