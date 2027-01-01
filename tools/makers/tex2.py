# Photo textures -> game textures. Sources: ambientCG and Poly Haven, both CC0.
import numpy as np, cv2, math, sys, os
from where import GAME,RAW,TMP
rng=np.random.default_rng(5); T=GAME+'/tex/'; A=RAW+'/acg2/'; P=RAW+'/ph/'
def rd(p): 
    i=cv2.imread(p,cv2.IMREAD_COLOR); assert i is not None,p; return i.astype(np.float32)/255
def acg(n,k): return rd(f'{A}{n}/{n}_2K-JPG_{k}.jpg')
def wr(n,i): cv2.imwrite(T+n+'.png',np.uint8(np.clip(i,0,1)*255+.5),[cv2.IMWRITE_PNG_COMPRESSION,4]); print(n,i.shape)
def grade(i,sat=1.,gain=1.,tint=(1,1,1),gam=1.):   # tint is r,g,b
    l=i@np.array([.114,.587,.299],np.float32); o=l[...,None]+(i-l[...,None])*sat; return np.clip(o,0,1)**gam*gain*np.array(tint[::-1],np.float32)
def sprites(n,big=False):
    c=acg(n,'Color'); a=acg(n,'Opacity')[...,0]; nr=acg(n,'NormalGL'); m=cv2.morphologyEx(np.uint8(a>.4),cv2.MORPH_CLOSE,np.ones((9,9)))
    k,l,s,_=cv2.connectedComponentsWithStats(m); o=[]
    for i in range(1,k):
        x,y,w,h,ar=s[i]
        if ar<3000 or min(w,h)<20: continue
        q=slice(max(y-3,0),y+h+3),slice(max(x-3,0),x+w+3); al=a[q]*(l[q]==i); o.append(np.dstack([c[q],al,nr[q]]))
    print(n,len(o),[x.shape[:2] for x in o][:16]); return o
oak=sprites('LeafSet030'); bee=sprites('LeafSet011')
def bleed(c,a,r=9):
    m=(a>.35).astype(np.float32); o=c.copy()
    for s in (3,r,r*4): 
        w=cv2.GaussianBlur(m,(0,0),s); b=cv2.GaussianBlur(c*m[...,None],(0,0),s)/np.maximum(w,1e-4)[...,None]; o=np.where((m[...,None]>0)|((o.sum(-1,keepdims=True)>0)&(m[...,None]<0)),o,np.where(w[...,None]>1e-3,b,o))
        m2=(w>1e-3); 
    return o
def put(dst,dal,dn,dh,s,cx,cy,L,ang,flipx=1,curl=1.,gain=1.,shadow=.5,z=0,wrap=True,tilt=0):
    """lay a photographed leaf on the canvas, with its shadow"""
    H,W=dst.shape[:2]; h,w=s.shape[:2]; k=L/max(h,w); ca,sa=math.cos(ang)*k,math.sin(ang)*k; R=int(L*.75)+6
    M=np.array([[ca*flipx,-sa*curl,0],[sa*flipx,ca*curl,0]],np.float32); M[:,2]=np.array([R,R])-M[:,:2]@np.array([w/2,h/2])
    sm=cv2.warpAffine(cv2.GaussianBlur(s,(0,0),max(.01,.45/k-.3)) if k<.6 else s,M,(2*R,2*R),flags=cv2.INTER_LINEAR); al=sm[...,3]; sh=cv2.GaussianBlur(np.roll(al,(3,2),(0,1)),(0,0),2.6)*shadow
    x0,y0=int(cx)-R,int(cy)-R; ix=np.arange(x0,x0+2*R); iy=np.arange(y0,y0+2*R)
    if wrap: ix%=W; iy%=H; sel=None
    else:
        kx=(ix>=0)&(ix<W); ky=(iy>=0)&(iy<H); ix=ix[kx]; iy=iy[ky]; sm=sm[ky][:,kx]; al=al[ky][:,kx]; sh=sh[ky][:,kx]
        if not len(ix) or not len(iy): return
    g=np.ix_(iy,ix); d=dst[g]; d*= (1-sh*(1-al))[...,None]; dst[g]=d*(1-al[...,None])+sm[...,:3]*gain*al[...,None]
    if dal is not None: dal[g]=np.maximum(dal[g],al)
    if dn is not None:
        n=sm[...,4:]*2-1; n=n[...,::-1]; nx=n[...,0]*flipx*math.cos(ang)+n[...,1]*math.sin(ang)+rng.normal(0,.16); ny=-n[...,0]*flipx*math.sin(ang)+n[...,1]*math.cos(ang)+rng.normal(0,.16); q=np.dstack([nx,ny,np.maximum(n[...,2],.3)]); dn[g]=dn[g]*(1-al[...,None])+q*al[...,None]
    if dh is not None: dh[g]=dh[g]*(1-al)+(z+.12*sm[...,:3].mean(-1))*al
