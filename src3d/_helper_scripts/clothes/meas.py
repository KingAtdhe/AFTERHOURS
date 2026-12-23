import sys; sys.path.insert(0,'tools')
import numpy as np
from people_clothes import person
from people_fit import SOURCE
for who in ('female','male'):
    p=person(SOURCE/'build',who); v=p['v']; print(who,len(v),v.min(0).round(3),v.max(0).round(3))
    for y in np.arange(.5,.83,.02):
        q=v[abs(v[:,1]-y)<.008]; q=q[abs(q[:,2])<(.10 if y>.70 else .2)]
        print('  y%.2f x %.3f %.3f  z %.3f'%(y,q[:,0].min(),q[:,0].max(),abs(q[:,2]).max()))
    for z in (.10,.14,.2,.3,.36,.40):
        q=v[abs(abs(v[:,2])-z)<.008]; q=q[q[:,1]>.6]; print('  arm z%.2f y %.3f %.3f x %.3f %.3f'%(z,q[:,1].min(),q[:,1].max(),q[:,0].min(),q[:,0].max()))
