# small hard-surface kit used by props2.py: every part is (V, N, C, UV, I); C = ao, edge wear, dirt/rust, spare
import numpy as np, math
def A(*v): return np.array(v,float)
def unit(v): v=np.asarray(v,float); return v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def mk(V,N,I,wear=0.,dirt=0.,uv=None):
    V=np.asarray(V,float).reshape(-1,3); n=len(V); C=np.zeros((n,4)); C[:,0]=1; C[:,1]=wear; C[:,2]=dirt
    return [V,unit(np.asarray(N,float).reshape(-1,3)),C,np.zeros((n,2)) if uv is None else np.asarray(uv,float).reshape(-1,2),np.asarray(I,int).reshape(-1,3)]
def join(ps):
    k=0; o=[[],[],[],[],[]]
    for p in ps:
        for i in range(4): o[i].append(p[i])
        o[4].append(p[4]+k); k+=len(p[0])
    return [np.vstack(x) for x in o]
def frame(z,up=(0,1,0)):      # columns x,y,z with z along the given axis
    z=unit(z); up=unit(up)
    if abs(z@up)>.98: up=A(1,0,0) if abs(z[0])<.9 else A(0,0,1)
    x=unit(np.cross(up,z)); return np.column_stack([x,np.cross(z,x),z])
def move(p,R=np.eye(3),t=(0,0,0)): return [p[0]@np.asarray(R).T+np.asarray(t,float),p[1]@np.asarray(R).T]+[x.copy() for x in p[2:]]
def mirror(p,ax): V=p[0].copy();N=p[1].copy();V[:,ax]*=-1;N[:,ax]*=-1; return [V,N,p[2].copy(),p[3].copy(),p[4][:,::-1].copy()]
def rot(ax,a): 
    c,s=math.cos(a),math.sin(a); return {'x':np.array([[1,0,0],[0,c,-s],[0,s,c]]),'y':np.array([[c,0,s],[0,1,0],[-s,0,c]]),'z':np.array([[c,-s,0],[s,c,0],[0,0,1]])}[ax]
# ------------------------------------------------ rounded box
def rbox(size,r,t=(0,0,0),R=np.eye(3),seg=1,wear=1.,dirt=0.,div=None,warp=None):
    h=np.array(size,float)/2; r=min(r,h.min()*.999); P=[];Nn=[];I=[];W=[];k=0
    def ax(i):
        a=[-h[i]+r*(1-math.cos(math.pi/2*j/(seg+1)))*1.0 for j in range(seg+2)] if seg else [-h[i]+r*.02,-h[i]+r]; m=[]
        if div and div[i]>1: m=list(np.linspace(-h[i]+r,h[i]-r,div[i]+1)[1:-1])
        return np.array(a+m+[-x for x in a[::-1]])
    for f in range(3):
        u,v=(f+1)%3,(f+2)%3; a=ax(u); b=ax(v); g,q=np.meshgrid(a,b,indexing='ij')
        for s in(-1,1):
            p=np.zeros(g.shape+(3,)); p[...,u]=g; p[...,v]=q; p[...,f]=s*h[f]; inner=np.clip(p,-(h-r),h-r); d=p-inner; n=unit(d); pp=inner+n*r; w=np.clip((1-np.abs(n).max(-1))/.25,0,1)*wear
            m,l=g.shape; idx=np.arange(m*l).reshape(m,l)+k; q0,q1,q2,q3=idx[:-1,:-1],idx[1:,:-1],idx[1:,1:],idx[:-1,1:]; t1=np.stack([q0,q1,q2],-1).reshape(-1,3); t2=np.stack([q0,q2,q3],-1).reshape(-1,3); I.append(np.vstack([t1,t2])); P.append(pp.reshape(-1,3));Nn.append(n.reshape(-1,3));W.append(w.reshape(-1)); k+=m*l
    V=np.vstack(P);N=np.vstack(Nn);W=np.concatenate(W)
    if warp is not None: V,N=warp(V,N)
    p=mk(V,N,np.vstack(I),W,dirt); return move(p,R,t)
