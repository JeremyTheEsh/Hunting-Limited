import numpy as np, json
from where import GAME
from skimage.measure import marching_cubes
from scipy.ndimage import map_coordinates, gaussian_filter
D=GAME+'/data/'; blob=bytearray(); out={}
def smin(a,b,k): q=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-q)+a*q-k*q*(1-q)
class G:
    def __init__(s,lo,hi,h): s.h=h; s.lo=np.array(lo); ax=[np.arange(l,u+h,h) for l,u in zip(lo,hi)]; s.X,s.Y,s.Z=np.meshgrid(*ax,indexing='ij')
    def cone(s,a,b,ra,rb):
        a=np.array(a,float);b=np.array(b,float);d=b-a; t=np.clip(((s.X-a[0])*d[0]+(s.Y-a[1])*d[1]+(s.Z-a[2])*d[2])/(d@d+1e-12),0,1)
        return np.sqrt((s.X-a[0]-d[0]*t)**2+(s.Y-a[1]-d[1]*t)**2+(s.Z-a[2]-d[2]*t)**2)-(ra+(rb-ra)*t)
    def bar(s,a,b,wa,wb,r=.003):   # flat bar: half width in x, half depth across
        a=np.array(a,float);b=np.array(b,float);d=b-a; L=np.hypot(d[1],d[2]); u=d[1:]/L
        t=np.clip(((s.Y-a[1])*u[0]+(s.Z-a[2])*u[1])/L,0,1); al=((s.Y-a[1])*u[0]+(s.Z-a[2])*u[1])-t*L
        n=(s.Y-a[1]-d[1]*t)*-u[1]+(s.Z-a[2]-d[2]*t)*u[0]; x=s.X-a[0]-d[0]*t; hx=wa[0]+(wb[0]-wa[0])*t; hz=wa[1]+(wb[1]-wa[1])*t
        q=[np.abs(x)-hx+r,np.abs(n)-hz+r,np.abs(al)]; return np.sqrt(sum(np.maximum(v,0)**2 for v in q))+np.minimum(np.maximum(q[0],q[1]),0)-r
    def ell(s,c,r): p=np.sqrt(((s.X-c[0])/r[0])**2+((s.Y-c[1])/r[1])**2+((s.Z-c[2])/r[2])**2); return (p-1)*min(r)
    def mesh(s,f,smooth=0):
        if smooth: f=gaussian_filter(f,smooth)
        V,T,_,_=marching_cubes(f,0); g=np.gradient(f); N=np.stack([map_coordinates(x,V.T,order=1) for x in g],1); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
        return V*s.h+s.lo,N,T
def write(name,parts):
    V=[];N=[];I=[];k=0
    for v,n,t in parts: V.append(v);N.append(n);I.append(np.asarray(t)+k);k+=len(v)
    V=np.vstack(V);N=np.vstack(N);I=np.vstack(I); g=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]]); f=(g*N[I[:,0]]).sum(1)>0; I[f]=I[f][:,::-1]
    e=dict(nv=len(V),ni=I.size); e['v']=len(blob); blob.extend(V.astype('<f4').tobytes()); e['n']=len(blob); blob.extend(N.astype('<f4').tobytes()); e['i']=len(blob); blob.extend(I.astype('<i4').tobytes()); out[name]=e; print(name,len(V),len(I))
def tube(p,r,n=10):
    p=np.array(p,float);r=np.broadcast_to(np.array(r,float),(len(p),)); a=np.linspace(0,2*np.pi,n+1);V=[];N=[]
    for i in range(len(p)):
        d=p[min(i+1,len(p)-1)]-p[max(i-1,0)]; d/=np.linalg.norm(d); s=np.cross(d,[.31,.17,.9]); s/=np.linalg.norm(s); t=np.cross(d,s); o=np.cos(a)[:,None]*s+np.sin(a)[:,None]*t; V.append(p[i]+o*r[i]);N.append(o)
    I=[[i*(n+1)+j,i*(n+1)+j+1,(i+1)*(n+1)+j] for i in range(len(p)-1) for j in range(n)]+[[i*(n+1)+j+1,(i+1)*(n+1)+j+1,(i+1)*(n+1)+j] for i in range(len(p)-1) for j in range(n)]
    V=np.vstack(V);N=np.vstack(N)
    for e,s in((0,-1),(len(p)-1,1)):
        c=len(V); d=(p[min(e+1,len(p)-1)]-p[max(e-1,0)]); d=d/np.linalg.norm(d)*s; ring=V[e*(n+1):e*(n+1)+n+1]; V=np.vstack([V,p[e][None],ring]); N=np.vstack([N,np.tile(d,(n+2,1))]); I+=[[c,c+1+j,c+2+j] for j in range(n)]
    return V,N,np.array(I)
