import json,sys
# faces.py out.json who [face,...] : portraits, front and three quarter; hair optional face:hair
o,who=sys.argv[1:3]; C=[]
D={"female":"f","male":"m"}
for x in sys.argv[3:]:
    face,hair,skin,beard=(x.split(':')+["","",""])[:4]
    P=dict(face=face,skin=int(skin or 3),eyes="brown",hair=hair,tint="Espresso",makeup="",beard=beard,shape="average",height=0,tune=[0]*6)
    for a in (3.14,2.4,1.57): C.append(dict(who=who,clothes=dict(top="big_tee",bottom="baggy_jeans",shoes=""),person=P,act="idle",t=.5,angle=a,y=1.62,zoom=6.5))
json.dump(dict(out=o[:-5]+'.png',cols=6,cell=[250,300],cells=C),open(o,'w'))
