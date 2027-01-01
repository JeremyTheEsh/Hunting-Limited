# gloved hands grown round what they hold, binoculars, compass
import numpy as np, math, sys
from p2lib import *
from skimage.measure import marching_cubes
from scipy.ndimage import map_coordinates, gaussian_filter
import fast_simplification as fs
def smin(a,b,k): q=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-q)+a*q-k*q*(1-q)
def hand(fingers,thumb,wrist,palmn,cuffdir,avoid=None,tris=15000,h=.0016,scale=1.):
    """fingers: 4 lists of [mcp,pip,dip,tip] index first; thumb: [cmc,mcp,ip,tip]; wrist point; palmn: which way the palm faces; avoid: function giving distance to the held thing"""
    pts=np.array([p for f in fingers for p in f]+list(thumb)+[wrist],float); lo=pts.min(0)-.034; hi=pts.max(0)+.034; ax=[np.arange(l,u,h) for l,u in zip(lo,hi)]; X=np.stack(np.meshgrid(*ax,indexing='ij'),-1)
    def cone(a,b,ra,rb,fl=None):
        a=np.array(a,float);b=np.array(b,float);d=b-a; t=np.clip(((X-a)@d)/(d@d),0,1); q=X-a-t[...,None]*d
        if fl is not None: q=q+(q@fl[0])[...,None]*fl[0]*(fl[1]-1)
        return np.linalg.norm(q,axis=-1)-(ra+(rb-ra)*t)
    pn=unit(palmn); wrist=np.array(wrist,float); R=[.0100,.0104,.0099,.0088]; f=None; cr=np.zeros(X.shape[:3]); tw=np.zeros(X.shape[:3])
    for i,fg in enumerate(fingers):                                   # palm: one rib to each knuckle, melted together
        m=np.array(fg[0],float); w=wrist+(m-np.array(fingers[1][0],float))*.42; d=cone(w-pn*.001,m-pn*.001,.0165,.0132); f=d if f is None else smin(f,d,.014)
    th=[np.array(p,float) for p in thumb]; d=cone(wrist*.55+th[0]*.45,th[1],.0165,.0135); f=smin(f,d,.016)
    f=smin(f,cone(wrist,wrist+unit(cuffdir)*.03,.0245,.0265,(unit(np.cross(cuffdir,pn)),.86)),.012)
    for i,fg in enumerate(list(fingers)+[th[1:]]):
        p=[np.array(q,float) for q in fg]; r=R[i]*scale if i<4 else .0112*scale; d=None; rr=[r*1.16,r*1.06,r*.97,r*.84] if i<4 else [r*1.18,r*1.04,r*.86]
        for a,b,ra,rb in zip(p,p[1:],rr,rr[1:]): q=cone(a,b,ra,rb); d=q if d is None else smin(d,q,.0035)
        for j,a in enumerate(p[1:-1]):                                # knuckle swell and glove creases at each joint
            u=unit(p[j+2]-p[j]); s=(X-a)@u; near=np.exp(-(np.linalg.norm(X-a,axis=-1)/.013)**2); inside=np.clip(-((X-a)@unit((a-p[j])/np.linalg.norm(a-p[j])+(a-p[j+2])/np.linalg.norm(a-p[j+2])))/.006,-1,1)*.5+.5; cr+=near*(.00095*np.cos(2*math.pi*s/.0058)*inside+.00040*np.cos(2*math.pi*s/.0040)*(1-inside)); d=d-.0010*np.exp(-(s/.006)**2)*(1-inside)*near
        f=smin(f,d,.0062 if i<4 else .010)
    if avoid is not None: f=np.maximum(f,-(avoid(X)-.0004)); 
    f=gaussian_filter(f,.7)+cr; V,I,_,_=marching_cubes(f,0); V=V*h+lo; 
    from skimage.measure import label
    if len(I)>tris: V,I=fs.simplify(V.astype(np.float32),I.astype(np.int32),1-tris/len(I)); V=V.astype(float)
    g=np.gradient(f); N=unit(np.stack([map_coordinates(x,((V-lo)/h).T,order=1) for x in g],1)); p=mk(V,N,I)
    # palm side is the grippy black panel, back is cloth
    c=pts.mean(0); p[2][:,2]=np.clip((N@pn)*2.6-.75,0,1); k=np.clip((V-wrist)@unit(cuffdir)/.02,0,1); p[2][:,3]=0
    return p
