import sys,numpy as np; from PIL import Image
for n in sys.argv[1:]:
    a=np.asarray(Image.open(f'/home/claude/afterhours/client/assets/garments/{n}_basecolor.jpg').convert('RGB')).reshape(-1,3).astype(float)
    q=(a//24).astype(int); k,i,c=np.unique(q,axis=0,return_inverse=True,return_counts=True); i=i.ravel(); o=c.argsort()[::-1][:4]
    print(n,'median','%02x%02x%02x'%tuple(np.median(a,0).astype(int)),[('%02x%02x%02x'%tuple(a[i==x].mean(0).astype(int)),round(c[x]/len(a),2)) for x in o])
