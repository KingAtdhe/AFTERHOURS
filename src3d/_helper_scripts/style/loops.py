import sys; sys.path.insert(0,'/home/claude/wt/style/tools')
import numpy as np, fit_garment as G
for a in sys.argv[1:]:
    q=G.load(G.OUT/f'{a}.glb'); w,inv,loops=G.rims(q); print(a)
    for l,r in loops:
        p=w[l]; s=np.linalg.norm(p-np.roll(p,1,0),axis=1).sum()
        if s>.03: print('  ring' if r else '  open', len(l), 'per %.3f'%s, 'mid',p.mean(0).round(3), 'y',p[:,1].min().round(3),p[:,1].max().round(3))
