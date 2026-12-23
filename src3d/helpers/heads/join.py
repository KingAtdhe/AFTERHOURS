from PIL import Image
a,b=[Image.open(f'/tmp/heads/{k}.png') for k in 'pq']; o=Image.new('RGB',(1500,a.height+b.height)); o.paste(a,(0,0)); o.paste(b,(0,a.height)); o.save('/tmp/heads/two.png')
