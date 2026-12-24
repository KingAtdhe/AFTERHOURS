import numpy as np,glob,os,sys,collections
def load(id):
    f=open('/tmp/def/%s.bin'%id,'rb'); n,ni,w=np.fromfile(f,np.int32,3)
    v=np.fromfile(f,np.float32,n*3).reshape(-1,3); i=np.fromfile(f,np.int32,ni).reshape(-1,3); b=np.fromfile(f,np.int32,n*w).reshape(-1,w); q=np.fromfile(f,np.float32,n*w).reshape(-1,w)
    c=int(np.fromfile(f,np.int32,1)[0]); m=np.fromfile(f,np.float32); m=m[:len(m)//(c*12)*(c*12)].reshape(-1,c,4,3); t=[l.split('|') for l in open('/tmp/def/%s.txt'%id).read().split()]
    return v,i,b,q,m[:len(t)],t[:len(m)]
def pose(v,b,q,M):
    A=np.einsum('nw,nwij->nij',q,M[b]); return v[:,0:1]*A[:,0]+v[:,1:2]*A[:,1]+v[:,2:3]*A[:,2]+A[:,3]
if __name__=='__main__':
    out=[]
    for p in sorted(glob.glob('/tmp/def/*.bin')):
        id=os.path.basename(p)[:-4]; v,i,b,q,m,t=load(id)
        e=np.unique(np.sort(np.vstack([i[:,[0,1]],i[:,[1,2]],i[:,[2,0]]]),1),axis=0)
        ref=[k for k,x in enumerate(t) if x[0]=='idle'][0]; r=np.linalg.norm(v[e[:,0]]-v[e[:,1]],axis=1)
        base=pose(v,b,q,m[ref]); s=np.median(np.linalg.norm(base[e[:,0]]-base[e[:,1]],axis=1)/np.maximum(r,1e-6)); r=r*s
        best={}
        for k,(c,tt) in enumerate(t):
            x=pose(v,b,q,m[k]); l=np.linalg.norm(x[e[:,0]]-x[e[:,1]],axis=1)
            bad=(l>r*2.2)&(l>.028); score=float((l-r)[bad].sum())
            if score>best.get(c,(0,))[0]: 
                w=np.argmax(np.where(bad,l-r,0)); best[c]=(score,tt,int(bad.sum()),float((l-r)[w]),e[w])
        for c,z in best.items(): out.append((z[0],id,c,z[1],z[2],round(z[3],3)))
    out.sort(reverse=True)
    by=collections.defaultdict(float); cl=collections.defaultdict(float)
    for o in out: by[o[1]]+=o[0]; cl[o[2]]+=o[0]
    print('people',[(k,round(x)) for k,x in sorted(by.items(),key=lambda x:-x[1])]); print('clips',[(k,round(x,1)) for k,x in sorted(cl.items(),key=lambda x:-x[1])][:40])
    for c in ['idle','walk','run','sit','emotes/walk_easy','afterhours_runtime/sit']: print(c,[(o[1],round(o[0],1),o[4]) for o in out if o[2]==c][:9])
