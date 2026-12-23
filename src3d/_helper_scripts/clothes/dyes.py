# every colourway of the named garments, one sheet
import json,re,sys
src=open('/home/claude/afterhours/client/actor/garments.gd').read(); cells=[]
sys.path.insert(0,'/home/claude/afterhours/tools'); from person_recipes import RECIPES
for k,n in enumerate(sys.argv[1:]):
    cols=re.findall(r'"([^"]+)":"[0-9a-f]{6}"',re.search(r'"%s": \{.*?"colors":\{(.*?)\}'%n,src,re.S).group(1)); r=RECIPES[n]; W=r.get('for',('female','male')); top=r['slot']=='top'
    for i,c in enumerate(['']+cols):
        who=W[i%len(W)]; o={r['slot']:n}
        if top and not ('skirt' in r): o['bottom']='tuxedo_trousers'
        if not top: o['top']='ribbed_top'
        cells.append(dict(who=who,clothes=o,dyes={n:c} if c else {},angle=.3))
json.dump([dict(out='/tmp/clothes/dyes.jpg',cols=13,w=145,h=330,cells=cells)],open('/tmp/clothes/dyes.json','w'))
