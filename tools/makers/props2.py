# Tree stands, climber, bow hanger, compass, binoculars and gloved hands. Writes game/data/props2.bin + props2.json (props.json layout plus uv "u" and rgba8 colour "c").
import numpy as np, json, math, sys
from p2lib import *
from where import GAME
import trimesh
D=GAME+'/data/'; blob=bytearray(); out={}
def ao(parts,dist,rays=40):          # how much sky each vertex sees, against everything else in the same prop
    V=np.vstack([p[0] for p in parts]); N=np.vstack([p[1] for p in parts]); k=0; F=[]
    for p in parts: F.append(p[4]+k); k+=len(p[0])
    m=trimesh.Trimesh(V,np.vstack(F),process=False); rg=np.random.default_rng(1); hit=np.zeros(len(V)); from trimesh.ray.ray_pyembree import RayMeshIntersector; q=RayMeshIntersector(m,scale_to_box=False)
    for i in range(rays):
        d=unit(rg.normal(size=(1,3)))[0]; dd=unit(N+unit(rg.normal(size=N.shape))*.98); o=V+N*.0006+dd*.0004; _,ri,loc=q.intersects_id(o,dd,multiple_hits=False,return_locations=True); t=np.linalg.norm(loc-o[ri],axis=1); hit[ri]+=np.clip(1-t/dist,0,1)
    a=1-hit/rays; k=0
    for p in parts: p[2][:,0]*=np.clip(a[k:k+len(p[0])],0.04,1); k+=len(p[0])
def write(name,mats,uv=(),dist=.12):
    ps={k:join(v) for k,v in mats.items() if v}; ao(list(ps.values()),dist); tri=0
    for k,(V,N,C,U,I) in ps.items():
        g=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]]); ar=np.linalg.norm(g,axis=1); I=I[ar>1e-13]; g=g[ar>1e-13]; f=(g*N[I].sum(1)).sum(1)>0; I=I.copy(); I[f]=I[f][:,::-1]
        e=dict(nv=len(V),ni=int(I.size))
        def put(key,b): 
            while len(blob)%4: blob.append(0)
            e[key]=len(blob); blob.extend(b)
        put('v',V.astype('<f4').tobytes()); put('n',N.astype('<f4').tobytes()); put('i',I.astype('<i4').tobytes()); put('c',np.uint8(np.clip(C,0,1)*255+.5).tobytes())
        if k in uv: put('u',U.astype('<f4').tobytes())
        out[name+'/'+k]=e; tri+=len(I)
    print(name,{k:len(v[4]) for k,v in ps.items()},tri)
def ribbon(path,nrm_,w,uv0=0.):          # webbing: double-sided strip with real UVs. nrm_ outward normals
    P=np.asarray(path,float);N=unit(nrm_); T=np.gradient(P,axis=0); S=unit(np.cross(T,N)); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))])/w+uv0; m=len(P); V=[];Nn=[];U=[];I=[]
    for s in(1,-1):
        b=len(V)*m if 0 else sum(len(x) for x in V); o=.0009*s; V.append(np.stack([P-S*w/2+N*o*.3,P-S*w*.44+N*o,P+S*w*.44+N*o,P+S*w/2+N*o*.3],1).reshape(-1,3)); Nn.append(np.stack([unit(N*s-S*.5),N*s,N*s,unit(N*s+S*.5)],1).reshape(-1,3)); U.append(np.stack([np.stack([np.full(m,u),L],1) for u in(0,.06,.94,1)],1).reshape(-1,2))
        for i in range(m-1):
            for j in range(3): a=b+i*4+j; I+=[[a,a+1,a+5],[a,a+5,a+4]]
    return mk(np.vstack(V),np.vstack(Nn),I,uv=np.vstack(U))
