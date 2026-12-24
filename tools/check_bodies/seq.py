import sys; sys.path.insert(0,'/tmp/def')
from an import *
from PIL import Image,ImageDraw
def strip(id,clips,out,s=120,ang=35,cols=2):
    v,i,b,q,m,t=load(id); a=np.radians(ang); R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); L=np.array([.3,.5,.8]); rows=-(-len(clips)//cols); W=Image.new('RGB',(cols*6*s,rows*s),(225,225,230)); i=i[::2] if len(i)>30000 else i
    r0=pose(v,b,q,m[0]); H=1.9; base=None
    ref=[k for k,x in enumerate(t) if x[0]=='idle'][0]; f=pose(v,b,q,m[ref]); y0=f[:,1].min(); h=(f[:,1].max()-y0); cx=f[:,0].mean(); cz=f[:,2].mean()
    for c,clip in enumerate(clips):
        for n,k in enumerate([k for k,x in enumerate(t) if x[0]==clip][:6]):
            y=pose(v,b,q,m[k])-np.array([cx,y0,cz]); nn=np.cross(y[i[:,1]]-y[i[:,0]],y[i[:,2]]-y[i[:,0]])@R.T; nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9); y=y@R.T
            keep=nn[:,2]>0; j=i[keep]; e=nn[keep]; p=np.stack([s/2+y[:,0]/h*s*.72,s*.97-y[:,1]/h*s*.76],1); im=Image.new('RGB',(s,s),(225,225,230)); d=ImageDraw.Draw(im); d.line([(0,s*.97),(s,s*.97)],fill=(150,150,160))
            for g in np.argsort(y[j].mean(1)[:,2]): z=int(60+165*abs(e[g]@L)/.99); d.polygon([tuple(p[u]) for u in j[g]],fill=(min(z,255),)*3)
            if n==0: d.text((2,2),clip.split('/')[-1],fill=(200,0,0))
            W.paste(im,(((c%cols)*6+n)*s,(c//cols)*s))
    W.save(out,quality=82)
if __name__=='__main__': strip(sys.argv[2],sys.argv[3:],sys.argv[1])
