import sys; sys.path.insert(0,'/home/claude/work'); sys.path.insert(0,'/home/claude/afterhours/tools')
import numpy as np, cv2; from stick import draw; from natural import Source
def load(n): return Source(f"/home/claude/cmu/repo/data/{int(n.split('_')[0]):03d}/{n}.bvh")
if __name__=="__main__":
    rows=[]; mode=sys.argv[2]
    for n in sys.argv[3:]:
        s=load(n); T=s.T/30; H=s.at["Hips"]
        a,b=(0,T-.05)
        if mode=="walk":
            m=len(H)//2; w=min(45,m-1); d=H[m+w]-H[m-w]; import scipy.spatial.transform as t; C=t.Rotation.from_euler("y",np.degrees(np.arctan2(d[2],d[0])),degrees=True); s.at={k:C.apply(v) for k,v in s.at.items()}; a=m/30-.7; b=m/30+.7
        else: s.face(at=min(10,s.T-1))
        f0=s.floor; s.at={k:v-[0,f0-.03,0] for k,v in s.at.items()}
        r=draw(s,np.linspace(max(a,.05),b,10)); cv2.putText(r,f"{n}  {T:.1f}s",(3,186),0,.45,(0,0,255),1); rows.append(r)
    cv2.imwrite(sys.argv[1],np.vstack(rows))
