import sys, numpy as np; from PIL import Image
for n in sys.argv[1:]:
    a=np.asarray(Image.open(f'/home/claude/wt/style/client/assets/garments/{n}_basecolor.jpg')).reshape(-1,3); l=a.sum(1)>30; m=np.median(a[l],0).astype(int); print(n,'%02x%02x%02x'%tuple(m))
