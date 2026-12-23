import sys,glob; sys.path.insert(0,'/home/claude/wt/style/tools')
from fit_garment import *
for f in sorted(glob.glob('/home/claude/wt/style/client/assets/garments/*.glb')):
    q=load(f); v=q['v']; t=v[q['f']]; e=np.linalg.norm(t-np.roll(t,1,1),axis=2).max(1); l=np.partition(np.linalg.norm(t-np.roll(t,1,1),axis=2),1,axis=1)
    thin=(e>.045); print(f.split('/')[-1],len(e),'long',thin.sum(),(e>.08).sum(), 'bbox y %.3f %.3f x %.3f %.3f'%(v[:,1].min(),v[:,1].max(),v[:,0].min(),v[:,0].max()))