# ------------------------------------------------ sweeps
def sec_rect(w,h,r,seg=2):    # rounded rectangle, normals and wear
    P=[];N=[];W=[]
    for i,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for j in range(seg+1):
            a=math.pi/2*(i+j/seg); n=(math.cos(a),math.sin(a)); P.append((sx*(w/2-r)+n[0]*r,sy*(h/2-r)+n[1]*r));N.append(n);W.append(math.sin(math.pi*j/seg))
    return np.array(P),np.array(N),np.array(W)
def sec_round(r,n=12): a=np.arange(n)*2*math.pi/n; q=np.column_stack([np.cos(a),np.sin(a)]); return q*r,q,np.zeros(n)
def dense(a,b,step=.14,ends=(.007,.022)):
    L=np.linalg.norm(np.subtract(b,a)); s=[0.,*[e for e in ends if e<L*.45]]; s+=[L-x for x in s]; n=int((L-2*max(ends))/step); s+=list(np.linspace(max(ends),L-max(ends),n+2)[1:-1]) if n>0 else []; s=np.array(sorted(set(np.round(s,5)))); return np.asarray(a,float)+np.outer(s/L,np.subtract(b,a))
def fillet(pts,r,n=5):        # round the corners of a polyline
    pts=[np.array(p,float) for p in pts]; o=[pts[0]]
    for a,b,c in zip(pts,pts[1:],pts[2:]):
        u,v=unit(a-b),unit(c-b); th=math.acos(np.clip(u@v,-1,1)); d=min(r/math.tan(th/2),np.linalg.norm(a-b)*.49,np.linalg.norm(c-b)*.49); rr=d*math.tan(th/2); m=unit(u+v); ce=b+m*rr/math.sin(th/2); s0=b+u*d-ce; s1=b+v*d-ce; w=math.pi-th
        for j in range(n+1): t=j/n; o.append(ce+(math.sin((1-t)*w)*s0+math.sin(t*w)*s1)/max(math.sin(w),1e-6))
    return np.array(o+[pts[-1]])
def sweep(sec,path,up=(0,1,0),cap=True,closed=False,welds=(1,1),scale=None,uvw=None,dirt=0.,wear=1.):
    S,SN,SW=sec; P=np.asarray(path,float); m=len(P); n=len(S); T=np.zeros_like(P)
    if closed: T=unit(np.roll(P,-1,0)-np.roll(P,1,0))
    else: T[1:-1]=unit(unit(P[2:]-P[1:-1])+unit(P[1:-1]-P[:-2])); T[0]=unit(P[1]-P[0]); T[-1]=unit(P[-1]-P[-2])
    F=[frame(T[0],up)]                                                # parallel transport
    for i in range(1,m):
        a,b=T[i-1],T[i]; v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); F.append((np.eye(3)+K+K@K/(1+c+1e-9))@F[-1])
    F=np.array(F); sc=np.ones(m) if scale is None else np.asarray(scale,float); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))])
    V=P[:,None]+(S[None]*sc[:,None,None])@np.swapaxes(F[:,:,:2],1,2); N=np.einsum('mij,nj->mni',F[:,:,:2],SN); W=np.tile(SW*wear,(m,1)); D=np.full((m,n),dirt,float)
    if not closed:
        if welds[0]: D=np.maximum(D,np.exp(-L/.011)[:,None]*welds[0])
        if welds[1]: D=np.maximum(D,np.exp(-(L[-1]-L)/.011)[:,None]*welds[1])
    idx=np.arange(m*n).reshape(m,n); 
    i0=idx if closed else idx[:-1]; i1=np.roll(idx,-1,0) if closed else idx[1:]; j0,j1=np.roll(i0,-1,1),np.roll(i1,-1,1); I=np.vstack([np.stack([i0,j0,j1],-1).reshape(-1,3),np.stack([i0,j1,i1],-1).reshape(-1,3)])
    ps=[mk(V,N,I,W.reshape(-1),D.reshape(-1))]
    if cap and not closed:
        for e,s in((0,-1),(m-1,1)): c=np.vstack([P[e][None],V[e]]); k=np.arange(n); ps.append(mk(c,np.tile(T[e]*s,(n+1,1)),np.column_stack([np.zeros(n,int),1+k,1+(k+1)%n]),np.r_[0,np.full(n,.8)],0))
    return join(ps)
