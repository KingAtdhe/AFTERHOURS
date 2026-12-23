import sys; sys.path.insert(0,'tools'); import numpy as np, fit_garment as F
who=sys.argv[2]; b=F.load(F.AVATARS/f"{who}-avatar-mobile.glb")
y0,y1=(.58,.67) if who=="female" else (.52,.62)
def rep(tag,q):
    w,inv,f=F.welded(q); a=np.linalg.norm(np.cross(w[f[:,1]]-w[f[:,0]],w[f[:,2]]-w[f[:,0]]),axis=1); c=w[f].mean(1); k=(c[:,0]>.02)&(c[:,1]>y0)&(c[:,1]<y1)&(abs(c[:,2])<.09)
    if k.any(): print(f"{tag:12} tris {k.sum():4d} area {a[k].sum()*1e4:7.1f} tiny {(a[k]<2e-6).sum():4d}  x {np.percentile(c[k][:,0],[5,50,95]).round(3)}")
for n in ("place","onto_limbs","drop_lining","drop_unseen","push_out","ease_folds","close_gaps","calm_collar","even_rims","push_faces","calm","round_neck"):
    def wrap(fn,n=n):
        def g(q,*a,**k): r=fn(q,*a,**k); rep(n,q); return r
        return g
    setattr(F,n,wrap(getattr(F,n)))
F.OUT=type(F.OUT)("/tmp/style/stage"); 
import shutil,os; os.makedirs(F.OUT,exist_ok=True)
for u in F.OUTSIDE: shutil.copy(f"client/assets/garments/{who}_{u}.glb",F.OUT); [shutil.copy(f"client/assets/garments/{u}_{t}.jpg",F.OUT) for t in("basecolor","normal","rm")]
F.main(sys.argv[1],f"/tmp/style/dec_{sys.argv[1]}.glb",who)
