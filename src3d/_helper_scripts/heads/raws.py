import sys
from PIL import Image
n=sys.argv[1:]; o=Image.new('RGB',(1400,430*len(n)))
for i,k in enumerate(n):
    try: o.paste(Image.open(f'/tmp/style/raw_hair_{k}.png').crop((0,40,1400,470)),(0,i*430))
    except Exception as e: print(k,e)
o.save('/tmp/heads/two.png')
