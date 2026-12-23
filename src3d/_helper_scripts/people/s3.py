from show import *
d=np.load('build/heads.npz'); ims=[]
for n in ('asi','afr','female','base','male'):
    fresh(); add(d['v_'+n],d['f'],(.8,.5,.35))
    for e in 'RL':
        from eyecap import cap; V,F_,_=cap(d['v_'+n],{'eye'+e:d['r_eye'+e]},d[f'ball_{n}_{e}'],e); add(V,F_,(.9,.9,.9))
    y=.89 if n in('asi','afr','female') else .842
    views('h_'+n,[(F,(0,y,0),.17),(Q,(0,y,0),.19),(S,(-.015,y,0),.19)],480,8); ims.append(Image.open(f'h_{n}.png'))
c=Image.new('RGB',(1440,2400)); [c.paste(x,(0,i*480)) for i,x in enumerate(ims)]; c.save('heads.png')

im=c; o=Image.new('RGB',(1920,960))
for i,(r,k) in enumerate([(2,0),(3,0),(4,0),(1,1),(2,1),(3,1),(4,1),(4,2)]): o.paste(im.crop((k*480,r*480,k*480+480,r*480+480)),((i%4)*480,(i//4)*480))
o.save('/tmp/people/h2.png')