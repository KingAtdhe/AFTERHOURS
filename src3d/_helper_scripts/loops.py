import sys; sys.path.insert(0,'/home/claude/work')
from cmu import *
from scipy.ndimage import gaussian_filter1d
J=("Spine2","Head","LeftArm","RightArm","LeftForeArm","RightForeArm","LeftHand","RightHand","LeftFoot","RightFoot","LeftLeg","RightLeg","LeftToeBase","RightToeBase")
def find(n,lo,hi,a0=0,a1=None,turn=.12,wander=.9,top=2):
    s=load(n); f=s.turn["Hips"].apply([1.,0,0]); y=np.unwrap(np.arctan2(-f[:,2],f[:,0])); c,z=np.cos(y),np.sin(y)
    def loc(v): return np.stack([v[:,0]*c-v[:,2]*z,v[:,1],v[:,0]*z+v[:,2]*c],1)
    X=np.concatenate([loc((s.at[j]-s.at["Hips"]*[1,0,1])/s.leg) for j in J],1); V=np.gradient(gaussian_filter1d(X,1,axis=0),axis=0)*5; F=np.concatenate([X,V],1)/np.sqrt(len(J)); H=s.at["Hips"]/s.leg; out=[]
    for a in range(int(a0*30),int((a1 or s.T/30)*30)-int(lo*30)):
        for b in range(a+int(lo*30),min(a+int(hi*30),s.T-9)):
            if abs(y[b]-y[a])>.45 or np.ptp(y[a:b])>turn*6.283: continue
            if np.linalg.norm((H[b]-H[a])[[0,2]])>.8 or max(np.ptp(H[a:b,0]),np.ptp(H[a:b,2]))>wander: continue
            out.append((np.linalg.norm(F[a]-F[b]),a/30,b/30))
    out.sort(); keep=[]
    for d,a,b in out:
        if all(abs(a-k[1])>.5 or abs((b-a)-(k[2]-k[1]))>.4 for k in keep): keep.append((d,a,b))
        if len(keep)==top: break
    return [(n,round(d,2),round(a,2),round(b-a,2)) for d,a,b in keep]
if __name__=="__main__":
    r=[]
    for g,t in ((60,.35),(61,.35)):
        q=[]
        for i in range(1,16): q+=find("%d_%02d"%(g,i),3.0,8.6,turn=t)
        q.sort(key=lambda x:x[1]); print(*q[:12],sep="\n"); print()
    for n,a,b in (("15_04",109.3,114.8),("15_04",116.3,123),("15_04",98.3,103.5),("15_04",123,127.5),("15_04",131.5,139.6),("15_12",45,75.7),("15_12",25,45),("113_04",0,8.1),("111_05",0,7.7),("141_12",.6,4.7),("143_35",.5,10)): print((n,a),find(n,1.2,4.4,a,b,turn=.4,top=3))