def sq(a,b,w=.025,h=None,r=.0035,up=(0,1,0),**k): return sweep(sec_rect(w,h or w,r),dense(a,b),up,**k)
def rod(path,r,n=12,**k): return sweep(sec_round(r,n),path,**k)
def plug(p,d,w,h,r=.0035,up=(0,1,0)): return rbox((w+.0016,h+.0016,.005),.0018,np.asarray(p,float)+unit(d)*.0022,frame(d,up),wear=.3)      # plastic end cap
def lathe(prof,n=24,R=np.eye(3),t=(0,0,0),crease=35,wear=1.,dirt=0.,o=1):      # profile (r,y) turned about Y
    pr=np.array([p[:2] for p in prof],float); d=np.diff(pr,axis=0); sn=unit(np.column_stack([d[:,1],-d[:,0]]))*o; rows=[]
    for i in range(len(pr)):
        a=sn[i-1] if i>0 else sn[0]; b=sn[i] if i<len(sn) else sn[-1]
        if i in(0,len(pr)-1) or a@b>math.cos(math.radians(crease)): rows.append((pr[i],unit(a+b),.0 if a@b>.97 else .8))
        else: rows+= [(pr[i],a,.9),(pr[i],b,.9)]
    m=len(rows); a=np.linspace(0,2*math.pi,n+1); V=np.array([[(r*math.cos(x),y,r*math.sin(x)) for x in a] for (r,y),_,_ in rows]); N=np.array([[(q[0]*math.cos(x),q[1],q[0]*math.sin(x)) for x in a] for _,q,_ in rows]); W=np.array([[w*wear]*(n+1) for _,_,w in rows]); idx=np.arange(m*(n+1)).reshape(m,n+1); I=[]
    for i in range(m-1):
        if np.allclose(rows[i][0],rows[i+1][0]): continue
        for j in range(n): I+=[[idx[i,j],idx[i,j+1],idx[i+1,j+1]],[idx[i,j],idx[i+1,j+1],idx[i+1,j]]]
    return move(mk(V,N,I,W.reshape(-1),dirt),R,t)
YUP=lambda d: (lambda f: np.column_stack([f[:,0],f[:,2],-f[:,1]]))(frame(d))       # rotation taking +Y to d
def bolt(p,d,af=.013,h=.0055,washer=True,stub=0.,dirt=.35):        # hex head: across flats, on a washer, rounded top
    r=af/2/math.cos(math.pi/6); ps=[]; z=0
    if washer: ps.append(lathe([(0,0),(af*.80,0),(af*.80,.0011),(af*.77,.0014),(r*.9,.0014)],14,dirt=dirt)); z=.0014
    k=6; V=[];N=[];I=[];W=[]
    for i in range(k):
        a0,a1=2*math.pi*i/k,2*math.pi*(i+1)/k; n=A(math.cos((a0+a1)/2),0,math.sin((a0+a1)/2)); q=lambda a,rr,y:(rr*math.cos(a),y,rr*math.sin(a)); b=len(V); hh=h*.82; V+=[q(a0,r,z),q(a1,r,z),q(a1,r,z+hh),q(a0,r,z+hh)]; N+=[n]*4; W+=[.2,.2,.9,.9]; I+=[[b,b+1,b+2],[b,b+2,b+3]]
        b=len(V); c=unit(n*.45+A(0,.9,0)); V+=[q(a0,r,z+hh),q(a1,r,z+hh),q(a1,r*.80,z+h),q(a0,r*.80,z+h)]; N+=[c]*4; W+=[.9,.9,.4,.4]; I+=[[b,b+1,b+2],[b,b+2,b+3]]
        b=len(V); V+=[(0,z+h,0),q(a0,r*.80,z+h),q(a1,r*.80,z+h)]; N+=[(0,1,0)]*3; W+=[0,.3,.3]; I+=[[b,b+1,b+2]]
    ps.append(mk(V,N,I,np.array(W),dirt))
    if stub: ps.append(lathe([(af*.31,z+h)]+[(af*(.31 if j%2 else .27),z+h+stub*j/8) for j in range(1,9)]+[(0,z+h+stub)],8,crease=80,dirt=dirt))
    return move(join(ps),YUP(d),p)
