from PIL import Image, ImageDraw, ImageFont
import glob
f=ImageFont.truetype(glob.glob('/usr/share/fonts/**/DejaVuSans-Bold.ttf',recursive=True)[0],30)
a=Image.open('/root/.claude/uploads/c2ae5217-dc3d-58fc-9a7d-ab252dbbedad/d1511add-image.jpg').convert('RGB').crop((960,20,1330,710)).resize((480,895))
b=Image.open('/tmp/heads/z_malebody.png').convert('RGB'); c=Image.open('/tmp/heads/z_femalebody.png').convert('RGB'); r=Image.open('/tmp/heads/rand1.png').crop((0,0,1560,400)).resize((1500,385)); h=Image.open('/tmp/heads/hug.png').resize((1500,300))
o=Image.new('RGB',(1500,1750),(16,19,29)); d=ImageDraw.Draw(o)
for i,(im,t) in enumerate(((a,'Before (your screenshot)'),(b.crop((800,20,1170,710)).resize((480,895)),'New: man'),(c.crop((800,20,1170,710)).resize((480,895)),'New: woman'))): o.paste(im,(10+i*500,60)); d.text((20+i*500,14),t,font=f,fill=(213,255,97))
d.text((20,970),'Other people and body types',font=f,fill=(213,255,97)); o.paste(r,(0,1016)); d.text((20,1408),'Together',font=f,fill=(213,255,97)); o.paste(h,(0,1450)); o.save('/tmp/bodies/before_after.png')
