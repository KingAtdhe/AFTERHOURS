from show import *; from fit_garment import load
from PIL import ImageDraw
b=load('raw/dec_people_heads_f1.glb'); v,f=b['v'],b['f']; fresh()
ims=[]
for sgn,d in ((1,(0,-1,0)),(-1,(0,1,0))):
    fresh(); k=(v[f][:,:,2]*sgn>0).all(1); add(v,f[k],(.8,.55,.42)); 
    shot(None,d,(0,0,.45),.8,'/tmp/people/x_.png',(1000,1000),8); im=Image.open('/tmp/people/x_.png').convert('RGB'); D=ImageDraw.Draw(im)
    for i in range(17):
        q=i*62.5; D.line([(q,0),(q,1000)],fill=(120,120,120)); D.line([(0,q),(1000,q)],fill=(120,120,120)); D.text((q+1,1),'%.2f'%((-.4+i*.05)*sgn),fill=(0,0,200)); D.text((1,q+1),'%.2f'%(.85-i*.05),fill=(0,0,200))
    ims.append(im)
c=Image.new('RGB',(2000,1000)); c.paste(ims[0],(0,0)); c.paste(ims[1],(1000,0)); c.save('side.png')
