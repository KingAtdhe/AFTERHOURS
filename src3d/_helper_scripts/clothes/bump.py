import sys; sys.path.insert(0,'tools')
import fit_garment as G, fit_person as F, numpy as np, trimesh

names=['drop_unseen','close_gaps','push_out','ease_folds','drop_scraps','even_rims','level','push_faces','weights']
def wrap(mod,n):
    o=getattr(mod,n)
    def w(q,*k,**kw):
        out=o(q,*k,**kw); see(q,n); return out
    setattr(mod,n,w)
def see(q,t):
    if 'v' not in q: return
    v=q['v']; a=np.arctan2(v[:,2],v[:,0]+.012); r=np.hypot(v[:,2],v[:,0]+.012); s=(abs(a+2)<.35); print('   ',t,[round(float(r[s&(abs(v[:,1]-y)<.014)].max(initial=0)),3) for y in (.10,.13,.16,.19,.22,.25)]) if (s&(abs(v[:,1]-.1)<.014)).any() else 0
    return
    if 'v' not in q: return
    m=trimesh.Trimesh(q['v'],q['f'],process=False); Y,Z=np.meshgrid(np.linspace(.69,.74,13),np.linspace(-.04,.04,13)); o=np.column_stack([np.full(Y.size,.4),Y.ravel(),Z.ravel()]); loc,ray,_=m.ray.intersects_location(o,np.tile([-1.,0,0],(len(o),1)),multiple_hits=False); print('   ',t,(loc[:,0]>.02).sum())
for n in names: wrap(G,n)
wrap(F,'one_skin'); o_=F.reweave; F.reweave=lambda *a:(lambda z:(see(z,'reweave'),z)[1])(o_(*a)); o2=F.tube; F.tube=lambda *a:(lambda m:(see(dict(v=m.vertices),'tube'),m)[1])(o2(*a)); P=F.bodies(); G.save=lambda *a: None
F.fit('evening_gown','/home/claude/src3d/clothes/dec_evening_gown.glb','female',P)
