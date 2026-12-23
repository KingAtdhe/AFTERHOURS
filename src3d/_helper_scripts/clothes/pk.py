import sys; sys.path.insert(0,'tools')
import fit_garment as G, numpy as np, trimesh
from PIL import Image
q=G.load('client/assets/garments/female_flannel_shirt.glb'); m=trimesh.Trimesh(q['v'],q['f'],process=False)
im=np.asarray(Image.open('client/assets/garments/flannel_shirt_basecolor.jpg').convert('RGB')).astype(int)
Y,Z=np.meshgrid(np.linspace(.70,.77,29),np.linspace(-.09,.09,61),indexing='ij'); o=np.column_stack([np.full(Y.size,.4),Y.ravel(),Z.ravel()])
loc,ray,tri=m.ray.intersects_location(o,np.tile([-1.,0,0],(len(o),1)),multiple_hits=False)
b=np.nan_to_num(trimesh.triangles.points_to_barycentric(m.triangles[tri],loc)); uv=np.einsum('ij,ijk->ik',b,q['uv'][q['f'][tri]])%1; c=im[(uv[:,1]*1024).astype(int).clip(0,1023),(uv[:,0]*1024).astype(int).clip(0,1023)]
g=np.full(Y.size,'?'); g[ray]=np.where(loc[:,0]<0,'H',np.where(c.min(1)>185,'w','.')); print('\n'.join(''.join(r) for r in g.reshape(Y.shape)[::-1]))
w=(c.min(1)>185)&(Y.ravel()[ray]>.728)&(Y.ravel()[ray]<.75)&(abs(Z.ravel()[ray]+.055)<.02)
import collections
for t,n in collections.Counter(tri[w]).most_common(6):
    T=m.triangles[t]; u=q['uv'][q['f'][t]]; A=np.linalg.norm(np.cross(T[1]-T[0],T[2]-T[0])); a=abs((u[1]-u[0])[0]*(u[2]-u[0])[1]-(u[1]-u[0])[1]*(u[2]-u[0])[0]); print(t,n,'3d %.6f uv %.7f ratio %.0f'%(A,a,A/max(a,1e-9)),T.mean(0).round(3),(u*1024).round(0).tolist())
t2=q['uv'][q['f']]; d1,d2=t2[:,1]-t2[:,0],t2[:,2]-t2[:,0]; r=m.area_faces*2/np.maximum(abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]),1e-9); print('median ratio',np.median(r))
