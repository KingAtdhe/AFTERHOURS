# z2.py garment... : close view of each, women/men mix
import json,sys; sys.path.insert(0,'/home/claude/afterhours/tools'); from person_recipes import RECIPES
J=[]
for n in sys.argv[1:]:
    r=RECIPES[n]; top=r['slot']=='top'; whole='skirt' in r and top; W=r.get('for',('female','male')); cells=[]
    for i,(clip,share,ang,shape) in enumerate([('idle',.3,.3,'average'),('idle',.3,3.4,'plus'),('walk',.4,1.5,'average'),('sit',.5,.8,'curvy'),('dance',.4,.2,'plus')]):
        who=W[i%len(W)]; o={r['slot']:n,'shoes':'white_sneakers' if who=='female' else 'court_sneakers'}
        if top and not whole: o['bottom']=['tuxedo_trousers','wide_trousers','straight_jeans','joggers','cargo_trousers'][i]
        if not top: o['top']=['ribbed_top','satin_shirt','hoodie','oxford_shirt','ribbed_top'][i]
        cells.append(dict(who=who,shape=shape,clip=clip,share=share,angle=ang,clothes=o))
    J.append(dict(out=f'/tmp/clothes/z_{n}.jpg',cols=5,w=360,h=520,zoom=1.3 if top and not whole else 1.15,y=.35 if top and not whole else 0,cells=cells))
json.dump(J,open('/tmp/clothes/zoom.json','w'))