# ---------------------------------------------------------------- riser
# milled from one bar of aluminium: a flat, sculpted profile with windows cut clean through it and every edge broken
from scipy.interpolate import PchipInterpolator as PI
g=G((-.030,-.300,-.066),(.072,.300,.040),.0017)
P=[(.012,.285,.004),(.030,.225,-.020),(.050,.150,-.034),(.052,.075,-.034),(.044,.030,-.026),(.010,-.012,-.008),(.0,-.045,.006),(.0,-.095,.004),(.002,-.140,-.012),(.006,-.205,-.026),(.012,-.285,.004)][::-1]
yk=np.array([p[1] for p in P]); yv=g.Y[0,:,0]; ax=lambda v:v[None,:,None]
xc=PI(yk,[p[0] for p in P],extrapolate=True)(yv); zc=PI(yk,[p[2] for p in P],extrapolate=True)(yv); sl=np.gradient(zc,yv); cs=1/np.sqrt(1+sl**2)
hw=np.interp(yv,[-.30,-.262,-.235,-.180,-.135,-.112,-.075,-.040,-.012,.035,.075,.110,.165,.215,.245,.262,.30],[.0165,.0175,.0185,.0225,.0185,.0165,.0170,.0170,.0185,.0165,.0190,.0215,.0225,.0205,.0185,.0175,.0165])
hx=np.interp(yv,[-.30,-.255,-.225,-.140,-.115,-.030,.010,.060,.225,.255,.30],[.0150,.0150,.0078,.0078,.0118,.0118,.0088,.0075,.0078,.0150,.0150])
n=(g.Z-ax(zc))*ax(cs); band=np.abs(n)-ax(hw); x_=np.abs(g.X-ax(xc))
win=None
for y0,y1,lean,rail in((.052,.092,.5,.0058),(.103,.146,-.5,.0060),(.157,.200,.5,.0060),(.211,.240,-.5,.0058),(-.236,-.206,.5,.0058),(-.196,-.150,-.5,.0060)):
    q1=np.abs(n)-(ax(hw)-rail)+.0045; q2=np.abs(g.Y-(y0+y1)/2+lean*n)-(y1-y0)/2+.0045; d=np.sqrt(np.maximum(q1,0)**2+np.maximum(q2,0)**2)+np.minimum(np.maximum(q1,q2),0)-.0045; win=d if win is None else np.minimum(win,d)
f2=np.maximum(band,-win); f2=np.maximum(f2,np.abs(g.Y)-.290)
# a shallow flute down the solid parts, and the chamfer round every edge
fl_=np.abs(n)-(ax(hw)-.0085); ed_=x_-ax(hx)+.0014*np.clip(1-np.maximum(fl_,0)/.002,0,1)*(win>.004)
f=np.maximum(f2,ed_); f=np.maximum(f,(f2+ed_+.0021)*.7071)
f=smin(f,g.cone((0,-.050,.010),(0,-.100,.012),.0122,.0130),.006)
write('riser',[g.mesh(f,.45)])
write('grip',[tube([(0,-.036,.018),(0,-.06,.023),(0,-.09,.0245),(0,-.112,.020)],[.008,.0115,.012,.008],12)])
# split limbs, cams, axles
L=[];C=[]
for s in(1,-1):
    for x in(-.0085,.0085):
        g2=G((x-.008,min(s*.262,s*.405)-.01,-.04),(x+.008,max(s*.262,s*.405)+.01,.085),.0019); q=[(x+.012*(1-t)*.6,s*(.268+.128*t),.002-.020*np.sin(t*3.1)*.6+.060*t**1.6) for t in np.linspace(0,1,7)]; f=None
        for i in range(6): d=g2.bar(q[i],q[i+1],(.0055,.0052-.0005*i),(.0055,.0047-.0005*i),.0015); f=d if f is None else smin(f,d,.004)
        L.append(g2.mesh(f,.5))
    yc=s*.400; zc=.062; g3=G((-.012,yc-.046,zc-.046),(.012,yc+.046,zc+.046),.0017); r=np.hypot(g3.Y-yc-.004*s,g3.Z-zc); f=np.maximum(np.abs(g3.X)-.0042,r-.0385); f=np.maximum(f,-(np.maximum(.0325-0*r,0)*0+np.abs(g3.X)*0+1) if False else f)
    gro=np.hypot(np.abs(g3.X)*1.6,r-.0400)-.0040; f=np.maximum(f,-gro)
    for a in(.5,2.6,4.7): f=np.maximum(f,-(np.hypot(g3.Y-yc-.004*s-.0205*np.cos(a),g3.Z-zc-.0205*np.sin(a))-.0098))
    C.append(g3.mesh(f,.5)); C.append(tube([(-.0155,yc,zc),(.0155,yc,zc)],.0032,8))
