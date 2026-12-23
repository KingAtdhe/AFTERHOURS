import numpy as np
from PIL import Image,ImageDraw
o=Image.new('RGB',(2000,1000),'white')
for i,n in enumerate(('heads_uv','body_uv')):
    u=np.load(f'/tmp/people/build/{n}.npz')['uv']; d=ImageDraw.Draw(o)
    for t in u: d.polygon([(i*1000+a*1000,1000-b*1000) for a,b in t],outline=(0,0,0),fill=(230,200,180))
o.save('/tmp/people/uv.png')
