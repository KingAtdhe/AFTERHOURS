# paints the skinned mesh with stretched triangles in red: id clip k ...
import sys; sys.path.insert(0,'/tmp/def')
from an import load,pose
import numpy as np
from PIL import Image,ImageDraw
def draw(id,clip,side=0,size=300,step=None):
    v,i,b,q,m,t=load(id); ks=[k for k,x in enumerate(t) if x[0]==clip]; ref=[k for k,x in enumerate(t) if x[0]=='idle'][0]
    base=pose(v,b,q,m[ref]); r=np.stack([np.linalg.norm(base[i[:,a]]-base[i[:,c]],axis=1) for a,c in((0,1),(1,2),(2,0))],1)
    best=None
    for k in ks:
        x=pose(v,b,q,m[k]); l=np.stack([np.linalg.norm(x[i[:,a]]-x[i[:,c]],axis=1) for a,c in((0,1),(1,2),(2,0))],1); bad=((l>r*2.2)&(l>.028)).any(1)
        s=(l-r)[bad].sum()
        if best is None or s>best[0]: best=(s,x,bad)
    s,x,bad=best; n=np.cross(x[i[:,1]]-x[i[:,0]],x[i[:,2]]-x[i[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    out=[]
    for ang in (side,side+90):
        a=np.radians(ang); R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); y=x@R.T; ny=n@R.T
        c=(y.min(0)+y.max(0))/2; h=max((y.max(0)-y.min(0))[:2])*1.08; p=np.stack([(y[:,0]-c[0])/h*size+size/2,size/2-(y[:,1]-c[1])/h*size],1); z=y[i].mean(1)[:,2]; im=Image.new('RGB',(size,size),(225,225,230)); d=ImageDraw.Draw(im)
        for f in np.argsort(z):
            g=int(70+150*abs(ny[f]@np.array([.3,.5,.8]))); d.polygon([tuple(p[j]) for j in i[f]],fill=(235,40,40) if bad[f] else (g,g,g+8))
        d.text((4,4),'%s %s %.1f'%(id,clip.split('/')[-1],s),fill=(0,0,0)); out.append(im)
    return out
if __name__=='__main__':
    L=[a.split(':') for a in sys.argv[2:]]; ims=[im for a in L for im in draw(*a)]; c=6; W=Image.new('RGB',(c*300,-(-len(ims)//c)*300))
    for k,im in enumerate(ims): W.paste(im,((k%c)*300,(k//c)*300))
    W.save(sys.argv[1],quality=80)
