from show import *; from fit_garment import load
for w in('female','male'):
    fresh(); d=np.load(f'build/{w}_lo.npz'); s=load(f'/home/claude/wt/people/client/assets/avatars/{w}-avatar-mobile.glb')
    o=add(d['v'],d['f'],(.8,.5,.35)); wire(o,.0006); add(s['v'],s['f'],(.2,.4,.9,.3))
    views(f'over_{w}',[(F,(0,.5,0),1.05),(S,(0,.5,0),1.05),(T,(-.03,.5,.4),.24)])
