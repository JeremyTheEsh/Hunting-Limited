import numpy as np, ctypes, cv2, math, os, sys
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import GAME,HERE,RAW,TMP,rast
L=ctypes.CDLL(rast()); FP=ctypes.POINTER(ctypes.c_float); IP=ctypes.POINTER(ctypes.c_int)
T=GAME+'/tex/'
def nz(v): v=np.asarray(v,float); return v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-9)
class G:                                   # geometry to be baked: 11 floats a vertex
    def __init__(s): s.v=[];s.t=[];s.k=0
    def add(s,p,n,uv,c,tri,mat=-1):
        p=np.asarray(p,np.float32); m=len(p); n=np.broadcast_to(np.asarray(n,np.float32),(m,3)); uv=np.broadcast_to(np.asarray(uv,np.float32),(m,2)); c=np.broadcast_to(np.asarray(c,np.float32),(m,3))
        s.v.append(np.hstack([p,n,uv,c])); tri=np.asarray(tri,np.int32).reshape(-1,3)+s.k; s.t.append(np.hstack([tri,np.full((len(tri),1),mat,np.int32)])); s.k+=m
    def arr(s): return np.vstack(s.v).astype(np.float32),np.vstack(s.t).astype(np.int32)
def bake(g,box,W,H,ss=3,tex=(),cut=.35,rot=0.,keepz=False):
    v,t=g if isinstance(g,tuple) else g.arr()
    if rot:
        c,s=math.cos(rot),math.sin(rot); R=np.array([[c,0,s],[0,1,0],[-s,0,c]],np.float32); v=v.copy(); v[:,:3]=v[:,:3]@R.T; v[:,3:6]=v[:,3:6]@R.T
    v=np.ascontiguousarray(v,np.float32); t=np.ascontiguousarray(t,np.int32); w,h=W*ss,H*ss; o=np.zeros((h,w,8),np.float32)
    tx=[np.ascontiguousarray(x,np.float32) for x in tex]; ta=(FP*max(1,len(tx)))(*[x.ctypes.data_as(FP) for x in tx]); tw=np.array([x.shape[1] for x in tx]+[0],np.int32); th=np.array([x.shape[0] for x in tx]+[0],np.int32)
    L.bake(v.ctypes.data_as(FP),t.ctypes.data_as(IP),len(t),ta,tw.ctypes.data_as(IP),th.ctypes.data_as(IP),w,h,*[ctypes.c_float(x) for x in box],ctypes.c_float(cut),o.ctypes.data_as(FP))
    # shading that belongs to the plant itself: things behind others are darker
    z=o[...,7].copy(); a=o[...,3]; zf=np.where(a>0,z,z[a>0].min() if (a>0).any() else 0)
    near=cv2.dilate(zf.astype(np.float32),np.ones((max(3,h//60)|1,)*2)); near=cv2.blur(near,(max(3,h//40)|1,)*2); depth=np.clip((near-zf)/(zf.max()-zf.min()+1e-6)*2.2,0,1); o[...,:3]*=(1-.55*depth)[...,None]
    pre=np.dstack([o[...,:3]*a[...,None],a,o[...,4:7]*a[...,None]]); r=pre.reshape(H,ss,W,ss,7).mean((1,3)); al=r[...,3]; r[...,:3]/=np.maximum(al,1e-4)[...,None]; r[...,4:7]/=np.maximum(al,1e-4)[...,None]
    return r[...,:3],al,r[...,4:7]
def bleed(rgb,a,n=9):                      # colour carried out past the edge so smaller copies stay clean
    c=(rgb*a[...,None]).astype(np.float32); w=a.astype(np.float32).copy(); out=rgb.astype(np.float32).copy(); have=a>.02
    for k in range(n):
        s=2**(k*.8)+1; cb=cv2.GaussianBlur(c,(0,0),s); wb=cv2.GaussianBlur(w,(0,0),s); f=(~have)&(wb>1e-4); out[f]=(cb/np.maximum(wb,1e-6)[...,None])[f]; have|=f
    out[~have]=(c.sum((0,1))/max(w.sum(),1e-6)); return out
def srgb(x): x=np.clip(x,0,1); return np.where(x<.0031308,12.92*x,1.055*x**(1/2.4)-.055)
def lin(x): x=np.asarray(x,float); return np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4)
def save(name,rgb,a=None,n=None):          # rgb in sRGB 0..1
    im=rgb if a is None else np.dstack([bleed(rgb,a),a]); im=np.uint8(np.clip(im,0,1)*255+.5); cv2.imwrite(T+name+'.png',cv2.cvtColor(im,cv2.COLOR_RGBA2BGRA if a is not None else cv2.COLOR_RGB2BGR),[cv2.IMWRITE_PNG_COMPRESSION,6])
    if n is not None:
        q=bleed(n*.5+.5,a) if a is not None else n*.5+.5; q=np.dstack([q[...,0],q[...,1],np.full(q.shape[:2],.8)]); cv2.imwrite(T+name+'_n.png',cv2.cvtColor(np.uint8(np.clip(q,0,1)*255+.5),cv2.COLOR_RGB2BGR),[cv2.IMWRITE_PNG_COMPRESSION,6])
def ribbon(g,pts,w,col,up=(0,0,1),flat=0.):  # thin strip that always faces the picture, with a rounded normal
    pts=np.asarray(pts,float); d=np.gradient(pts,axis=0); s=nz(np.cross(d,up)); w=np.broadcast_to(np.asarray(w,float),(len(pts),))[:,None]; n=nz(np.cross(s,d)); n[n[:,2]<0]*=-1
    P=np.stack([pts-s*w,pts+s*w],1).reshape(-1,3); N=np.stack([nz(n-s*.6),nz(n+s*.6)],1).reshape(-1,3); c=np.repeat(np.broadcast_to(np.asarray(col,float),(len(pts),3)),2,0); k=len(pts); I=[]
    for i in range(k-1): a=2*i; I+=[a,a+1,a+2,a+1,a+3,a+2]
    g.add(P,N,(0,0),c,I)
def leaf(g,base,d,side,shape,L,W,col,curl=.15,vein=.8,fold=.25):   # shape: outline as (t, half width) pairs
    d=nz(d); side=nz(side-np.dot(side,d)*d); n=nz(np.cross(side,d)); 
    if n[2]<0: n=-n
    P=[];N=[];C=[]
    for t,w in shape:
        c=base+d*L*t-n*curl*L*t*t
        for q in(-1,0,1): P.append(c+side*W*w*q-n*abs(q)*W*w*fold*-1); N.append(nz(n+side*q*fold*1.5)); C.append(np.asarray(col)*(vein if q==0 else 1.0))
    I=[]
    for i in range(len(shape)-1):
        for q in(0,1): a=3*i+q; I+=[a,a+1,a+3,a+1,a+4,a+3]
    g.add(P,N,(0,0),C,I)
