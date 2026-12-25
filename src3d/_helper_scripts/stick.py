import sys; sys.path.insert(0,'/home/claude/afterhours/tools')
import numpy as np, cv2
from natural import Source
N="walk_w walk_m run_w run_m lively_w lively_m listen_wait wave_clap laugh_cheer think_point dance_groove dance_hiphop dance_latin spar knockdown p_clap p_cheer p_laugh p_look p_hit p_wave".split()
F='/home/claude/src3d/motion6/moves.glb'
B=[("Hips","Spine"),("Spine","Spine1"),("Spine1","Spine2"),("Spine2","Neck"),("Neck","Head")]+[(s+a,s+b) for s in("Left","Right") for a,b in(("Shoulder","Arm"),("Arm","ForeArm"),("ForeArm","Hand"),("Hand","HandMiddle1"),("UpLeg","Leg"),("Leg","Foot"),("Foot","ToeBase"))]
def draw(src,times,w=110,h=190,follow=True):
    out=[]
    for t in times:
        f=min(int(t*30),src.T-1); im=np.full((h,2*w,3),245,np.uint8); hip=src.at["Hips"][f]*[1,0,1] if follow else 0
        for a,b in B:
            for k,(ax,sg) in enumerate(((2,-1),(0,1))):   # front view (his right on the left), side view
                p=[(int(w*k+w/2+sg*(src.at[j][f]-hip)[ax]*170*.47/src.leg),int(h-14-src.at[j][f][1]*170*.47/src.leg)) for j in(a,b)]
                cv2.line(im,p[0],p[1],(40,40,200) if "Right" in a else (200,90,30) if "Left" in a else (40,40,40),2,cv2.LINE_AA)
        cv2.circle(im,(w//2,int(h-14-(src.at["Head"][f][1]+.1*src.leg/.47*.5)*170*.47/src.leg)),9,(40,40,40),1); cv2.putText(im,f"{t:.1f}",(3,11),0,.36,(0,0,0),1); out.append(im)
    return np.hstack(out)
if __name__=="__main__":
    rows=[]
    for n in sys.argv[2:]:
        i=N.index(n); s=Source(F,i).face(at=5); T=s.T/30; r=draw(s,np.linspace(.1,T-.1,12)); cv2.putText(r,n,(3,185),0,.5,(0,0,255),1); rows.append(r); H=s.at["Hips"]; print(n,"%.1f s"%T,"path x %.2f z %.2f"%(H[-1,0]-H[0,0],H[-1,2]-H[0,2]),"leg %.3f"%s.leg)
    cv2.imwrite(sys.argv[1],np.vstack(rows))