for s in(1,-1):          # limb bolts and the blocks they bite into
    C.append(tube([(.012,s*.272,-.034),(.012,s*.272,-.022),(.012,s*.272,-.016)],[.0070,.0085,.0085],18)); C.append(tube([(.012,s*.272,-.0365),(.012,s*.272,-.033)],[.0036,.0036],6))
    for x in(-.0045,.0285): C.append(tube([(x,s*.262,.004),(x,s*.262,.004+.0001)],[.004,.004],10))
write('limbs',L); write('cams',C)
# sight, rest, stabiliser, quiver
hy=.0808; t=np.linspace(0,2*np.pi,41); ring=[(.0405*np.cos(a),hy+.0405*np.sin(a),-.170) for a in t]
write('sight',[tube([(.052,.095,-.045),(.052,.095,-.150)],.0045,8),tube([(.052,.095,-.150),(.047,.088,-.170)],.006,8),tube([(.052,.115,-.045),(.052,.075,-.045)],.0055,8)])
write('housing',[tube(ring,.0042,8),tube([(.041,.081,-.170),(.050,.090,-.166)],.0045,8)])
write('fittings',[tube([(0,-.165,-.030),(0,-.166,-.075),(0,-.167,-.17),(0,-.167,-.20),(0,-.167,-.215)],[.006,.0065,.0065,.0115,.0115],12),tube([(.030,.004,-.012),(.008,-.004,-.012),(.0,-.0062,-.012)],[.0035,.003,.002],6)])
# the quiver: a hollow hood over the broadheads with foam up inside it, two carbon rods, a clamp to the riser and a rubber gripper
qx,qz=.106,-.034
def rbox(g,c,h,r): q=[np.abs(a-b)-e+r for a,b,e in zip((g.X,g.Y,g.Z),c,h)]; return np.sqrt(sum(np.maximum(v,0)**2 for v in q))+np.minimum(np.maximum(np.maximum(q[0],q[1]),q[2]),0)-r
g=G((qx-.034,.150,qz-.064),(qx+.034,.292,qz+.064),.0021)
tp=np.clip((g.Y-.20)/.085,0,1)**2; X0,Z0=g.X.copy(),g.Z.copy(); g.X=qx+(X0-qx)*(1+.30*tp); g.Z=qz+(Z0-qz)*(1+.22*tp)
f=rbox(g,(qx,.218,qz),(.0245,.060,.0525),.016); inn=rbox(g,(qx,.200,qz),(.0212,.0720,.0490),.013); hood=np.maximum(f,-inn)
g.X,g.Z=X0,Z0
for k in(-1,0,1):       # windows cut in the outer face, and a rolled lip round the mouth
    zc=qz+k*.0265; q1=np.abs(Z0-zc-.10*(g.Y-.215))-.0082+.004; q2=np.abs(g.Y-.212)-.0215+.004; d=np.sqrt(np.maximum(q1,0)**2+np.maximum(q2,0)**2)+np.minimum(np.maximum(q1,q2),0)-.004; hood=np.maximum(hood,-np.maximum(d,-(X0-qx-.010)))
lip=rbox(g,(qx,.1625,qz),(.0265,.0045,.0545),.0040); lip=np.maximum(lip,-(rbox(g,(qx,.1625,qz),(.0208,.02,.0488),.012))); hood=smin(np.maximum(hood,.1600-g.Y),lip,.003)
write('qhood',[g.mesh(hood,.45)])
fo=G((qx-.026,.222,qz-.052),(qx+.026,.270,qz+.052),.002); write('qfoam',[fo.mesh(np.maximum(rbox(fo,(qx,.246,qz),(.0195,.018,.0440),.008)+.0006*np.sin(fo.X*2100)*np.sin(fo.Z*1900),-1),.3)])
R=[]
for z in(qz-.026,qz+.026): R.append(tube([(qx-.022,.172,z),(qx-.022,-.205,z)],.0034,10))
write('qrods',R)
# gripper: a rubber bar with five slots, open toward the outside
gr=G((qx-.032,-.212,qz-.052),(qx+.018,-.176,qz+.052),.0014); f=rbox(gr,(qx-.008,-.194,qz),(.0190,.0095,.0475),.005)
for i in range(5):
    z=qz+(i-2)*.0185; f=np.maximum(f,-(np.hypot(gr.X-qx,gr.Z-z)-.0034)); f=np.maximum(f,-np.maximum(np.abs(gr.Z-z)-.0021-.35*np.maximum(gr.X-qx-.004,0),qx-gr.X))
