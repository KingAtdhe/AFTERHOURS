from show import *; from eyecap import cap
d=np.load('build/heads.npz'); b=np.load('build/body.npz'); ims=[]
for n,w,y in (('asi','female',.88),('female','female',.88),('male','male',.835)):
    fresh(); add(d['v_'+n],d['f'],(.8,.5,.35)); add(b[w],b['f'],(.8,.55,.4))
    for e in 'RL': V,F_,_=cap(d['v_'+n],{'eye'+e:d['r_eye'+e]},d[f'ball_{n}_{e}'],e); add(V,F_,(.9,.9,.9))
    views('b_'+n,[(F,(0,y,0),.24),((1,1,.1),(0,y,0),.24)],640,8); ims.append(Image.open(f'b_{n}.png'))
c=Image.new('RGB',(1920,1280)); [c.paste(x.crop((k*640,0,k*640+640,640)),(i*640,k*640)) for i,x in enumerate(ims) for k in (0,1)]; c.save('hb.png')
