import sys; sys.path.insert(0,'tools')
import fit_person as F, fit_garment as G, numpy as np, trimesh
P=F.bodies(); p=P['female']; solid=trimesh.Trimesh(p['v'],p['f'],process=False)
for n in ('satin_shirt','velvet_jacket','brocade_top'):
    q=G.load(f'client/assets/garments/female_{n}.glb'); m=trimesh.Trimesh(q['v'],q['f'],process=False); c=m.triangles_center; _,d,t=G.nearest(solid,c); k=np.einsum('ij,ij->i',m.face_normals,solid.face_normals[t]); bad=k<-.2
    w,inv,f=G.welded(q); e=np.sort(np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1); u,cn=np.unique(e,axis=0,return_counts=True)
    print(n,'inward',bad.sum(),'area share %.3f'%(m.area_faces[bad].sum()/m.area),'rim edges',(cn==1).sum(),'multi',(cn>2).sum())
    b=c[bad&(abs(c[:,2])<.1)&(c[:,0]<0)&(c[:,1]>.7)]; print('  back',len(b))
u=G.load('client/assets/garments/female_wide_trousers.glb'); t=trimesh.Trimesh(u['v'],u['f'],process=True); q=G.load('client/assets/garments/female_brocade_top.glb'); v=q['v']; s=(v[:,1]<.60)&(v[:,0]>.02)
pp,d,tt=G.nearest(t,v[s]); print('front vs trousers',np.percentile(np.einsum('ij,ij->i',v[s]-pp,t.face_normals[tt]),[1,10,30,50]).round(4)); tv=u['v']; print('trousers front x by y',[(y,round(tv[abs(tv[:,1]-y)<.01][:,0].max(),3)) for y in (.52,.54,.56,.58,.60)],'top',[(y,round(v[abs(v[:,1]-y)<.01][:,0].max(),3)) for y in (.54,.56,.58,.60)])
