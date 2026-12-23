# zoom.py who garment "clip,share,angle,shape;..." [extra json] [zoom] [y]
import json,sys
sys.path.insert(0,'/home/claude/afterhours/tools'); from person_recipes import RECIPES
who,n,cl=sys.argv[1:4]; ex=json.loads(sys.argv[4]) if len(sys.argv)>4 else {}
r=RECIPES[n]; cells=[]
for c in cl.split(';'):
    clip,share,ang,shape=c.split(','); cells.append(dict(who=who,shape=shape,clip=clip,share=float(share),angle=float(ang),clothes={r['slot']:n}|ex))
json.dump([dict(out='/tmp/clothes/zoom.jpg',cols=len(cells),w=380,h=560,zoom=float(sys.argv[5]) if len(sys.argv)>5 else 1.25,y=float(sys.argv[6]) if len(sys.argv)>6 else .0,cells=cells)],open('/tmp/clothes/zoom.json','w'))