def plate(inner,outer,y,th,wear=.6):        # flat plate between two matching outlines in the xz plane
    a=np.asarray(inner,float);b=np.asarray(outer,float);m=len(a); V=[];N=[];I=[];W=[]
    def quad(p,n,w): k=len(V); V.extend(p);N.extend([n]*4);W.extend(w);I.extend([[k,k+1,k+2],[k,k+2,k+3]])
    f=lambda q,yy:(q[0],yy,q[1])
    for i in range(m-1):
        for yy,s in((y+th/2,1),(y-th/2,-1)): quad([f(a[i],yy),f(b[i],yy),f(b[i+1],yy),f(a[i+1],yy)],(0,s,0),[wear,.1,.1,wear])
        for q,o,sg in((a,b,1),(b,a,-1)):
            d=q[i+1]-q[i]; n=unit(A(d[1],0,-d[0])); c=(q[i]+q[i+1])/2-(o[i]+o[i+1])/2; n=n*np.sign(n[0]*c[0]+n[2]*c[1]+1e-12); quad([f(q[i],y+th/2),f(q[i],y-th/2),f(q[i+1],y-th/2),f(q[i+1],y+th/2)],n,[.9]*4)
    for i in(0,m-1): d=unit(b[i]-a[i]); n=A(-d[1],0,d[0]); c=a[i]-a[i+(1 if i==0 else -1)]; n=n*np.sign(n[0]*c[0]+n[2]*c[1]+1e-12); quad([f(a[i],y+th/2),f(a[i],y-th/2),f(b[i],y-th/2),f(b[i],y+th/2)],n,[.8]*4)
    return mk(V,N,I,np.array(W),.25)
def vbrace(L=.185,tooth=.014,depth=.008,wid=.034,y=0.,th=.005):        # apex at the origin, opens toward -x, half angle 60: touches a trunk whose centre is at x=-1.1547 r
    ps=[]
    for s in(1,-1):
        u=A(-.5,s*.8660); n=A(-.8660,-s*.5); n=n*np.sign(n@A(-1,0)); k=int(L/tooth); inn=[];o=[]
        for i in range(k): 
            for f,dp in((0,0),(.5,1)): inn.append(u*(tooth*(i+f))+n*(depth*dp-depth*.55)); o.append(u*(tooth*(i+f))-n*wid)
        inn.append(u*tooth*k-n*depth*.55); o.append(u*(tooth*k-.012)-n*(wid-.010)); ps.append(plate(inn,o,y,th))
        ps.append(rbox((L*.92,.024,.004),.0012,A(0,y-.012,0)+A(*(u*L*.48-n*(wid-.004))[[0]],0,(u*L*.48-n*(wid-.004))[1]),np.column_stack([A(u[0],0,u[1]),A(0,1,0),A(-u[1],0,u[0])])))   # stiffening flange
    return join(ps)