write('qgrip',[gr.mesh(f,.35)])
# the clamp: a dovetail block on the riser, an arm to a cross plate that takes both rods, and a lever that locks it
m=G((.050,.084,qz-.046),(qx-.006,.142,qz+.046),.0015); f=rbox(m,(.062,.113,qz+.002),(.0085,.0230,.0135),.003); f=smin(f,m.cone((.066,.113,qz),(qx-.026,.113,qz),.0095,.0080),.006); f=smin(f,rbox(m,(qx-.022,.113,qz),(.0062,.0105,.0365),.003),.004)
for z in(-.0135,.0135): f=np.maximum(f,-(np.maximum(np.hypot(m.Y-.113,m.Z-qz-z)-.0056,-(m.X-qx+.0185))))
write('qmount',[m.mesh(f,.4),tube([(.070,.128,qz-.004),(.070,.147,qz-.012),(.071,.158,qz-.020)],[.0042,.0036,.0046],10),tube([(.066,.090,qz),(.086,.090,qz)],[.0072,.0072],14)])
# ---------------------------------------------------------------- gloved bow hand (left) and forearm
g=G((-.085,-.20,-.065),(.055,.0,.125),.0023)
f=g.cone((-.012,-.058,.028),(-.010,-.108,.036),.0225,.021); f=smin(f,g.cone((-.012,-.085,.045),(-.030,-.135,.095),.026,.024),.018)
for i,y in enumerate((-.052,-.074,-.095,-.114)):
    r=.0098-.0006*i; a=(-.024,y,.018);b=(-.0235,y+.002,-.018);c=(-.004,y+.003,-.0265);e=(.0155,y+.004,-.018)
    d=smin(g.cone(a,b,r*1.15,r*1.05),g.cone(b,c,r*1.05,r),.004); d=smin(d,g.cone(c,e,r,r*.86),.004); f=smin(f,d,.0055)
d=smin(g.cone((-.010,-.050,.035),(.0135,-.040,.022),.0135,.0115),g.cone((.0135,-.040,.022),(.0175,-.046,-.008),.0115,.0095),.006); f=smin(f,d,.010)
f+=.0008*np.sin(g.X*900)*np.sin(g.Y*700+g.Z*500)*0
write('glove',[g.mesh(f,.8)])
def sleeve(a,b,ra,rb,seed):
    r=np.random.default_rng(seed); n=60;m=36; a=np.array(a,float);b=np.array(b,float); d=(b-a)/np.linalg.norm(b-a); s=np.cross(d,[0,1,.2]);s/=np.linalg.norm(s);t=np.cross(d,s); V=[]
    ph=r.uniform(0,6.28,8); 
    for i in range(n):
        u=i/(n-1)
        for j in range(m+1):
            th=2*np.pi*j/m; w=1+.055*np.sin(u*34+2.2*np.sin(th+ph[0])+ph[1])*(.4+.6*np.sin(th*1+ph[2])**2)+.035*np.sin(u*61+3*np.sin(th*2+ph[3]))+.02*np.sin(3*th+u*9); rr=(ra+(rb-ra)*u)*w
            if u<.05: rr*=.93+.07*u/.05
            V.append(a+(b-a)*u+(np.cos(th)*s+np.sin(th)*t*.94)*rr)
    V=np.array(V); I=[]
    for i in range(n-1):
        for j in range(m): q=i*(m+1)+j; I+=[[q,q+1,q+m+1],[q+1,q+m+2,q+m+1]]
    I=np.array(I); N=np.zeros_like(V); fn=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]])
    for k in range(3): np.add.at(N,I[:,k],fn)
    N.reshape(n,m+1,3)[:,0]+=N.reshape(n,m+1,3)[:,m]; N.reshape(n,m+1,3)[:,m]=N.reshape(n,m+1,3)[:,0]; N/=np.linalg.norm(N,axis=1,keepdims=True); c=a+(b-a)*np.clip(((V-a)@(b-a))/((b-a)@(b-a)),0,1)[:,None]
    if ((V-c)*N).sum()<0: N=-N
    return V,N,I
