from veg import *; import sys
P=RAW+'/ph/'; R=np.random.default_rng(3)
def rd(p): return cv2.cvtColor(cv2.imread(p),cv2.COLOR_BGR2RGB).astype(np.float32)/255
def out(name,c,h,n,r):
    cv2.imwrite(T+name+'.png',cv2.cvtColor(np.uint8(np.clip(np.dstack([c,h]),0,1)*255+.5),cv2.COLOR_RGBA2BGRA),[cv2.IMWRITE_PNG_COMPRESSION,6]); cv2.imwrite(T+name+'_n.png',cv2.cvtColor(np.uint8(np.clip(np.dstack([n[...,0],n[...,1],r]),0,1)*255+.5),cv2.COLOR_RGB2BGR),[cv2.IMWRITE_PNG_COMPRESSION,6])
def grade(c,sat,gain,tint): l=(c@np.array([.3,.587,.114],np.float32))[...,None]; return np.clip((l+(c-l)*sat)*gain*np.array(tint,np.float32),0,1)
# pine straw, 2.4 m across: bundles of three rust-brown needles, a few green, oak leaves, twigs and cone scales
g=G(); S=2.4; COL=[(.42,.255,.15),(.47,.30,.18),(.36,.215,.13),(.52,.36,.235),(.30,.185,.12),(.40,.32,.24)]
def strew(p,ang,L,w,c,z,tilt,curve,k=6):
    d=np.array([math.cos(ang),math.sin(ang),0]); s=np.array([-d[1],d[0],0]); pts=[p+d*L*t+s*curve*L*t*t+np.array([0,0,z+tilt*L*t]) for t in np.linspace(0,1,k)]
    for ox in(0,S):
        for oy in(0,S):
            q=np.array(pts); q[:,0]+=ox-(S if p[0]>S/2 else 0); q[:,1]+=oy-(S if p[1]>S/2 else 0)
            if q[:,0].max()<-.02 or q[:,0].min()>S+.02 or q[:,1].max()<-.02 or q[:,1].min()>S+.02: continue
            ribbon(g,q,w*np.array([1,1,1,.95,.8,.3])[:k],c)
N=17000
for i in range(N):
    p=np.array([R.uniform(0,S),R.uniform(0,S),0]); a=R.uniform(0,6.283); f=i/N; c=np.clip(np.array(COL[R.integers(6)])*(.38+.72*f)*(1+R.normal(0,.12)),0,1)
    if R.random()<.012: c=np.array((.22,.27,.12))
    z=.012*f+R.uniform(0,.006); cu=R.normal(0,.28)
    for j in range(3): strew(p,a+R.normal(0,.07),R.uniform(.12,.20),.00085,c*(1+R.normal(0,.06)),z+.0006*j,R.normal(0,.03),cu+R.normal(0,.05))
for i in range(150): p=np.array([R.uniform(0,S),R.uniform(0,S),0]); strew(p,R.uniform(0,6.283),R.uniform(.06,.34),R.uniform(.0015,.0045),np.array((.33,.27,.22))*R.uniform(.7,1.2),.016,0,R.normal(0,.12))
c,a,n=bake(g,(0,0,S,S),2048,2048,2); base=grade(cv2.resize(rd(P+'forest_ground_04/Diffuse.jpg'),(2048,2048)),.7,.45,(1.05,.92,.80)); c=np.where(a[...,None]>.02,c*a[...,None]+base*(1-a[...,None]),base)
# a few photographed leaves on top
import tex2 as X; X.rng=np.random.default_rng(8); b=c[...,::-1].copy().astype(np.float32); nn=(n[...,::1]*a[...,None]).astype(np.float32); nn[...,2]=np.maximum(nn[...,2],.5); h=np.clip(.30+.4*a,0,1).astype(np.float32)
for i in range(120): s=X.oak[R.integers(len(X.oak))] if R.random()<.7 else X.bee[R.integers(len(X.bee))]; X.put(b,None,nn,h,s,R.integers(2048),R.integers(2048),R.uniform(60,115),R.uniform(0,6.28),R.choice([-1,1]),R.uniform(.5,1),R.uniform(.6,.95),.4,z=.6)
c=b[...,::-1]; lum=c.mean(-1); h=np.clip(.5+(lum-cv2.GaussianBlur(lum,(0,0),20))*2.6,0,1); nn=nz(nn)
c=np.clip(c*np.array([1.0,.93,.88]),0,1); out('straw',c,h,nn*.5+.5,np.full(h.shape,.9)); print('straw mean',c.mean((0,1)))
for nme,src,sz,args in(('sand','forrest_sand_01',1024,(.75,.72,(1.02,.97,.90))),('mud','brown_mud_leaves_01',1024,(.7,.50,(1.0,.95,.90)))):
    c=grade(cv2.resize(rd(P+src+'/Diffuse.jpg'),(sz,sz),interpolation=cv2.INTER_AREA),*args); n=cv2.resize(rd(P+src+'/nor_gl.jpg'),(sz,sz),interpolation=cv2.INTER_AREA); h=cv2.resize(rd(P+src+'/Displacement.jpg'),(sz,sz))[...,0]; r=cv2.resize(rd(P+src+'/Rough.jpg'),(sz,sz))[...,0]; out(nme,c,h,n,r); print(nme,c.mean((0,1)))
c=rd(P+'pine_bark/Diffuse.jpg'); print('pinebark',c.mean((0,1)),c.shape); c=grade(cv2.resize(c,(1024,1024),interpolation=cv2.INTER_AREA),.75,.80,(1.0,.97,.95)); save('pinebark',c); n=cv2.resize(rd(P+'pine_bark/nor_gl.jpg'),(1024,1024),interpolation=cv2.INTER_AREA); cv2.imwrite(T+'pinebark_n.png',cv2.cvtColor(np.uint8(np.dstack([n[...,0],n[...,1],cv2.resize(rd(P+'pine_bark/Rough.jpg'),(1024,1024))[...,0]])*255),cv2.COLOR_RGB2BGR))
v=[cv2.resize(cv2.imread(T+k+'.png')[...,:3],(700,700),interpolation=cv2.INTER_AREA) for k in('straw','sand','mud','pinebark')]; cv2.imwrite(TMP+'/ground.jpg',np.hstack(v)); cv2.imwrite(TMP+'/straw.jpg',cv2.imread(T+'straw.png')[:900,:900,:3])
