import numpy as np
def cap(v,reg,ball,e,grow=1.05,rows=7):
    """eye surface: only the part behind the lids. returns verts, faces, dir (y,z offsets/r)"""
    c,r=ball[:3],ball[3]; loop=v[reg[f'eye{e}'][1]][:,1:]; mid=(loop.max(0)+loop.min(0))/2; P=[[*mid]]; n=len(loop)
    for k in range(1,rows+1): P+=list(mid+(loop-mid)*grow*k/rows)
    P=np.array(P); d=P-c[1:]; x=c[0]+np.sqrt(np.maximum(r*r-(d**2).sum(1),(r*.2)**2)); V=np.column_stack([x,P]); F=[[0,1+i,1+(i+1)%n] for i in range(n)]
    for k in range(rows-1):
        a=1+k*n; b=a+n
        for i in range(n): j=(i+1)%n; F+=[[a+i,b+i,b+j],[a+i,b+j,a+j]]
    F=np.array(F); nn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); 
    if nn[:,0].sum()<0: F=F[:,::-1]
    return V,F,d/r
