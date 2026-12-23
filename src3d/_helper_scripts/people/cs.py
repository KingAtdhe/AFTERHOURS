# cross sections of both bodies, to match them
import sys; sys.path.insert(0,'/home/claude/wt/people/tools'); import numpy as np
from fit_garment import load
S=load('/home/claude/wt/people/client/assets/avatars/female-avatar-mobile.glb'); G=load(sys.argv[1] if len(sys.argv)>1 else 'raw/dec_body_f.glb')
np.set_printoptions(precision=3,suppress=True)
print('heights: x range / z range (|z|<.17)')
for y in np.arange(.02,1.0,.04):
    r=[]
    for b in (S,G):
        v=b['v']; m=(abs(v[:,1]-y)<.004)&(abs(v[:,2])<.17)&(v[:,2]>0); p=v[m]; r+= [p[:,0].min(),p[:,0].max(),p[:,2].min(),p[:,2].max()] if len(p) else [np.nan]*4
    print('%.2f'%y,np.array(r))
print('arms')
for z in np.arange(.10,.49,.03):
    r=[]
    for b in (S,G):
        v=b['v']; m=(abs(v[:,2]-z)<.004)&(v[:,1]>.6); p=v[m]; r+=[p[:,0].min(),p[:,0].max(),p[:,1].min(),p[:,1].max()]  if len(p) else [np.nan]*4
    print('%.2f'%z,np.array(r))
