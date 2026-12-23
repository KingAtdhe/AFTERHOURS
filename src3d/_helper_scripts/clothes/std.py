# std.py name[:color] ... -> one sheet per garment: poses and shapes for each body
import json,sys
sys.path.insert(0,'/home/claude/afterhours/tools')
from person_recipes import RECIPES
jobs=[]
for a in sys.argv[1:]:
    n,_,col=a.partition(':'); r=RECIPES[n]; cells=[]
    for who in r.get('for',('female','male')):
        t='white_tee' if who=='female' else 'teal_tee'; b='wide_trousers'; b2='black_jeans' if who=='female' else 'indigo_jeans'; f='white_sneakers' if who=='female' else 'court_sneakers'
        whole=r.get('whole') or 'skirt' in r and r['slot']=='top' and r['ymap'][0][1]<.45
        def o(i):
            if r['slot']=='top': return dict(top=n,bottom='' if whole else [b2,b][i%2],shoes=f)
            return dict(bottom=n,top=['ribbed_top','hoodie',t][i%3],shoes=f)
        d={n:col} if col else {}
        for i,(shape,clip,share,ang) in enumerate([('average','idle',.3,.35),('average','idle',.3,3.4),('average','walk',.4,1.4),('plus','idle',.3,-.4),('plus','walk',.15,2.6),('slim','run',.3,1.1),('athletic','sit',.5,.9),('plus','sit',.5,1.7),('curvy','dance',.4,.2),('average','sit_ground',.3,.9)]):
            cells.append(dict(who=who,shape=shape,clip=clip,share=share,angle=ang,clothes=o(i),dyes=d))
    jobs.append(dict(out=f'/tmp/clothes/std_{n}.jpg',cols=10,w=190,h=360,cells=cells))
json.dump(jobs,open('/tmp/clothes/std.json','w'))
