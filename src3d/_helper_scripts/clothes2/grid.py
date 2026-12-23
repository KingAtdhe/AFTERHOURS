import sys; from PIL import Image
out,cols,*f=sys.argv[1:]; cols=int(cols); I=[Image.open(x) for x in f]; w,h=I[0].size
im=Image.new('RGB',(w*cols,h*-(-len(I)//cols)))
for i,x in enumerate(I): im.paste(x,((i%cols)*w,i//cols*h))
k=min(1,2000/max(im.size)); im.resize((int(im.width*k),int(im.height*k)),3).save(out)
