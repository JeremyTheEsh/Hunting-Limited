# The woods on the skyline, put together from the same trees the game draws up close
import numpy as np, cv2
from where import GAME,HERE
T=GAME+'/tex/'; A=cv2.imread(T+'faraway.png',cv2.IMREAD_UNCHANGED).astype(np.float32)/255; W,H=4096,768; R=np.random.default_rng(12); cw,ch=512,1024
SZ={0:(10.8,29.8),2:(8.6,26),4:(12.5,32.7),6:(8.4,23),12:(1.8,2),14:(2.3,3),16:(3.3,4.5),18:(3.3,3.5),20:(4.2,5.9),22:(5.1,9.6),24:(3.6,5.6),26:(5.1,7.9),28:(5,11.9),32:(14.3,25.2),34:(12.1,22.2),36:(10,20.1),38:(9,12.6)}
rgb=np.zeros((H,W,3),np.float32); al=np.zeros((H,W),np.float32); ppm=H*.90/33.; base=int(H*.955)
def put(c,x,s,tone,lift,mist):
    w,h=SZ[c]; k=c+int(R.integers(2)); im=A[(k//8)*ch:(k//8+1)*ch,(k%8)*cw:(k%8+1)*cw]; 
    if R.random()<.5: im=im[:,::-1]
    ww=max(4,int(w*s*ppm)); hh=max(6,int(h*s*ppm)); im=cv2.resize(im*np.dstack([im[...,3]]*3+[np.ones(im.shape[:2])]),(ww,hh),interpolation=cv2.INTER_AREA); y0=base-lift-hh; 
    for xo in(x-ww//2,x-ww//2-W,x-ww//2+W):
        a,b=max(0,xo),min(W,xo+ww); t=max(0,y0)
        if a>=b: continue
        q=im[t-y0:,a-xo:b-xo]; m=np.clip(q[...,3:]*1.25,0,1); c_=q[...,:3]*tone; g=c_.mean(-1,keepdims=True); c_=(c_*(1-mist)+mist*np.array([.40,.40,.40])*q[...,3:]); s_=np.s_[t:y0+hh,a:b]; rgb[s_]=rgb[s_]*(1-m)+np.minimum(c_*1.25,m*1.0); al[s_]=al[s_]*(1-m[...,0])+m[...,0]
pines=[0,2,4,6]; oaks=[32,34,36]; low=[22,20,26,24,16,38]
for row,(n,tone,mist,lift) in enumerate(((210,.85,.42,16),(190,.95,.24,8),(150,1.05,.08,0))):
    for i in range(n):
        x=int(R.uniform(0,W)); grove=np.sin(x/W*6.283*3+row)+.6*np.sin(x/W*6.283*7+1.3*row); c=pines[R.integers(4)] if grove+R.normal(0,.7)>.1 else oaks[R.integers(3)]; put(c,x,R.uniform(.62,1.02),tone*R.uniform(.85,1.15),lift,mist)
    for i in range(int(n*1.7)): put(low[R.integers(len(low))],int(R.uniform(0,W)),R.uniform(.9,1.6),tone*R.uniform(.75,1.2),lift,mist)
# nothing but more woods behind the trunks
yy=np.arange(H)[:,None]; edge=base-(9.5+2.2*np.sin(np.arange(W)/W*6.283*11)+1.5*np.sin(np.arange(W)/W*6.283*29))*ppm; back=np.clip((yy-edge[None])/26,0,1)
n=cv2.GaussianBlur(R.random((H,W)).astype(np.float32),(0,0),2.2); n=(n-n.mean())/n.std(); fill=np.dstack([.150+.02*n,.158+.022*n,.168+.022*n])*(1-.0*yy[...,None]/H); rgb=rgb+(1-al[...,None])*back[...,None]*fill; al=al+(1-al)*back
g=np.maximum(al[...,None],1e-3); col=rgb/g; bot=int(H*.955); col[bot:]=np.array([.13,.17,.21]); al[bot:]=1
# spread colour under the clear parts so the edges don't pick up black
bl=cv2.GaussianBlur(rgb,(0,0),6)/np.maximum(cv2.GaussianBlur(al,(0,0),6),1e-3)[...,None]; col=np.where(al[...,None]>.15,col,bl); cv2.imwrite(T+'treeline.png',np.uint8(np.clip(np.dstack([col,al]),0,1)*255))
# berries: fewer and duller. Twigs: thick enough to survive being drawn small
h=cv2.imread(HERE+'/holly_13.png',cv2.IMREAD_UNCHANGED).astype(np.float32); red=(h[...,2]>h[...,1]*1.5)&(h[...,3]>60)&(h[...,2]>70); red=cv2.dilate(red.astype(np.uint8),np.ones((3,3)))>0; keep=cv2.resize((R.random((9,9))<.30).astype(np.uint8),(h.shape[1],h.shape[0]),interpolation=cv2.INTER_NEAREST)>0
h[red&~keep,:3]=np.array([22,44,30]); h[red&keep,:3]=h[red&keep,:3]*[.6,.6,.5]; cv2.imwrite(T+'holly.png',np.uint8(h))
b=cv2.imread(HERE+'/bare_13.png',cv2.IMREAD_UNCHANGED); a=b[...,3]; k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(3,3)); d=cv2.dilate(b*(a[...,None]>40),k); a2=(cv2.GaussianBlur(cv2.dilate(a,k),(0,0),.6)*.62).astype(np.uint8); out=b.copy(); m=a<120; out[m,:3]=np.where(d[m,:3].sum(-1,keepdims=True)>0,d[m,:3],b[m,:3]); out[...,3]=np.maximum(a,a2); cv2.imwrite(T+'bare.png',out)