def sleeve(a,b,ra,rb,seed,n=74,m=40,flat=.92,wr=1.):     # jacket sleeve with real folds, tight at the cuff
    r=np.random.default_rng(seed); ph=r.uniform(0,6.28,10); a=np.array(a,float);b=np.array(b,float);F=frame(b-a); V=[]
    L=np.linalg.norm(b-a); th=np.arange(m)*2*math.pi/m; V=np.zeros((n,m,3)); rest=np.zeros((n,m,3))
    for i in range(n):
        u=(i/(n-1))**1.15; s=u*L; k=smooth(s/.05); sag=A(0,-.010*math.sin(u*math.pi),0)
        w=.0052*np.sin(s*150+2.0*np.sin(th+ph[0])+1.3*np.sin(2*th+ph[1]))*(.35+.65*np.sin(th*1+ph[2]+s*6)**2)+.0036*np.sin(s*95-1.8*np.sin(th+ph[3])+ph[4])*(.5+.5*np.sin(2*th+ph[5]))+.0022*np.sin(s*310+3*np.sin(th*2+ph[6]))+.0030*np.sin(3*th+s*22+ph[7]); rr=ra+(rb-ra)*u+w*k*wr
        if s<.030: rr=rr*0+ra*(1.03+.045*math.exp(-((s-.004)/.004)**2)+.03*math.exp(-((s-.024)/.004)**2)-.10*(s<1e-6)+0*s)       # stitched cuff band
        V[i]=a+(b-a)*u+sag+(np.cos(th)[:,None]*F[:,0]*1.0+np.sin(th)[:,None]*F[:,1]*flat)*np.reshape(rr,(-1,1))
    du=np.gradient(V,axis=0); dv=np.roll(V,-1,1)-np.roll(V,1,1); N=unit(np.cross(du,dv)); c=V.mean(1,keepdims=True); N*=np.sign(((V-c)*N).sum(-1).mean()); idx=np.arange(n*m).reshape(n,m); i0,i1=idx[:-1],idx[1:]; j0,j1=np.roll(i0,-1,1),np.roll(i1,-1,1)
    return mk(V.reshape(-1,3),N.reshape(-1,3),np.vstack([np.stack([i0,j0,j1],-1).reshape(-1,3),np.stack([i0,j1,i1],-1).reshape(-1,3)]))
def smooth(x): x=min(max(x,0),1); return x*x*(3-2*x)
def knurl(r,y0,y1,k,t,R,depth=.0008,n=None):      # ribbed ring
    n=n or k*2; a=np.linspace(0,2*math.pi,n+1); rr=np.where(np.arange(n+1)%2,r,r-depth); V=[];N=[];I=[];W=[]
    for i in range(n):
        p0=A(rr[i]*math.cos(a[i]),0,rr[i]*math.sin(a[i]));p1=A(rr[i+1]*math.cos(a[i+1]),0,rr[i+1]*math.sin(a[i+1])); m=unit(np.cross(p1-p0,(0,1,0))); m*=np.sign(m@(p0+p1)); b=len(V); V+=[p0+A(0,y0,0),p1+A(0,y0,0),p1+A(0,y1,0),p0+A(0,y1,0)]; N+=[m]*4; w=[.7,0] if i%2 else [0,.7]; W+=[w[0],w[1],w[1],w[0]]; I+=[[b,b+1,b+2],[b,b+2,b+3]]
    return move(mk(V,N,I,np.array(W)),R,t)