def pn(sz,octs,base=4,pers=.55):
    o=np.zeros((sz,sz),np.float32); a=1
    for k in range(octs):
        g=rng.random((base*2**k,)*2).astype(np.float32); g=np.pad(g,2,'wrap'); f=sz/(base*2**k); b=cv2.resize(g,None,fx=f,fy=f,interpolation=cv2.INTER_CUBIC); q=int(2*f); o+=a*b[q:q+sz,q:q+sz]; a*=pers
    return (o-o.min())/(o.max()-o.min())
def packn(n,rough): n=n/np.linalg.norm(n,axis=-1,keepdims=True); return np.dstack([rough,n[...,1]*.5+.5,n[...,0]*.5+.5])      # b=rough g=ny r=nx
def seam(i,b=160):   # make a tile wrap by cross-fading its edges
    S=i.shape[0]; t=np.clip(np.arange(b)/b,0,1).astype(np.float32); j=i.copy(); r=np.roll(i,S//2,1); w=np.zeros(S,np.float32); w[:b]=1-t; w[-b:]=t; return i*(1-w[None,:,None])+r*w[None,:,None]
if "ground" in sys.argv:
    # --- oak litter, 2.6 m across
    S=2048; b=grade(acg('Ground011','Color'),.95,.62,(1.10,.96,.80)); n0=acg('Ground011','NormalGL')*2-1; n=n0[...,::-1].copy(); h=acg('Ground011','Displacement')[...,0]*.3
    lb=grade(acg('Ground011','Color'),.95,.64,(1.08,.95,.80)); rb=acg('Ground011','Roughness')[...,0]; wr('litter',np.dstack([lb,acg('Ground011','Displacement')[...,0]])); wr('litter_n',packn(n0[...,::-1],rb))
    N=5600
    for i in range(N):
        s=oak[rng.integers(len(oak))] if rng.random()<.86 else bee[rng.integers(len(bee))]; t=i/N
        put(b,None,n,h,s,rng.integers(S),rng.integers(S),rng.uniform(62,122),rng.uniform(0,6.28),rng.choice([-1,1]),rng.uniform(.5,1),rng.uniform(.55,1.08)*(.60+.40*t),.40,z=.3+.6*t)
    ao=np.clip(.62+.55*(h-cv2.GaussianBlur(h,(0,0),14)+.18)/.36,.5,1.08); b*=ao[...,None]*(.86+.28*pn(S,3,3))[...,None]
    wr('litter2',np.dstack([grade(b,.62,1.12,(1.02,.99,.93)),np.clip(h,0,1)])); wr('litter2_n',packn(n,np.full((S,S),.86,np.float32)))
    # --- field
    g=grade(acg('Grass004','Color'),.72,1.10,(1.12,.98,.72)); g2=grade(acg('Ground013','Color'),.8,.9,(1.1,1.0,.74)); m=np.clip((pn(S,4,3)-.52)*5,0,1)[...,None]; f=grade(g*(1-m*.55)+g2*m*.55,.72,.74,(1.06,.99,.86))
    wr('turf',cv2.resize(np.dstack([f,acg('Grass004','Displacement')[...,0]]),(1024,1024),interpolation=cv2.INTER_AREA)); wr('turf_n',cv2.resize(packn((acg('Grass004','NormalGL')*2-1)[...,::-1],acg('Grass004','Roughness')[...,0]),(1024,1024),interpolation=cv2.INTER_AREA))
    # --- barks: r,g,b + height is not needed; normal + roughness packed
    def bark(name,c,nn,r,gr,sz=1024): wr(name,cv2.resize(grade(c,*gr),(sz,sz),interpolation=cv2.INTER_AREA)); wr(name+'_n',cv2.resize(packn((nn*2-1)[...,::-1],r[...,0]),(sz,sz),interpolation=cv2.INTER_AREA))
    w=P+'bark_willow_02/'; bark('bark',rd(w+'Diffuse.jpg'),rd(w+'nor_gl.jpg'),rd(w+'Rough.jpg'),(.55,.72,(1.0,.97,.92)))
    bark('bark2',acg('Bark007','Color'),acg('Bark007','NormalGL'),acg('Bark007','Roughness'),(.12,.74,(1.03,.99,.94)))
    bark('bark3',acg('Bark001','Color'),acg('Bark001','NormalGL'),acg('Bark001','Roughness'),(.6,.66,(1.03,.98,.92)))
    bark('bark4',acg('Bark012','Color'),acg('Bark012','NormalGL'),acg('Bark012','Roughness'),(.30,.70,(1.06,.98,.90)))
# --- single leaves for the ones lying loose: 4x4 atlas
at=np.zeros((1024,1024,3),np.float32); aa=np.zeros((1024,1024),np.float32); ls=oak[:13]+bee[:3]
for i in range(16):
    s=ls[i%len(ls)]; h,w=s.shape[:2]
    if h>w: s=np.ascontiguousarray(np.rot90(s,axes=(0,1))); h,w=s.shape[:2]
    k=min(236/w,236/h); q=cv2.resize(np.ascontiguousarray(s[...,:4]),(int(w*k),int(h*k)),interpolation=cv2.INTER_AREA); y=(i//4)*256+128-q.shape[0]//2; x=(i%4)*256+128-q.shape[1]//2; at[y:y+q.shape[0],x:x+q.shape[1]]=q[...,:3]; aa[y:y+q.shape[0],x:x+q.shape[1]]=q[...,3]
wr('leaves',np.dstack([bleed(grade(at,.72,.95),aa),aa]))
# --- sprays of leaves still hanging on the twig
def spray(name,sp,num,Lr,sc,seed,gain=1.,stem=10):
    global rng; rng=np.random.default_rng(seed); S=1024; c=np.full((S,S,3),.0,np.float32); a=np.zeros((S,S),np.float32); ends=[]
    def tw(x,y,an,l,w,d):
        x2=x+l*math.cos(an); y2=y+l*math.sin(an); p=(int(x*16),int(y*16)),(int(x2*16),int(y2*16)); col=(.16,.19,.22); cv2.line(c,*p,col,max(1,int(w)),cv2.LINE_AA,4); cv2.line(a,*p,1.,max(1,int(w)),cv2.LINE_AA,4); ends.append((x2,y2,an))
        if d:
            for s in(-1,1): tw(x2,y2,an+s*rng.uniform(.25,.7)+.1*rng.normal(),l*rng.uniform(.6,.86),w*.74,d-1)
    tw(S*.5,S*.985,-math.pi/2,S*.25,stem,4)
    for i in range(num):
        x,y,an=ends[rng.integers(3,len(ends))]; L=rng.uniform(*Lr); q=an+rng.uniform(-1.1,1.1)+rng.choice([0,0,.9,-.9]); x+=math.cos(q)*L*.45; y+=math.sin(q)*L*.45; s=sp[rng.integers(len(sp))]
        if s.shape[0]>s.shape[1]: s=np.ascontiguousarray(np.rot90(s))
        put(c,a,None,None,s,min(max(x,L*.55),S-L*.55),min(max(y,L*.55),S-L*.3),L,q+(math.pi if rng.random()<.5 else 0),1,rng.uniform(.35,1),rng.uniform(.55,1.05)*gain,.35,wrap=False)
    cc=c/np.maximum(a,.25)[...,None]*(a[...,None]<.99)+c*(a[...,None]>=.99); wr(name,cv2.resize(np.dstack([bleed(grade(cc,*sc),a),a]),(1024,1024)))
spray('oakleaf',oak,40,(110,185),(.72,.92),21); spray('beechleaf',bee,64,(80,135),(.62,1.15,(1.12,1.0,.80)),22,1.1); spray('twigs',oak,4,(110,150),(.9,.8),23)
spray('briar',bee+oak[:4],34,(44,84),(.45,.95,(1.0,.96,.88)),24,1.,4)
if os.path.exists(TMP+'/fir.png'):      # a picture of the Poly Haven fir_sapling. The game has not used cedar.png since 1.1, so it can be left out
    f=cv2.imread(TMP+'/fir.png',-1).astype(np.float32)/255; al=f[...,3]; c=np.where(al[...,None]>.02,f[...,:3]/np.maximum(al[...,None],.02),0); wr('cedar',np.dstack([bleed(grade(c,.62,.62,(1.05,1.0,.78)),al),np.clip(al*1.25,0,1)]))
# --- grass blades straightened out: 8 dry strips
bl=sprites('Foliage001'); bl=[b for b in bl if b.shape[0]>b.shape[1]*3]; heads=[h for h in sprites('Foliage002') if h.shape[0]>h.shape[1]*2]
def dry(s,pal,rough=.5):
    l=s[...,:3]@np.array([.114,.587,.299],np.float32); m=l[s[...,3]>.5]; l=np.clip((l-m.mean())/(m.std()+1e-3)*.16+1,.4,1.6); return np.dstack([np.array(pal[::-1],np.float32)[None,None]*l[...,None]*(1-rough*.0),s[...,3]])
PAL=[(.64,.53,.34),(.56,.45,.28),(.70,.60,.41),(.50,.41,.25),(.46,.45,.22),(.60,.51,.31),(.38,.40,.18),(.52,.42,.27)]
def bez(t,p): return (1-t)**3*p[0]+3*(1-t)**2*t*p[1]+3*(1-t)*t*t*p[2]+t**3*p[3]
def bend(c,a,s,pts,w0,n=14,gain=1.):
    """draw a straight blade picture along a curve, root first"""
    h,w=s.shape[:2]; pts=np.array(pts,float); q=[bez(t,pts) for t in np.linspace(0,1,n+1)]; H,W=a.shape
    def side(i): d=q[min(i+1,n)]-q[max(i-1,0)]; d/=np.linalg.norm(d)+1e-6; return np.array([-d[1],d[0]])*w0/2
    for i in range(n):
        A,B=q[i],q[i+1]; na,nb=side(i),side(i+1); d=np.array([A-na,A+na,B+nb,B-nb],np.float32); y0,y1=h*(1-i/n),h*(1-(i+1)/n); src=np.array([[w,y0],[0,y0],[0,y1],[w,y1]],np.float32)
        mn=np.floor(d.min(0)-2).astype(int); mx=np.ceil(d.max(0)+2).astype(int); mn=np.maximum(mn,0); mx=np.minimum(mx,[W,H])
        if (mx-mn<=0).any(): continue
        M=cv2.getPerspectiveTransform(src,(d-mn).astype(np.float32)); r=cv2.warpPerspective(s[...,:4],M,tuple(int(v) for v in mx-mn),flags=cv2.INTER_AREA); mk=cv2.fillConvexPoly(np.zeros(r.shape[:2],np.float32),np.int32((d-mn)*16),1.,cv2.LINE_AA,4); al=r[...,3]*mk
        z=slice(mn[1],mx[1]),slice(mn[0],mx[0]); g=gain*(.42+.58*min(1,(i+.5)/n*2.4)); c[z]=c[z]*(1-al[...,None])+r[...,:3]*g*al[...,None]; a[z]=np.maximum(a[z],al)
def tuft(name,W,H,num,hr,w,pals,seed,fan=1.,hd=0,spread=.16,sc=2,out=None):
    global rng; rng=np.random.default_rng(seed); c=np.zeros((H*sc,W*sc,3),np.float32); a=np.zeros((H*sc,W*sc),np.float32); W2,H2=W*sc,H*sc
    for i in range(num):
        u=rng.normal(0,spread); x=(.5+u*.7)*W2; h=rng.uniform(*hr)*H2*(1-.6*min(1,abs(u)*2)); b=(u*1.6*fan+rng.normal(0,.13))*h*.9; tx=min(max(x+b,8),W2-8); droop=rng.uniform(0,.30)*h*(abs(b)/h); p=[(x,H2+2),(x+(tx-x)*.12,H2-h*.45),(x+(tx-x)*.5,H2-h*.92),(tx,H2-h+droop)]
        if hd and rng.random()<hd: s=heads[rng.integers(len(heads))]; k=dry(s,(.62,.50,.32)); bend(c,a,k,p,h*.13,18,rng.uniform(.8,1.1))
        else: bend(c,a,dry(bl[rng.integers(len(bl))],pals[rng.integers(len(pals))]),p,w*sc*rng.uniform(.7,1.3),14,rng.uniform(.7,1.1))
    cc=c/np.maximum(a,.3)[...,None]*(a[...,None]<.99)+c*(a[...,None]>=.99); o=np.dstack([bleed(cc,a),a]); wr(name,cv2.resize(o,out or (W,H),interpolation=cv2.INTER_AREA))
GR=[(.34,.38,.16),(.42,.42,.20),(.52,.46,.26),(.30,.35,.14),(.46,.42,.22)]
tuft('grass',1024,512,130,(.35,.97),9,GR+PAL[:2],31,1.5); tuft('tall',768,1024,85,(.40,.98),10,PAL,32,1.1,.22); tuft('golden',512,1024,26,(.6,.98),9,[(.52,.38,.22),(.60,.46,.28),(.46,.33,.19)],33,.9,.55,.11); tuft('wisp',1024,512,46,(.4,.98),8,PAL,34,1.9,0,.13)
# 8 strips for modelled blades
st=np.zeros((1024,512,3),np.float32)
for i in range(8):
    s=dry(bl[i%len(bl)],(1,1,1)); h,w=s.shape[:2]; col=np.zeros((1024,64,3),np.float32)
    for y in range(1024):
        r=s[int(y/1024*(h-1))]; k=np.where(r[:,3]>.5)[0]
        if len(k)<4: k=np.arange(w//2-2,w//2+2)
        col[y]=cv2.resize(r[k[0]:k[-1]+1,:3][None],(64,1),interpolation=cv2.INTER_AREA)[0]
    st[:,i*64:i*64+64]=cv2.GaussianBlur(col,(0,0),1.)
wr('blade',np.clip(st*.5,0,1))