def leafy(place,seed):       # dead leaves lying about: list of (x,y,z) where they come to rest
    rg=np.random.default_rng(seed); ps=[]
    for p in place:
        j=rg.integers(16); L=rg.uniform(.075,.125); g=np.linspace(-.5,.5,6); x,z=np.meshgrid(g,g*.62,indexing='ij'); cu=rg.uniform(.15,.9); cv=rg.uniform(-.3,1.3); h=cu*x**2+cv*z**2*1.6+.06*np.sin(x*9+rg.uniform(0,6))*z; X=x*L; Y=(h-h.min())*L; Z=z*L; V=np.stack([X,Y,Z],-1); N=np.cross(np.gradient(V,axis=1),np.gradient(V,axis=0)); N*=np.sign(N[...,1:2]+1e-9)
        U=np.stack([(j%4+.5+x*.98)/4,(j//4+.5+z*.98)/4],-1); idx=np.arange(36).reshape(6,6); a,b,c,d=idx[:-1,:-1],idx[1:,:-1],idx[1:,1:],idx[:-1,1:]; I=np.vstack([np.stack([a,b,c],-1).reshape(-1,3),np.stack([a,c,d],-1).reshape(-1,3)])
        R=rot('y',rg.uniform(0,6.28))@rot('x',rg.normal(0,.10))@rot('z',rg.normal(0,.10)); ps.append(move(mk(V,N,I,uv=U.reshape(-1,2)),R,p))
    return join(ps)
def sticker(c,ux,uy,w,h):    # printed label: centre, right and up directions
    ux,uy=unit(ux),unit(uy); n=np.cross(ux,uy); c=np.asarray(c,float)+n*.0004; return mk([c-ux*w/2-uy*h/2,c+ux*w/2-uy*h/2,c+ux*w/2+uy*h/2,c-ux*w/2+uy*h/2],[n]*4,[[0,1,2],[0,2,3]],uv=[(0,1),(1,1),(1,0),(0,0)])
def sleeve_pad(path,r,seed=0,step=.008,cuff=True):      # padded fabric sleeve laced round a tube
    P=np.asarray(path,float); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); m=int(L[-1]/step); s=np.linspace(0,L[-1],m); q=np.column_stack([np.interp(s,L,P[:,k]) for k in range(3)]); rg=np.random.default_rng(seed); ph=rg.uniform(0,6.28,6)
    e=np.minimum(s,L[-1]-s); sc=1-.42*np.exp(-(e/.012)**2)+(.10*np.exp(-((e-.004)/.004)**2) if cuff else 0); p=sweep(sec_round(r,28),q,scale=sc,wear=0,welds=(0,0),up=(0,1,0)); n=28*m; V=p[0][:n].reshape(m,28,3); N=p[1][:n].reshape(m,28,3); a=np.arange(28)*2*math.pi/28
    S=s[:,None]; w=.0016*np.sin(S*170+2.2*np.sin(a[None]*2+ph[0]+S*20)+ph[1])*(.5+.5*np.sin(a[None]+ph[2]+S*9))+.0012*np.sin(S*70+3*np.sin(a[None]+ph[3])); seam=np.exp(-(np.abs(((a[None]-math.pi*1.55+math.pi)%(2*math.pi))-math.pi)/.10)**2)*.0035; V=V+N*(w-seam)[...,None]; du=np.gradient(V,axis=0); dv=np.roll(V,-1,1)-np.roll(V,1,1); nn=unit(np.cross(du,dv)); nn*=np.sign((nn*N).sum(-1,keepdims=True)); p[0][:n]=V.reshape(-1,3); p[1][:n]=nn.reshape(-1,3); p[2][:n,2]=np.broadcast_to(seam/.0035,(m,28)).reshape(-1)*.5; return p
def ratchet(): # strap along x, face +y, width along z (strap 27 mm)
    st=[];w=.034
    for s in(1,-1):
        st.append(rbox((.086,.016,.0022),.0009,(0,.009,s*w/2))); st.append(rbox((.060,.020,.0020),.0009,(-.012,.022,s*(w/2+.003)),rot('z',.16)))
        for x in(-.030,.012,.034): st.append(bolt((x,.010,s*(w/2+.0008)),(0,0,s),.006,.0022,False,dirt=.2))
        gear=[]; k=14; r0=.0135
        for i in range(k*2): a=2*math.pi*i/(k*2); gear.append((math.cos(a)*(r0 if i%2 else r0*.80),math.sin(a)*(r0 if i%2 else r0*.80)))
        g=np.array(gear+gear[:1]); st.append(move(plate(g*.35,g,0,.002),rot('x',math.pi/2),(.012,.016,s*(w/2+.0016))))
    st.append(rod([(.012,.013,-w/2-.004),(.012,.013,w/2+.004)],.0055,12)); st.append(rod([(-.036,.008,-w/2-.002),(-.036,.008,w/2+.002)],.004,10)); st.append(rod([(.036,.008,-w/2-.002),(.036,.008,w/2+.002)],.004,10)); st.append(rbox((.020,.0065,w+.012),.003,(-.040,.028,0),rot('z',.16)))
    return join(st)
if __name__=='__main__':
    # ============================================================ 16 ft ladder stand. origin: ground at the stand centre, platform top y=5
    st=[];zn=[];rb=[];cu=[];dk=[];lf=[];lb=[]; P=5.0; t=.028; y=P-t/2; x0,x1,z1=-.5,.42,.40
    F=[(x0+t/2,y,z1-t/2),(x1-t/2,y,z1-t/2),(x1-t/2,y,-z1+t/2),(x0+t/2,y,-z1+t/2)]
    st.append(sq((x0,y,z1-t/2),(x1-.001,y,z1-t/2),t)); st.append(sq((x0,y,-z1+t/2),(x1-.001,y,-z1+t/2),t)); st.append(sq((x1-t/2,y,-z1+t),(x1-t/2,y,z1-t),t,up=(0,1,0))); st.append(sq((x0+t/2,y,-z1+t),(x0+t/2,y,z1-t),t))
    for x in(x0,x1-.001):
        for s in(1,-1): rb.append(plug((x,y,s*(z1-t/2)),(-1 if x<0 else 1,0,0),t,t))
    for x in(-.20,.11): st.append(sq((x,P-.0175,-z1+t),(x,P-.0175,z1-t),.024,.022))
    st.append(expanded(x0+t-.001,x1-t+.001,-z1+t-.001,z1-t+.001,P-.0032))
    for x in(x0+t/2,x1-t/2,-.20,.11):                              # beads where the cross tubes meet the side rails
        for s in(1,-1): st.append(weld(around((x,y if abs(x)>.3 else P-.0175,s*(z1-t)),(0,0,1),t if abs(x)>.3 else .024,t if abs(x)>.3 else .022),seed=int(x*99+s+50)))
    rg=np.random.default_rng(4)
    for i in range(34):                                            # tacks holding the mesh to the frame
        e=i%4; u=rg.uniform(-.42,.36) if e<2 else rg.uniform(-.34,.34); p=(u,P-.0028,(z1-t-.001)*(1 if e==0 else -1)) if e<2 else ((x1-t-.001 if e==2 else x0+t+.001),P-.0028,u); st.append(move(rbox((.012,.0045,.007),.0021,wear=0,dirt=.8,seg=0),rot('y',0 if e<2 else math.pi/2),p))
    # rear post, knee braces and the toothed blades against the trunk are placed by the game to suit the trunk
    st.append(sq((x0+t/2,P-t,0),(x0+t/2,4.33,0),t)); rb.append(plug((x0+t/2,4.33,0),(0,-1,0),t,t)); st.append(weld(around((x0+t/2,P-t,0),(0,1,0),t,t,(1,0,0)),seed=5))
    for s in(1,-1):
        a=A(x0+t/2+.012,4.40,s*.016); b=A(.075,P-t-.004,s*(z1-t/2-.001)); st.append(sq(a,b,.024)); d=unit(b-a); st.append(weld(around(a+d*.004,d,.026,.026),seed=6+s)); st.append(weld(around(b-d*.006,d,.026,.032),seed=9+s))
        st.append(rbox((.075,.052,.004),.0015,(.055,P-t-.012,s*(z1-.0005)),wear=.8)); 
        for x in(.034,.076): zn.append(bolt((x,P-t-.014,s*(z1+.0018)),(0,0,s),.012,.0055))
    # ladder: two 32 mm rails in three sections, sixteen rungs
    T=A(-.15,4.965,z1+.0165); B=A(-.15,.02,.605); ld=unit(T-B); lz=unit(np.cross((1,0,0),ld)); at=lambda yy:B+ld*((yy-B[1])/ld[1])
    for s in(1,-1):
        o=A(s*.205,0,0); 
        for a,b in((.02,1.70),(1.704,3.36),(3.364,4.965)): st.append(sq(at(a)+o,at(b)+o,.032,.032,.004,up=(1,0,0),welds=(.5,.5)))
        rb.append(plug(at(4.965)+o,ld,.032,.032,.004,up=(1,0,0)))
        for yy in(1.70,3.36):
            st.append(sq(at(yy-.075)+o,at(yy+.075)+o,.0385,.0385,.0045,up=(1,0,0),welds=(.8,.8)))
            for q in(-.045,.045): zn.append(bolt(at(yy+q)+o+A(s*.0193,0,0),(s,0,0),.013,.006,stub=0)); zn.append(bolt(at(yy+q)+o-A(s*.0193,0,0),(-s,0,0),.013,.0075,stub=.008))
        st.append(rbox((.085,.004,.11),.0015,at(.012)+o)); st.append(rbox((.004,.09,.032),.0015,at(.02)+o+A(s*.018,-.045,0)))       # foot plate and spike
        # bracket holding the rail to the platform
        st.append(rbox((.050,.105,.004),.0018,at(4.935)+o+A(s*.030,0,-.0145),wear=.9)); st.append(rbox((.0045,.10,.036),.0018,at(4.935)+o+A(s*.0185,0,.002),wear=.9)); zn.append(bolt(at(4.915)+o+A(s*.021,0,.002),(s,0,0),.013,.006,stub=0)); zn.append(bolt(at(4.955)+o+A(s*.021,0,.002),(s,0,0),.013,.006))
        zn.append(bolt(A(-.15+s*.247,P-.022,z1+.004),(0,0,1),.012,.0055))
    for i in range(16):
        p=at(.31+.3*i); st.append(rod(dense(p-A(.189,0,0),p+A(.189,0,0)),.0125,14))
        for s in(1,-1): st.append(weld(around(p+A(s*.1885,0,0),(1,0,0),.0255,.0255,r=.0125),.0026,4,rip=.0062,seed=i*2+s))
    # stabiliser between ladder and trunk, for a trunk of about .215 at 2.55 m
    yy=2.55; c=A(-.74,yy,0); q=at(yy); dr=unit(A(q[0]-c[0],0,q[2]-c[2])); R=np.column_stack([dr,A(0,1,0),np.cross(dr,(0,1,0))]); ap=c+dr*.215*1.1547
    st.append(move(vbrace(),R,ap)); st.append(rbox((.05,.030,.05),.004,ap+dr*.030,R)); a=q-A(.205,0,.018); b=q+A(.205,0,-.018); m=ap+dr*.045
    st.append(sq(a-A(.012,0,0),b+A(.012,0,0),.025))
    for e in(a+A(.05,0,0),b-A(.05,0,0)): st.append(sq(m,e,.022)); st.append(weld(around(e-unit(e-m)*.012,e-m,.026,.024),seed=31))
    for s in(1,-1): st.append(rbox((.05,.045,.004),.0015,q+A(s*.205,0,-.0165))); zn.append(bolt(q+A(s*.232,.0,-.014),(0,0,1),.012,.005))
    # seat frame: an arch standing on the rear of the platform
    zz=.245; xb=x0+t/2; arch=[(xb,P,zz),(xb,6.155,zz),(xb,6.155,-zz),(xb,P,-zz)]; fp=fillet(arch,.055,8); st.append(sweep(sec_rect(.025,.025,.0035),np.vstack([dense(fp[0],fp[1])[:-1],fp[1:9],dense(fp[9],fp[10])[:-1] if len(fp)>18 else fp[9:10],fp[10:-2],dense(fp[-2],fp[-1])]),up=(1,0,0)))
    for s in(1,-1):
        st.append(weld(around((xb,P+.0012,s*zz),(0,1,0),.025,.025,(1,0,0)),seed=40+s)); st.append(sq((xb+.0125,5.30,s*zz),(xb+.20,P+.004,s*(zz+.01)),.019,r=.003)); st.append(weld(around((xb+.196,P+.002,s*(zz+.01)),(0,1,0),.022,.026,(1,0,0)),.0026,seed=45+s))
        st.append(rbox((.060,.070,.004),.002,(xb+.026,5.475,s*(zz-.0150)),wear=.9)); zn.append(bolt((xb+.040,5.482,s*(zz-.0125)),(0,0,s),.013,.006)); zn.append(bolt((xb+.008,5.46,s*(zz+.0127)),(0,0,s),.012,.005,stub=.004))
    st.append(sq((xb,5.46,-zz+.0125),(xb,5.46,zz-.0125),.022))
    # flip-up pan, folded against the frame: tube hoop, base board, cushion on the trunk side of it, webbing
    sx=xb+.040; hoop=fillet([(sx,5.485,.215),(sx,5.825,.215),(sx,5.825,-.215),(sx,5.485,-.215)],.045,7); st.append(rod(np.vstack([dense(hoop[0],hoop[1])[:-1],hoop[1:-1],dense(hoop[-2],hoop[-1])[1:]]),.0095,12,up=(1,0,0)))
    cu.append(cushion((.335,.040,.40),.018,[('z',-.0665),('z',.0665)],t=(sx-.0165,5.655,0),R=rot('z',math.pi/2),seed=3)); rb.append(rbox((.0045,.31,.392),.002,(sx+.0110,5.655,0),wear=.4))
    for yq in(5.56,5.655,5.75): dk.append(ribbon([(sx+.0165+.0035*math.sin(math.pi*u),yq,-.212+.424*u) for u in np.linspace(0,1,13)],np.tile(A(1,0,0),(13,1)),.038))
    cu.append(cushion((.25,.046,.43),.020,[('x',0.)],t=(xb+.036,6.005,0),R=rot('z',math.pi/2+.03),seed=5))
    for s in(1,-1):                                      # straps lashing the back pad to the arch
        for yq in(5.93,6.08): a=np.linspace(-.35,1.0,14)*math.pi*1.0; dk.append(ribbon([(xb+.002+.0165*math.cos(u),yq,s*zz+.0165*math.sin(u)*1.0) for u in np.linspace(0,2*math.pi,18)],[(math.cos(u),0,math.sin(u)) for u in np.linspace(0,2*math.pi,18)],.025))
    lb.append(sticker((sx+.0150,5.80,0),(0,0,-1),(0,1,0),.10,.05)); lb.append(sticker(at(1.38)+A(.205,0,.0163),(1,0,0),ld,.030,.060)) if 0 else None
    lb.append(sticker((-.36,P-t/2,z1+.0002),(1,0,0),(0,1,0),.044,.022))
    # leaves that have blown in and caught on the platform
    rg=np.random.default_rng(12); pl=[]
    for i in range(34):
        u=rg.random(); 
        if u<.45: pl.append((rg.uniform(-.46,-.30),P+.0015+rg.uniform(0,.006),rg.uniform(-.36,.36)))
        elif u<.62: pl.append((rg.uniform(-.4,.36),P+.0015,rg.choice([-1,1])*rg.uniform(.30,.36)))
        else: pl.append((rg.uniform(-.28,.36),P+.0015,rg.uniform(-.34,.34)))
    lf.append(leafy(pl,7))
    write('ladder',dict(steel=st,zinc=zn,plastic=rb,pad=cu,web=dk,leaf=lf,label=lb),('web','leaf','label'),.10)
    write('vbrace',dict(steel=[vbrace(),rbox((.046,.030,.044),.004,(.026,0,0))])); write('ratchet',dict(zinc=[ratchet()]))
    write('jhook',dict(zinc=[rod(fillet([(0,0,.012),(-.018,0,0),(-.0595,0,0),(-.0595,.0365,0),(-.040,.0365,0)],.009,4),.0032,8),rod(fillet([(0,0,.013),(-.004,0,.015),(-.010,0,.012)],.002,2),.0032,8),rod([(0,0,-.015),(0,0,.015)],.0032,8)]))
    # ============================================================ climber. local x=0 is where the toothed V has its apex; trunk centre at x=-1.1547 r
    def grip_bar(x,z0,z1):    # extruded slat with a serrated top
        w,h=.030,.013; pts=[(-w/2,-h/2),(w/2,-h/2),(w/2,h/2-.001)]; k=6
        for i in range(k): xa=w/2-.001-(w-.002)*(i/k); xb_=w/2-.001-(w-.002)*((i+.55)/k); pts+=[(xa,h/2),(xb_,h/2),(xb_-.0004,h/2-.0016),(w/2-.001-(w-.002)*((i+1)/k)+.0004,h/2-.0016)]
        pts+=[(-w/2,h/2-.001)]; S=[];N=[];W=[]
        for a,b in zip(pts,pts[1:]+pts[:1]): d=unit(A(b[0]-a[0],b[1]-a[1])); n=(d[1],-d[0]); S+=[a,b];N+=[n,n];W+=[.6 if a[1]>.004 else .2]*2
        return sweep((np.array(S),np.array(N),np.array(W)),dense((x,-h/2,z0),(x,-h/2,z1),.09,(.012,)),up=(0,1,0),cap=False)
    al=[];zn=[];rb=[];we=[]; t=.026; W=.25; r=.005; y=-t/2
    loop=fillet([(.02,y,W-t/2),(.79,y,W-t/2),(.79,y,-W+t/2),(.02,y,-W+t/2)],.06,8); al.append(sweep(sec_rect(t,t,r),np.vstack([dense(loop[0],loop[1])[:-1],loop[1:-1],dense(loop[-2],loop[-1])[1:]]),up=(0,1,0),welds=(0,0)))
    for s in(1,-1): rb.append(plug((.02,y,s*(W-t/2)),(-1,0,0),t,t,r))
    al.append(sq((.035,y,-W+t),(.035,y,W-t),t))
    for i in range(10): al.append(grip_bar(.105+.066*i,-W+t-.001,W-t+.001)); [al.append(weld(around((.105+.066*i,-.0065,s*(W-t)),(0,0,1),.030,.013),.0021,4,rip=.0062,seed=i+s)) for s in(1,-1)]
    al.append(sq((.035+t/2,-.0225,0),(.765,-.0225,0),.018,.018)); al.append(move(vbrace(),np.eye(3),(0,-.018,0))); al.append(rbox((.05,.022,.05),.004,(.018,-.030,0)))
    H=.235
    for s in(1,-1):
        z=s*(W-t/2); al.append(sq((.05,0,z),(.05,H,z),.025)); d0=A(.60,.001,z);d1=A(.06,H-.022,z); al.append(sq(d0,d1,.022)); 
        for p,d,w_,h_ in(((.05,.001,z),(0,1,0),.026,.026),((.592,.003,z),(1,0,0.0),.0,.0)):
            if w_: al.append(weld(around(p,d,w_,h_,(1,0,0)),seed=60+s))
        al.append(weld([(.585+.0+.034*math.cos(a),.0012,z+.0125*math.sin(a)) for a in np.linspace(0,2*math.pi,40)[:-1]],.0024,seed=62)); al.append(weld(around(d1+unit(d0-d1)*.010,unit(d0-d1),.024,.030),seed=64))
        al.append(sq((.105,H+.004,z),(-.030,H+.004,z),.032,.032,.004)); rb.append(plug((.105,H+.004,z),(1,0,0),.032,.032,.004)); zn.append(bolt((.035,H+.004,z+s*.016),(0,0,s),.012,.005)); zn.append(rod([(.0,H+.004,z+s*.010),(.0,H+.004,z+s*.034)],.0035,8)); rb.append(lathe([(0,0),(.012,.0),(.0135,.003),(.0135,.011),(.011,.014),(0,.014)],16,YUP((0,0,s)),(.0,H+.004,z+s*.030)))
        # toe strap and heel strap, webbing over a rubber edge
        zc=s*.108; u=np.linspace(0,math.pi,26); arc=np.column_stack([np.full(26,.46)-.018*np.sin(u),.002+.078*np.sin(u)**.8,zc-.066*np.cos(u)]); n=np.column_stack([-.2*np.sin(u),np.sin(u),-np.cos(u)*.9]); we.append(ribbon(arc,n,.045))
        a2=np.column_stack([.205+.10*(1-np.sin(u)**.7),.012+.040*np.sin(u)**1.2,zc-.060*np.cos(u)]); n2=np.column_stack([-np.sin(u),.25*np.sin(u),-np.cos(u)*.9]); we.append(ribbon(a2,n2,.026))
        for q in(-.066,.066): zn.append(bolt((.46,.001,zc+q),(0,1,0),.010,.004)); zn.append(bolt((.305,.001,zc+q*.91),(0,1,0),.009,.0035))
    lb=[sticker((.33,-t/2,W+.0002),(1,0,0),(0,1,0),.044,.022)]
    lf=[leafy([(.18,.001,.17),(.31,.001,-.05),(.66,.001,-.18),(.10,.001,-.15)],3)]
    write('climb_foot',dict(alu=al,zinc=zn,plastic=rb,web=we,leaf=lf,label=lb),('web','leaf','label'),.10)
    # seat piece: arm-rail plane at y=0, front bar dropped below it, sling seat, back pad
    al=[];zn=[];rb=[];we=[];cu=[];fm=[]; W=.285; z=W-t/2
    fr=fillet([(.02,0,z),(.50,0,z),(.665,-.125,z),(.665,-.125,-z),(.50,0,-z),(.02,0,-z)],.055,8); q=[fr[0]]
    for a,b in zip(fr,fr[1:]): q+=list(dense(a,b,ends=(.02,))[1:]) if np.linalg.norm(b-a)>.05 else [b]
    al.append(sweep(sec_rect(t,t,r),np.array(q),up=(0,1,0),welds=(0,0))); [rb.append(plug((.02,0,s*z),(-1,0,0),t,t,r)) for s in(1,-1)]
    al.append(sq((.045,0,-z+t/2),(.045,0,z-t/2),.024)); yb=-.235; al.append(sq((.035,yb,-z),(.035,yb,z),.025)); al.append(move(vbrace(),np.eye(3),(0,yb-.004,0))); al.append(rbox((.05,.022,.05),.004,(.018,yb-.012,0)))
    for s in(1,-1):
        al.append(sq((.04,-t/2,s*z),(.036,yb+.0125,s*z),.024)); al.append(sq((.045,yb+.010,s*z),(.47,-t/2-.004,s*z),.022)); rb.append(plug((.035,yb,s*z),(0,0,s),.025,.025))
        al.append(weld(around((.0365,yb+.014,s*z),(0,1,0),.026,.026,(1,0,0)),seed=70+s)); al.append(weld(around((.04,-t/2-.001,s*z),(0,1,0),.026,.026,(1,0,0)),seed=72+s)); al.append(weld([(.455+.032*math.cos(a),-t/2-.001,s*z+.0125*math.sin(a)) for a in np.linspace(0,2*math.pi,40)[:-1]],.0024,seed=74+s))
        al.append(sq((.085,.030,s*z),(-.040,.030,s*z),.032,.032,.004)); rb.append(plug((.085,.030,s*z),(1,0,0),.032,.032,.004)); zn.append(rod([(-.008,.030,s*(z+.010)),(-.008,.030,s*(z+.034))],.0035,8)); rb.append(lathe([(0,0),(.012,.0),(.0135,.003),(.0135,.011),(.011,.014),(0,.014)],16,YUP((0,0,s)),(-.008,.030,s*(z+.030)))); zn.append(bolt((.03,.030,s*(z+.016)),(0,0,s),.012,.005))
        cu.append(sleeve_pad([(.115,.002,s*z),(.505,.0015,s*z)],.0285,seed=8+s))
        # webbing carrying the sling seat from the rails
        for xa,xs in((.135,.115),(.40,.385)): 
            a=A(xa,-.012,s*(z-.004)); b=A(xs,-.165,s*.205); we.append(ribbon(np.linspace(a,b,8),np.tile(A(0,.2*s*0,s),(8,1)),.030)); u=np.linspace(0,2*math.pi,18); we.append(ribbon(np.column_stack([np.full(18,xa),.0305*np.sin(u),s*z+.0305*np.cos(u)]),np.column_stack([u*0,np.sin(u),np.cos(u)]),.030)); zn.append(rbox((.036,.026,.0045),.0016,(xa*.6+xs*.4,-.070,s*(z-.030)),rot('x',-s*.42),wear=.8))
    fm.append(sleeve_pad([(.665,-.125,-.20),(.665,-.125,.20)],.0255,seed=20,cuff=False))
    cu.append(cushion((.33,.050,.43),.022,[('x',-.055),('x',.055)],t=(.255,-.172,0),R=rot('z',.05),seed=11)); cu.append(cushion((.30,.046,.40),.020,[('x',0.)],t=(.012,.175,0),R=rot('z',math.pi/2+.10),seed=12))
    for s in(1,-1): we.append(ribbon(np.linspace(A(.045,.005,s*.12),A(.036,.05,s*.12),4),np.tile(A(1,0,0),(4,1)),.025)); we.append(ribbon([(.012+.035*math.cos(u)*1.05-.02,.30-.020+.0*u,s*.12) for u in np.linspace(0,1,3)],np.tile(A(0,1,0),(3,1)),.025)) if 0 else None
    lb=[sticker((.60,-.063,z+t/2+.0002),(.8,-.6,0),(.6,.8,0),.040,.020)]
    write('climb_seat',dict(alu=al,zinc=zn,plastic=rb,web=we,pad=cu,foam=fm,label=lb),('web','label'),.10)
    # ============================================================ bow hanger: bark at x=0, arm along +x, bow rests at x=.13, y=0 on top of the arm
    st=[];zn=[];rb=[]; b=.0085
    st.append(rbox((.0042,.098,.044),.0018,(.0065,-.002,0),wear=.9)); st.append(rbox((.003,.098,.0045),.0014,(.0035,-.002,.021))); st.append(rbox((.003,.098,.0045),.0014,(.0035,-.002,-.021)))
    for yy in(.012,-.029): st.append(rbox((.026,.0045,.028),.0018,(.0195,yy,0),wear=.9)); st.append(weld(around((.0088,yy,0),(1,0,0),.0065,.030,r=.002),.0016,5,seed=int(yy*999)))
    zn.append(bolt((.026,.0142,0),(0,1,0),.010,.0045)); zn.append(rod([(.026,-.033,0),(.026,.014,0)],.0038,10)); zn.append(bolt((.026,-.0312,0),(0,-1,0),.010,.005,stub=.004))
    hin=.076; st.append(lathe([(.0045,-.0262),(.0085,-.0262),(.0085,.0095),(.0045,.0095)],16,t=(.026,0,0))); st.append(rbox((hin-.026-.012,.012,.0075),.002,((.026+hin)/2,-b,0),wear=.9)); st.append(lathe([(.0,-b-.0095),(.0088,-b-.0095),(.0088,-b+.0005),(0,-b+.0005)],18,t=(hin,0,0)))
    zn.append(bolt((hin,-b+.0112,0),(0,1,0),.010,.0042,washer=False)); zn.append(bolt((hin,-b-.0096,0),(0,-1,0),.010,.0045,stub=.003)); st.append(lathe([(0,-b+.0010),(.0086,-b+.0010),(.0086,-b+.0110),(0,-b+.0110)],18,t=(hin,0,0)))
    arm=fillet([(hin+.006,-b+.006,0),(.098,-b,0),(.150,-b,0),(.1585,.032,0)],.016,8); st.append(rod(np.array([(hin+.004,-b+.0062,0),(hin+.018,-b+.0055,0)]),.0056,12)); rb.append(sweep(sec_round(b,14),np.vstack([np.array([(hin+.016,-b+.0055,0),(hin+.017,-b+.0052,0)]),arm[1:-1],np.linspace(arm[-2],arm[-1],5)[1:]]),up=(0,0,1),wear=0,welds=(0,0))); e=arm[-1]; d=unit(arm[-1]-arm[-2]); rb.append(lathe([(b*math.cos(a),b*1.0*math.sin(a)) for a in np.linspace(-.05,math.pi/2,7)],14,YUP(d),e,wear=0))
    st.append(rbox((.0042,.018,.012),.0018,(.0065,-.058,0))); rb.append(sweep(sec_round(.0042,10),fillet([(.008,-.058,0),(.036,-.062,0),(.046,-.036,0)],.012,6),up=(0,0,1),wear=0))
    write('hanger',dict(steel=st,zinc=zn,rubber=rb),dist=.05)
    import props2_hand; props2_hand.build(write,globals())
    open(D+'props2.bin','wb').write(blob); json.dump(out,open(D+'props2.json','w')); print(len(blob)/1e6,'MB')