def build(write,g):
    rbx,lat=rbox,lathe; ribbon=g['ribbon']
    # ------------------------------------------------------------ binoculars: eye at +z, barrels 68 mm apart
    ar=[];bk=[];gl=[];mt=[];lb=[]; bx=.034; yc=.008; Z=rot('x',-math.pi/2)      # +Y of the lathe -> -Z
    for s in(1,-1):
        c=(s*bx,yc,0); prof=[(.0205,.098),(.0245,.0975),(.0256,.0955),(.0256,.086),(.0248,.0850),(.0248,.0835),(.0252,.0825),(.0246,.060),(.0224,.044),(.0212,.030),(.0214,.004),(.0208,-.020),(.0196,-.034),(.0186,-.0365)]
        ar.append(lat(prof,36,Z,c,crease=28,o=-1)); bk.append(lat([(.0205,.098),(.0200,.0965),(.0198,.080)],32,Z,c)); 
        gl.append(lat([(0,.0880),(.007,.0878),(.014,.0868),(.0199,.0850)][::-1],28,Z,c,wear=0))
        # ribbed thumb and finger lands in the armour
        for k in range(6): bk.append(rbx((.017,.0022,.0032),.0010,(s*(bx+.004),yc+.0215-.0004*k,-.014-.0075*k),rot('z',-s*.17),seg=0,wear=0))
        for k in range(4): ar.append(lat([(.0208,-.0085-.0050*k),(.0221,-.0094-.0050*k),(.0221,-.0112-.0050*k),(.0208,-.0121-.0050*k)],30,Z,c,o=-1))
        # eyepiece: dioptre ring, twist-up cup, glass
        bk.append(lat([(.0186,-.0365),(.0178,-.0370),(.0178,-.0400)],28,Z,c,o=-1)); bk.append(knurl(.0190,-.046,-.0395,30,c,Z)); bk.append(lat([(.0176,-.0395),(.0190,-.0395)],28,Z,c,o=-1)); bk.append(lat([(.0190,-.046),(.0172,-.0463),(.0172,-.0490),(.0188,-.0500),(.0192,-.0580),(.0189,-.0630),(.0176,-.0648),(.0160,-.0645),(.0142,-.0600),(.0125,-.0570)],32,Z,c,crease=30,o=-1)); gl.append(lat([(0,-.0575),(.006,-.0573),(.0126,-.0565)],24,Z,c,wear=0))
        # strap lug
        mt.append(rod(fillet([(s*(bx+.0185),yc+.004,.026),(s*(bx+.0285),yc+.004,.026),(s*(bx+.0285),yc+.004,.039),(s*(bx+.0180),yc+.004,.039)],.004,4),.0016,8))
    ar.append(rbx((.036,.017,.030),.006,(0,yc+.003,-.030),seg=2,wear=0)); ar.append(rbx((.034,.014,.018),.005,(0,yc+.001,.014),seg=2,wear=0)); bk.append(lat([(0,.052),(.0060,.0518),(.0076,.050),(.0076,.012),(.0060,.0115)],24,Z,(0,yc+.0075,0),o=-1)); bk.append(lat([(.0055,.0115),(.0055,.005)],20,Z,(0,yc+.0075,0),o=-1)); 
    bk.append(knurl(.0118,-.010,.006,26,(0,yc+.0085,.002),Z,.0011)); bk.append(lat([(0,.0068),(.0104,.0068),(.0114,.006)],26,Z,(0,yc+.0085,.002),o=-1)); bk.append(lat([(.0114,-.010),(.0104,-.0108),(.004,-.0112),(.0036,-.0095),(0,-.0095)],26,Z,(0,yc+.0085,.002),o=-1)); mt.append(lat([(0,.0),(.0042,.0),(.0050,-.0006),(.0050,-.0022)][::-1],18,Z@rot('x',math.pi) if 0 else Z,(0,yc+.0075,-.0528)))
    write('binos',dict(rubber=ar,black=bk,glass=gl,metal=mt),dist=.05)
    def tube_(c,r,z0,z1): 
        def f(X): q=np.hypot(X[...,0]-c[0],X[...,1]-c[1])-r; return np.maximum(q,np.maximum(z0-X[...,2],X[...,2]-z1))
        return f
    def over(cx,cy,hw,top,bot,z0,spread=.0198,reach=1.,lean=0.):      # hand coming from +x and below: fingers over the top, thumb beneath
        F=[]
        for i,(l,dz) in enumerate(((.94,.0),(1.04,1.),(.98,2.),(.80,2.92))):
            z=z0-dz*spread; r=.0102; y=cy+top+r-.0008; k=(.003,.0,.001,-.001)[i]
            F.append([(cx+hw+.0165,cy+.002-.004*abs(i-1),z*.97+lean),(cx+hw*.80+.0095,y+k*.5,z+.002),(cx+hw*.80+.0095-.0265*l*reach,y+.001,z+.003),(cx+hw*.80+.0095-.0450*l*reach,y-.0075,z+.004)])
        zt=z0+.012; T=[(cx+hw+.016,cy-bot-.026,zt-.010),(cx+hw+.007,cy-bot-.0185,zt+.002),(cx+hw*.2,cy-bot-.0105,zt-.001),(cx-hw*.5-.006,cy-bot-.0085,zt-.008)]
        return F,T,(cx+hw+.024,cy-.070,z0-.028)
    F,T,w=over(bx,yc,.0222,.0226,.0226,.004); av=tube_((bx,yc),.0218,-.2,.2); cd=unit(A(.40,-.80,.46))
    H=hand(F,T,w,(-1,.1,0),cd,av); a=np.array(w)+cd*.020; b=a+unit(A(.42,-.66,.62))*.46; write('hand_binos',dict(glove=[H],sleeve=[sleeve(a,b,.0315,.062,3)]),dist=.03)
    F,T,w=over(0,.004,.024,.0315,.0315,.026,.0190,.92); H=hand(F,T,w,(-1,.1,0),cd,lambda X:np.maximum(np.maximum(np.abs(X[...,0])-.0235,np.abs(X[...,1]-.004)-.0310),np.abs(X[...,2])-.0525)); a=np.array(w)+cd*.020; write('hand_range',dict(glove=[H],sleeve=[sleeve(a,a+unit(A(.42,-.66,.62))*.46,.0315,.062,4)]),dist=.03)
    F,T,w=over(0,.004,.0168,.0168,.0168,.030,.0188,.95); H=hand(F,T,w,(-1,.1,0),cd,tube_((0,.004),.0162,-.2,.2)); a=np.array(w)+cd*.020; write('hand_grunt',dict(glove=[H],sleeve=[sleeve(a,a+unit(A(.42,-.66,.62))*.46,.0315,.062,5)]),dist=.03)
    F=[[(.0365,y,.014),(.0275,y+.001,-.020),(.004,y+.001,-.0285),(-.0165,y,-.0185)] for y in(.016,-.0035,-.0225,-.0395)]; T=[(.034,-.034,.040),(.018,-.006,.036),(-.006,.010,.0285),(-.0235,.018,.012)]; w=(.054,-.066,.062); bot=lambda X: np.maximum(np.hypot(X[...,0],X[...,2])-.0163,np.maximum(-.042-X[...,1],X[...,1]-.030))
    H=hand(F,T,w,(-.85,.1,-.45),cd,bot); a=np.array(w)+cd*.020; write('hand_powder',dict(glove=[H],sleeve=[sleeve(a,a+unit(A(.42,-.66,.62))*.46,.0315,.062,7)]),dist=.03)
    bd=[];bk=[];gl=[];mt=[]; bd.append(rbx((.046,.056,.100),.011,(0,.005,.001),seg=3,wear=.5)); bk.append(rbx((.0482,.034,.070),.006,(0,.002,.004),seg=2,wear=.3))
    for k in range(9): bk+= [rbx((.0016,.026,.0028),.0007,(s*.0245,.001,-.022+.0062*k),seg=0,wear=.3) for s in(1,-1)]
    bk.append(rbx((.020,.0035,.030),.0016,(0,.0335,-.004),seg=1)); bd.append(rbx((.0115,.0045,.0125),.002,(0,.0350,-.010),seg=2)); mt.append(rbx((.0040,.0012,.0040),.0005,(0,.0376,-.010),seg=0))
    for r,y in((.0125,.0175),(.0078,-.0095)): bk.append(lat([(r+.0024,.047),(r+.0024,.0525),(r+.0012,.0538),(r,.0538),(r-.0004,.0500),(r-.0006,.0470)],30,Z,(0,y,0),crease=30)); gl.append(lat([(r-.0002,.0490),(r*.6,.0500),(0,.0505)],24,Z,(0,y,0),wear=0))
    bk.append(lat([(.0150,-.046),(.0146,-.0540),(.0150,-.0560),(.0138,-.0600),(.0112,-.0600),(.0094,-.0550)],30,Z,(0,.014,0),crease=30,o=-1)); gl.append(lat([(0,-.0548),(.0096,-.0542)],22,Z,(0,.014,0),wear=0)); mt.append(rod(fillet([(.020,-.018,.0505),(.020,-.018,.056),(.012,-.018,.056),(.012,-.018,.0505)],.003,4),.0014,7))
    write('range2',dict(body=bd,black=bk,glass=gl,metal=mt),dist=.04)
    bk=[];rb=[];br=[]; c=(0,.004,0); bk.append(lat([(.0060,.0560),(.0066,.0605),(.0086,.0600),(.0096,.0560),(.0088,.0500),(.0092,.0360),(.0108,.0300),(.0160,.0265),(.0166,.0240),(.0166,.0060),(.0158,.0052),(.0158,.0030),(.0166,.0022),(.0166,-.0230),(.0150,-.0260)],30,rot('x',math.pi/2),c,crease=26,o=-1)); br.append(lat([(.0163,.0050),(.0163,.0032)],30,rot('x',math.pi/2),c,o=-1))
    q=[];rr=[]
    for i in range(121): u=i/120; q.append((0,.004-.034*u**2,-.024-.112*u)); f=(u*15)%1; rr.append((.0136+.0032*u)*(1+.085*math.sin(math.pi*f)**.6)+(.0022 if u>.965 else 0))
    p=sweep(sec_round(1.,26),np.array(q),scale=np.array(rr),cap=False,wear=0,welds=(0,0)); V=p[0].reshape(121,26,3); du=np.gradient(V,axis=0); dv=np.roll(V,-1,1)-np.roll(V,1,1); N=unit(np.cross(du,dv)); N*=np.sign((N*p[1].reshape(121,26,3)).sum(-1).mean()); p[1]=N.reshape(-1,3); rb.append(p)
    e=np.array(q[-1]); d=unit(e-np.array(q[-2])); rb.append(lat([(.0190,0),(.0165,.0004),(.0150,-.012),(0,-.020)][::1],24,YUP(d),e,wear=0,o=-1)); write('grunt2',dict(black=bk,rubber=rb,brass=br),dist=.03)
    # ------------------------------------------------------------ compass: flat, forward is -z, origin at the pivot of the card
    bd=[];bk=[];br=[];mt=[];lm=[];gs=[]
    bd.append(lat([(0,-.0125),(.030,-.0125),(.0375,-.0120),(.0400,-.0100),(.0408,-.0075),(.0408,-.0015),(.0400,.0000),(.0385,.0003)],56,crease=25)); bk.append(lat([(.0352,.0056),(.0360,.0066),(.0378,.0066),(.0388,.0056)],64,wear=.5,crease=25,o=-1)); bk.append(knurl(.0392,.0004,.0056,60,(0,0,0),np.eye(3),.0009)); bk.append(lat([(.0388,.0056),(.0392,.0056)],60,o=-1)); bk.append(lat([(.0352,.0056),(.0350,-.0040),(0,-.0040)],56,wear=0))
    gs.append(lat([(.0352,.0046),(0,.0050)],48,wear=0,crease=60)); br.append(lat([(.0026,.0006),(.0026,.0018),(.0018,.0028),(0,.0030)],16)); lm.append(rbx((.0011,.0003,.0070),.0001,(0,.0049,-.0312),seg=0)); lm.append(rbx((.0016,.0012,.0042),.0004,(0,.0068,-.0366),seg=0))
    # hinge, cover with sighting slot laid open, thumb loop, rule along the edge
    y=-.0045; bd.append(rbx((.030,.0085,.012),.002,(0,y-.0018,-.0440),wear=.8)); bk.append(rod([(-.021,y+.0045,-.0505),(.021,y+.0045,-.0505)],.0030,12)); 
    for x in(-.0165,.0165): bd.append(rod([(x-.0045,y+.0045,-.0505),(x+.0045,y+.0045,-.0505)],.0040,12))
    cv=[]; r=.0365
    a=np.linspace(0,2*math.pi,73); o=np.column_stack([np.sign(np.cos(a))*np.abs(np.cos(a))**.80*r,np.sign(np.sin(a))*np.abs(np.sin(a))**.80*r]); q=np.column_stack([o[:,0]*.955,o[:,1]*.955]); sl=np.column_stack([np.clip(o[:,0],-.0050,.0050),np.clip(o[:,1],-.0215,.0215)])
    cv.append(g['plate'](sl,q,0,.0028)); cv.append(sweep(sec_round(.0026,8),np.column_stack([o[:-1,0],np.full(72,.0005),o[:-1,1]]),closed=True,cap=False,wear=.8)); mt.append(rod([(0,.0,-.0215),(0,.0,.0215)],.00035,6)); lm+= [move(rbx((.0028,.0008,.0028),.0004,(0,.0016,z),seg=0),rot('x',.10),(0,y+.0045+.0035,-.0505-r-.004)) for z in(-.0265,.0265)]
    Rc=rot('x',.10); tc=(0,y+.0045+.0035,-.0505-r-.004); bd+=[move(p,Rc,tc) for p in cv]; mt[-1]=move(mt[-1],Rc,tc)
    lp=[(.0125*math.cos(t)*1.15,-.0070,.0515-.0115*math.sin(t)*-1) for t in np.linspace(-.65,math.pi+.65,26)]; mt.append(rod(np.array([(.0085,-.0070,.0385)]+lp+[(-.0085,-.0070,.0385)]),.0016,8))
    bk.append(rbx((.0070,.0022,.060),.0008,(-.0425,-.0035,0),wear=.6)); [lm.append(rbx((.0032 if k%5==0 else .0018,.0003,.0004),.0001,(-.0412-(.0032 if k%5==0 else .0018)/2,-.0023,-.027+.0027*k),seg=0,wear=0)) for k in range(21)]
    write('compass',dict(body=bd,black=bk,brass=br,metal=mt,lume=lm,glass=gs),dist=.03)
    n=64; a=np.arange(n)*2*math.pi/n; V=[(0,0,0)]+[(.0338*math.cos(t),0,.0338*math.sin(t)) for t in a]; U=[(.5,.5)]+[(.5+.4995*math.cos(t),.5+.4995*math.sin(t)) for t in a]; write('compass_card',dict(dial=[mk(V,[(0,1,0)]*(n+1),[[0,1+i,1+(i+1)%n] for i in range(n)],uv=U)],black=[lat([(0,-.0010),(.0340,-.0010),(.0342,.0001),(.0337,.0001)],48,wear=0)]),('dial',),dist=.0001)
    F=[[(.050,-.034,.014),(.018,-.0265,-.020),(-.002,-.0245,-.038),(-.018,-.0215,-.050)],[(.037,-.038,.031),(.000,-.0275,.004),(-.024,-.0245,-.011),(-.043,-.0165,-.021)],[(.024,-.040,.047),(-.012,-.0275,.026),(-.035,-.0240,.013),(-.0505,-.0130,.004)],[(.012,-.040,.061),(-.016,-.0275,.047),(-.034,-.0240,.037),(-.047,-.0150,.030)]]
    T=[(.066,-.036,.066),(.064,-.018,.046),(.0565,.0035,.022),(.0480,.0125,.003)]; w=(.064,-.056,.102); cd=unit(A(.42,-.42,.80)); disc=lambda X: np.maximum(np.maximum(np.hypot(X[...,0],X[...,2])-.0405,X[...,1]-.0068),-.0125-X[...,1])
    H=hand(F,T,w,(-.35,1,-.2),cd,disc); a=np.array(w)+cd*.020; write('hand_compass',dict(glove=[H],sleeve=[sleeve(a,a+unit(A(.38,-.52,.76))*.46,.0315,.062,6)]),dist=.03)
