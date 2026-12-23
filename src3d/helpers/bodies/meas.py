import sys; sys.path.insert(0,'tools')
import numpy as np, trimesh
from fit_garment import load, AVATARS
b=np.load('/home/claude/src3d/people/build/body_uv.npz')
K={'female':.957/.980652,'male':.9555/.954468}
def prof(name,v):
    print(name); 
    for y in list(np.arange(.02,.60,.03)):
        s=(np.abs(v[:,1]-y)<.006)&(v[:,2]>0.0)&(v[:,2]<.17); q=v[s]
        if len(q): print(' leg y%.2f z %.3f..%.3f c%.3f  x %.3f..%.3f'%(y,q[:,2].min(),q[:,2].max(),(q[:,2].min()+q[:,2].max())/2,q[:,0].min(),q[:,0].max()))
    for y in np.arange(.58,.98,.02):
        s=(np.abs(v[:,1]-y)<.005)&(np.abs(v[:,2])<.12); q=v[s]
        if len(q): print(' tr y%.2f w %.3f x %.3f..%.3f'%(y,q[:,2].max(),q[:,0].min(),q[:,0].max()))
    for z in np.arange(.06,.50,.03):
        s=np.abs(v[:,2]-z)<.005; q=v[s&(v[:,1]>.62)]
        if len(q): print(' arm z%.2f y %.3f..%.3f c%.3f x %.3f..%.3f'%(z,q[:,1].min(),q[:,1].max(),(q[:,1].min()+q[:,1].max())/2,q[:,0].min(),q[:,0].max()))
for w,f in (('female','woman2'),('male','man2')):
    if len(sys.argv)>1 and w!=sys.argv[1]: continue
    s=load(AVATARS/f"{w}-avatar-mobile.glb")['g']; names=[s.j["nodes"][i]["name"].split(":")[-1] for i in s.j["skins"][0]["joints"]]; J=np.linalg.inv(s.acc(s.j["skins"][0]["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1))[:,:3,3]
    print({n:J[i].round(3).tolist() for i,n in enumerate(names) if n in 'Hips Spine Spine1 Spine2 Neck Head HeadTop_End RightShoulder RightArm RightForeArm RightHand RightHandMiddle1 RightHandMiddle4 RightUpLeg RightLeg RightFoot RightToeBase'.split()})
    prof('OLD '+w,b[w]); n=load(f'/tmp/bodies/dec_{f}.glb'); v=n['v']*K[w]; v[:,0]-=0; print(v.min(0).round(3),v.max(0).round(3),len(n['f'])); prof('NEW '+w,v)