write('sleeve',[sleeve((-.028,-.128,.088),(-.17,-.37,.50),.036,.064,1)])
# right hand: a loose fist round something held out in front (origin = the thing held)
g=G((-.05,-.13,-.055),(.08,.045,.12),.0023)
f=g.cone((.018,-.030,.012),(.030,-.055,.045),.024,.024); f=smin(f,g.cone((.030,-.055,.045),(.052,-.095,.092),.0245,.0225),.018)
for i in range(4):
    z=-.030+.0205*i; r=.0098-.0005*abs(i-1); a=(.026,-.018,z);b=(.0275,.008,z-.002);c=(.012,.0255,z-.004);e=(-.007,.0265,z-.005)
    d=smin(g.cone(a,b,r*1.15,r*1.05),g.cone(b,c,r*1.05,r),.004); d=smin(d,g.cone(c,e,r,r*.86),.004); f=smin(f,d,.0055)
d=smin(g.cone((.012,-.036,.012),(-.014,-.030,-.004),.0135,.0115),g.cone((-.014,-.030,-.004),(-.024,-.010,-.020),.0115,.0095),.006); f=smin(f,d,.010)
write('fist',[g.mesh(f,.8)]); write('sleeve_r',[sleeve((.050,-.090,.086),(.19,-.33,.50),.035,.064,2)])
# ---------------------------------------------------------------- grunt tube, rangefinder, binoculars, powder bottle
c=[(0,.004,.060),(0,.004,.052),(0,.004,.035),(0,.004,.020),(0,.004,.0195)]; r=[.0085,.0095,.0085,.0100,.0165]
write('grunt_a',[tube(c+[(0,.004,-.022),(0,.004,-.030)],r+[.0165,.0140],18)])
k=[];kr=[]
for i in range(23): u=i/22; k.append((0,.004-.034*u**2,-.030-.105*u)); kr.append((.0145+.003*u)*(1.09 if i%2 else .94))
write('grunt_b',[tube(k,kr,18)])
g=G((-.032,-.032,-.062),(.032,.040,.060),.0021); q=[np.abs(g.X)-.0165,np.abs(g.Y-.004)-.024,np.abs(g.Z)-.045]; f=np.sqrt(sum(np.maximum(v,0)**2 for v in q))+np.minimum(np.maximum(np.maximum(q[0],q[1]),q[2]),0)-.0075
f=smin(f,g.cone((0,.014,.035),(0,.014,.054),.0135,.0135),.004); f=np.maximum(f,-g.cone((0,.014,.050),(0,.014,.062),.0095,.0095)); f=np.maximum(f,-g.cone((0,.014,-.050),(0,.014,-.062),.0105,.0105)); f=np.maximum(f,-g.cone((0,-.010,-.050),(0,-.010,-.062),.0075,.0075)); f=smin(f,g.ell((0,.036,-.005),(.0075,.003,.010)),.002)
write('range',[g.mesh(f,.6)])
g=G((-.072,-.03,-.105),(.072,.042,.072),.0027); f=None
for s in(-1,1):
    d=smin(g.cone((s*.036,.008,-.098),(s*.036,.008,-.045),.0255,.0215),g.cone((s*.036,.008,-.045),(s*.033,.008,.040),.0185,.0165),.010); d=smin(d,g.cone((s*.033,.008,.044),(s*.033,.008,.062),.0185,.0185),.004); d=np.maximum(d,-g.cone((s*.036,.008,-.092),(s*.036,.008,-.12),.0215,.0215)); d=np.maximum(d,-g.cone((s*.033,.008,.056),(s*.033,.008,.09),.0135,.0135)); f=d if f is None else np.minimum(f,d)
f=smin(f,g.cone((-.03,.016,-.030),(.03,.016,-.030),.0095,.0095),.010); f=smin(f,g.cone((-.03,.014,.012),(.03,.014,.012),.008,.008),.008); f=smin(f,g.cone((0,.020,-.032),(0,.020,.030),.0095,.0105),.003)
write('binos',[g.mesh(f,.6)])
write('powder',[tube([(0,-.042,0),(0,-.040,0),(0,.020,0),(0,.030,0),(0,.034,0),(0,.046,0),(0,.066,0)],[.012,.0165,.0165,.012,.0085,.0075,.0028],20)])
open(D+'props.bin','wb').write(blob); json.dump(out,open(D+'props.json','w')); print(len(blob)/1e6,'MB')
