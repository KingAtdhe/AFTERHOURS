import sys; sys.path.insert(0,'/home/claude/wt/people/tools')
from glb import Glb; import numpy as np
for w in('female','male'):
    g=Glb(f'/home/claude/wt/people/client/assets/avatars/{w}-avatar-mobile.glb'); s=g.j['skins'][0]; J=np.linalg.inv(g.acc(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1))
    p=g.j['meshes'][0]['primitives']; v=g.acc(p[0]['attributes']['POSITION']); print(w,len(p),len(v),v.min(0),v.max(0),[a['name'] for a in g.j['animations']],len(s['joints']))
    for i,n in enumerate(s['joints']):
        nm=g.j['nodes'][n]['name']
        if 'Right' not in nm: print(nm[10:],J[i][:3,3].round(3),end=' | ')
    print(); print([ (n.get('name'),{k:n[k] for k in n if k in('scale','rotation','translation')}) for n in g.j['nodes'] if 'mesh' in n or 'skin' in n or 'Armature' in n.get('name','')], g.j['nodes'][s['joints'][0]])
