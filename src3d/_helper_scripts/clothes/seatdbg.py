import sys; sys.path.insert(0,'tools')
import fit_person as F, fit_garment as G, numpy as np
P=F.bodies(); p=P['female']; q=G.load('client/assets/garments/female_sequin_dress.glb')
S=G.pose(p['g'],'sit'); names=[p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]
J=np.linalg.inv(p["g"].acc(p["g"].j["skins"][0]["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1))[:,:,3]
for n in ('Hips','LeftUpLeg','LeftLeg','LeftFoot'):
    i=names.index('mixamorig:'+n); print(n,J[i].round(3),(S[i]@J[i]).round(3))
F.seat(q,p,'female',.575)
d=np.linalg.norm(q['sit'],axis=1); w=d.argsort()[-5:]; print(q['v'][w].round(3),q['sit'][w].round(3)); print(np.percentile(d,[50,75,90,97]).round(3))