def weld(path,r=.0028,n=4,closed=True,rip=.0058,seed=0):            # stacked-dime bead along a joint
    P=np.asarray(path,float); Q=np.vstack([P,P[:1]]) if closed else P; L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]); m=max(8,int(L[-1]/rip*2)); s=np.linspace(0,L[-1],m+1)[:m if closed else m+1]; q=np.column_stack([np.interp(s,L,Q[:,k]) for k in range(3)]); rg=np.random.default_rng(abs(int(seed))); q+=rg.normal(0,.00035,q.shape)
    return sweep(sec_round(r,n),q,closed=closed,cap=not closed,scale=np.where(np.arange(len(q))%2,1.10,.84)*rg.uniform(.92,1.08,len(q)),welds=(0,0),dirt=.75,wear=0)
def around(p,d,w,h,up=(0,1,0),r=.004): F=frame(d,up); s,_,_=sec_rect(w,h,r); return np.asarray(p,float)+s@F[:,:2].T          # the outline of a tube's end, for the bead
# ------------------------------------------------ expanded metal
def expanded(x0,x1,z0,z1,y,s=.0148,half=.0295,w=.0043,t=.0019,tilt=.45,seed=3):
    bond=.0035; rg=np.random.default_rng(seed); ex=A(math.cos(tilt),math.sin(tilt),0); ey=A(-math.sin(tilt),math.cos(tilt),0); q=[(-w/2,-t/2),(w/2,-t/2),(w/2,t/2),(-w/2,t/2)]; PS=[]; rows=int((x1-x0)/s)+2; k=int((z1-z0)/half)+3
    for j in range(rows):
        xc=x0+(j-.5)*s; zs=[];xs=[]; sg=1 if j%2 else -1
        for i in range(k): z=z0-half/2+i*half; zs+=[z-bond/2,z+bond/2]; xs+=[xc+sg*(s/2-w*.18)]*2; sg=-sg
        zs=np.array(zs);xs=np.array(xs); 
        for lo,hi in((z0,z1),):                       # trim at the frame
            keep=np.where((zs>lo-half)&(zs<hi+half))[0]; zs=zs[keep];xs=xs[keep]; nz=np.clip(zs,lo,hi); xs=np.interp(nz,zs,xs); zs=nz
        ok=np.r_[True,np.diff(zs)>1e-6]; zs=zs[ok];xs=xs[ok]; xs2=np.clip(xs,x0,x1)
        if (xs2!=xs).all(): continue
        C=np.column_stack([xs2,y+rg.normal(0,.00025,len(xs)),zs]); m=len(C)
        for a in range(4):
            u,v=q[a],q[(a+1)%4]; P0=C+ex*u[0]+ey*u[1]; P1=C+ex*v[0]+ey*v[1]; d=C[1:]-C[:-1]; nn=unit(np.cross(d,np.tile(P1[0]-P0[0],(m-1,1)))); ctr=(ex*(u[0]+v[0])+ey*(u[1]+v[1])); nn*=np.sign((nn@ctr))[:,None]
            Vv=np.stack([P0[:-1],P1[:-1],P1[1:],P0[1:]],1).reshape(-1,3); b=np.arange(m-1)[:,None]*4; I=np.vstack([b+[0,1,2],b+[0,2,3]]); PS.append(mk(Vv,np.repeat(nn,4,0),I,.35 if a in(2,) else .15,.12))
    return join(PS)
