import sys; sys.path.insert(0,'tools')
import fit_garment as G, fit_person as F, numpy as np, trimesh
q=F.load('client/assets/garments/female_evening_gown.glb'); v=q['v']; a=np.arctan2(v[:,2],v[:,0]+.012); r=np.hypot(v[:,2],v[:,0]+.012)
for lo in (.10,.16,.19,.22,.26): s=abs(v[:,1]-lo)<.013; print(lo,[round(r[s&(abs(a-t)<.12)].max(),3) if (s&(abs(a-t)<.12)).any() else None for t in np.linspace(.8,2.3,9)], [round(r[s&(abs(a+t)<.12)].max(),3) if (s&(abs(a+t)<.12)).any() else None for t in np.linspace(.8,2.3,9)])
names=['drop_unseen','close_gaps','push_out','ease_folds','drop_scraps','even_rims','level','push_faces','weights']
def wrap(mod,n):
    o=getattr(mod,n)
    def w(q,*k,**kw):
        out=o(q,*k,**kw); see(q,n); return out
    setattr(mod,n,w)
def see(q,t):
    if 'v' not in q: return
    m=trimesh.Trimesh(q['v'],q['f'],process=False); Y,Z=np.meshgrid(np.linspace(.69,.74,13),np.linspace(-.04,.04,13)); o=np.column_stack([np.full(Y.size,.4),Y.ravel(),Z.ravel()]); loc,ray,_=m.ray.intersects_location(o,np.tile([-1.,0,0],(len(o),1)),multiple_hits=False); print('   ',t,(loc[:,0]>.02).sum())
for n in names: wrap(G,n)
wrap(F,'one_skin'); P=F.bodies(); G.save=lambda *a: None
F.fit('sequin_dress','/home/claude/src3d/clothes/dec_sequin_dress.glb','female',P)
