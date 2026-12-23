import sys; sys.path.insert(0,'/home/claude/wt/style/tools')
from fit_garment import *
for n in sys.argv[1].split(','):
    q=load(f'/tmp/style/dec_{n}.glb'); v=q['v']; print(n,v.min(0).round(3),v.max(0).round(3),len(q['f']),len(trimesh.Trimesh(*[welded(q)[i] for i in (0,2)],process=False).split(only_watertight=False)))
    Z=abs(v[:,2])
    if v[:,2].max()>.42:
        for z in np.arange(.08,.5,.03):
            s=abs(Z-z)<.015; print('  z%.2f y %.3f %.3f x %.3f %.3f'%(z,v[s,1].min(),v[s,1].max(),v[s,0].min(),v[s,0].max()))
    for y in np.arange(.02,1,.08):
        s=abs(v[:,1]-y)<.02
        if s.any(): print('  y%.2f zmin %.3f zmax %.3f x %.3f %.3f'%(y,Z[s].min(),Z[s].max(),v[s,0].min(),v[s,0].max()))
