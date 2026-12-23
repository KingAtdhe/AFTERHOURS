import sys; sys.path.insert(0,'tools'); import numpy as np, trimesh
import fit_garment as F
for who in("male","female"):
    b=F.load(F.AVATARS/f"{who}-avatar-mobile.glb"); cols={}
    for n in ["body","denim_jacket","puffer_jacket","blazer","varsity_jacket","hoodie","biker_jacket"]:
        q=b if n=="body" else F.load(F.OUT/f"{who}_{n}.glb"); v=q["v"]; row=[]
        for z in np.arange(.12,.38,.02):
            s=v[(abs(abs(v[:,2])-z)<.012)&(v[:,1]>.60)&((v[:,1]>.68)|(z>.16))]; row.append((np.ptp(s[:,1])*1e3,np.ptp(s[:,0])*1e3,s[:,1].max()*1e3))
        cols[n]=row
    print(who); 
    for n,r in cols.items(): print(f"{n:15}"," ".join(f"{a:3.0f}/{c:3.0f}/{d:3.0f}" for a,c,d in r))