# ------------------------------------------------ cushions
def cushion(size,r,seams=(),step=.020,puff=.008,t=(0,0,0),R=np.eye(3),seed=1,piping=.0032,wr=.0016):
    """lx x lz pad, ly thick. seams: list of ('x'|'z', offset) stitched channels"""
    h=np.array(size,float)/2; rg=np.random.default_rng(seed); ph=rg.uniform(0,6.28,12)
    def grid(L,ax):
        a=list(np.linspace(-L,L,int(2*L/step)+1))
        for s,o in seams:
            if s==ax: a+= [o+k for k in(-.007,-.0035,-.0012,.0012,.0035,.0071)]
        a+= [-L+.002,-L+.006,L-.002,L-.006]; a=sorted(a); o=[a[0]]
        for v in a[1:]:
            if v-o[-1]>.0011: o.append(v)
        return np.array(o)
    gx,gz=np.meshgrid(grid(h[0],'x'),grid(h[2],'z'),indexing='ij'); PS=[]
    # plan outline with rounded corners: squash the square grid
    rc=.028; ix=np.clip(gx,-(h[0]-rc),h[0]-rc); iz=np.clip(gz,-(h[2]-rc),h[2]-rc); dx,dz=gx-ix,gz-iz; mx=np.maximum(np.abs(dx),np.abs(dz)); l=np.hypot(dx,dz)+1e-9; X=ix+dx/l*mx; Z=iz+dz/l*mx; e=np.minimum(np.minimum(h[0]-np.abs(gx),h[2]-np.abs(gz)),r)/r; e=np.where(mx>0,np.minimum(e,(rc-mx)/r),e); e=np.clip(e,0,1); H=np.sqrt(1-(1-e)**2)
    f=(1-(gx/h[0])**4)*(1-(gz/h[2])**4); w=wr*(np.sin(gx*120+3*np.sin(gz*31+ph[0])+ph[1])*np.sin(gz*47+ph[2])+.7*np.sin(gz*150+2.5*np.sin(gx*40+ph[3])+ph[4])*np.sin(gx*36+ph[5])); gr=np.zeros_like(gx)
    for s,o in seams: gr=np.maximum(gr,np.exp(-(((gx if s=='x' else gz)-o)/.0042)**2))
    for sgn in(1,-1):
        T=H*(h[1]-.0015)+.0015+(puff*f+w*f)*(1-gr)-gr*.007*f; Y=T*sgn; V=np.stack([X,Y,Z],-1); du=np.gradient(V,axis=0); dv=np.gradient(V,axis=1); N=np.cross(dv,du)*sgn; N=np.where(np.linalg.norm(N,axis=-1,keepdims=True)<1e-10,A(0,sgn,0),N); m,l2=gx.shape; idx=np.arange(m*l2).reshape(m,l2); a,b,c,d=idx[:-1,:-1],idx[1:,:-1],idx[1:,1:],idx[:-1,1:]; I=np.vstack([np.stack([a,b,c],-1).reshape(-1,3),np.stack([a,c,d],-1).reshape(-1,3)]); p=mk(V,N,I,gr.reshape(-1)*0,(gr*.8).reshape(-1)); PS.append(p)
    if piping:
        c=np.array([[h[0],0,h[2]],[-h[0],0,h[2]],[-h[0],0,-h[2]],[h[0],0,-h[2]]]); o=[]
        for i,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            for j in range(7): a=math.pi/2*(i+j/6); o.append((sx*(h[0]-rc)+math.cos(a)*rc,0,sz*(h[2]-rc)+math.sin(a)*rc))
        PS.append(sweep(sec_round(piping,7),np.array(o),closed=True,cap=False,wear=0))
    return move(join(PS),R,t)
