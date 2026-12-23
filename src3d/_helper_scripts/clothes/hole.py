import sys; sys.path.insert(0,'tools')
import fit_person as F, fit_garment as G, numpy as np, trimesh
q=F.load('/home/claude/src3d/clothes/dec_sequin_dress.glb'); r=dict(F.RECIPES['sequin_dress']); r['ymap']=tuple(zip(*r['ymap']))
P=F.bodies(); her=P['female']; body=trimesh.Trimesh(her['v'],her['f'],process=False)
G.place(q,r)
def see(t):
    m=trimesh.Trimesh(q['v'],q['f'],process=False); Y,Z=np.meshgrid(np.linspace(.69,.75,13),np.linspace(-.04,.04,13)); o=np.column_stack([np.full(Y.size,.4),Y.ravel(),Z.ravel()]); loc,ray,_=m.ray.intersects_location(o,np.tile([-1.,0,0],(len(o),1)),multiple_hits=False); print(t,'front hits',(loc[:,0]>.02).sum(),'of 169')
see('placed'); G.drop_unseen(q,.06); see('unseen'); G.drop_lining(q,body,.77,20); see('lining'); F.one_skin(q,body,.05); see('one skin')
