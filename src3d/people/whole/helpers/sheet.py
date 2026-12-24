from PIL import Image
import os,sys
L=sys.argv[2:]; o=Image.new('RGB',(280*7,421*((len(L)+6)//7)),'white')
for i,n in enumerate(L):
  p='/tmp/glam/look_%s.png'%n
  if os.path.exists(p) and os.path.getsize(p)>9999: o.paste(Image.open(p).convert('RGB').resize((280,421)),(i%7*280,i//7*421))
o.save(sys.argv[1],quality=85)
