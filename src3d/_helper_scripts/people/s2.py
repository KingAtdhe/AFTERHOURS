from show import *
d=np.load('build/head.npz'); fresh(); o=add(d['v'],d['f'],(.8,.5,.35)); wire(o,.00012)
views('tpl',[(F,(0,.885,0),.13),(Q,(0,.89,0),.2),(S,(-.015,.895,0),.2)],1000,8)
