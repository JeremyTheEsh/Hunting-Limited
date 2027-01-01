# data/mesh.bin and mesh.json: the trees and brush of the very first map. The game still uses one of them, t11, the tree the ladder
# stand leans on. Cut out of the first map's script; the rest of that script is gone, because everything else it made has been replaced
import numpy as np, json, math
from where import GAME
rng=np.random.default_rng(11); D=GAME+'/data/'
meshes={}; blob=bytearray()
class M:
    def __init__(s): s.p=[];s.n=[];s.u=[];s.c=[];s.i=[];s.k=0
    def add(s,p,n,u,c,i):
        s.p.append(p);s.n.append(n);s.u.append(u);s.c.append(c);s.i.append(np.asarray(i)+s.k);s.k+=len(p)
def write(name,m):
    if not m.p: return
    a=dict(v=np.vstack(m.p),n=np.vstack(m.n),u=np.vstack(m.u),c=np.vstack(m.c)); i=np.concatenate(m.i); e=dict(nv=len(a['v']),ni=len(i))
    for k,x in a.items(): e[k]=len(blob); blob.extend(x.astype('<f4').tobytes())
    e['i']=len(blob); blob.extend(i.astype('<i4').tobytes()); meshes[name]=e; print(name,e['nv'],e['ni']//3)
def nz(v): return v/(np.linalg.norm(v)+1e-9)
def tube(m,pts,rad,sides,vs=1.25,uw=None,sway=(0,0),gnarl=0.,ph=0.):
    uw=uw or max(1,round(2*math.pi*max(rad)/1.0))
    pts=np.array(pts);n=len(pts); a=np.linspace(0,2*np.pi,sides+1); P=[];N=[];U=[];C=[]; L=0; ref=np.array([.3,.1,1.])
    for k in range(n):
        d=nz(pts[min(k+1,n-1)]-pts[max(k-1,0)]); s=nz(np.cross(d,ref)); t=np.cross(d,s); 
        if k: L+=np.linalg.norm(pts[k]-pts[k-1])
        r=np.cos(a)[:,None]*s+np.sin(a)[:,None]*t; q_=np.full(sides+1,rad[k])
        if gnarl:
            y_=pts[k][1]; fl=math.exp(-max(y_,0)/.38); q_=rad[k]*(1+gnarl*.05*(np.sin(3*a+ph+y_*.7)+.7*np.sin(5*a+2*ph-y_*1.1)+.5*np.sin(2*a+y_*.4))+fl*(.30+.34*np.maximum(np.cos(5*a+ph),0)**1.5+.16*np.maximum(np.cos(3*a-ph),0)))
        P.append(pts[k]+r*q_[:,None]);N.append(r);U.append(np.stack([a/6.2832*uw,np.full(sides+1,L/vs)],1)); w=sway[0]+(sway[1]-sway[0])*k/(n-1); C.append(np.tile([w,1,1,1],(sides+1,1)))
    I=[]; q=sides+1
    for k in range(n-1):
        for j in range(sides): A=k*q+j; I+=[A,A+q,A+1,A+1,A+q,A+q+1]
    m.add(np.vstack(P),np.vstack(N),np.vstack(U),np.vstack(C),I)
def quad(m,base,up,side,w,h,sway,shade=1.):
    n=nz(np.cross(side,up)); n=nz(n*.5+np.array([0,.8,0])); P=np.array([base-side*w/2,base+side*w/2,base+side*w/2+up*h,base-side*w/2+up*h])
    m.add(P,np.tile(n,(4,1)),np.array([[0,1],[1,1],[1,0],[0,0]],float),np.tile([sway,shade,1,1],(4,1)),[0,1,2,0,2,3])
def rvec(): return nz(rng.standard_normal(3))
def grow(far,seed,height,r0,first,nb,leafn,leafsz,lev=3,up=.55):
    global rng; keep=rng; rng=np.random.default_rng(seed); w=M(); l=M(); sd=[20,7,4,3] if not far else [7,3,3,3]
    lean=rng.normal(0,.03,2); wob=rng.normal(0,.12,(9,2)); K=9
    tp=[np.array([lean[0]*height*t+wob[k,0]*t*2,height*t,lean[1]*height*t+wob[k,1]*t*2]) for k,t in enumerate(np.linspace(0,1,K))]; tp[0]=np.array([tp[0][0],-1.1,tp[0][2]])
    rd=[r0*(1.45 if k==0 else 1.0)*(1-.9*(k/(K-1))**1.15) for k in range(K)]
    rd[0]=r0
    base=[(0,.0),(.14,.0),(.34,.0),(.7,.0),(1.3,.0)] if not far else [(0,.0),(.6,0)]; y1=tp[1][1]
    ins=[tp[0]*(1-(y+1.1)/(y1+1.1))+tp[1]*((y+1.1)/(y1+1.1)) for y,_ in base if y<y1*.8]; tp2=[tp[0]]+ins+tp[1:]; rd2=[r0]+[r0*(1-.02*k) for k in range(len(ins))]+rd[1:]
    tube(w,tp2,rd2,sd[0],sway=(0,.35),gnarl=1.,ph=seed*1.7); tp=np.array(tp)
    def leaves(p,d,sw):
        if rng.random()<leafn: 
            for _ in range(1 if far else 2):
                s=nz(np.cross(d,rvec())); quad(l,p-d*.15,nz(d+rvec()*.4),s,leafsz*(1.5 if far else 1),leafsz*(1.5 if far else 1),sw+.35,rng.uniform(.75,1.1))
    def br(p,d,L,r,lv):
        n=5 if lv==1 else 4; q=[p]; dd=d
        for k in range(n-1): dd=nz(dd+rvec()*.22+np.array([0,.10 if lv<3 else .04,0])); q.append(q[-1]+dd*L/(n-1))
        if not(far and lv>=3): tube(w,q,[r*(1-.82*k/(n-1)) for k in range(n)],sd[lv],sway=(.3,.5+.15*lv))
        if lv<lev:
            for k in range(1,n):
                for _ in range(2 if lv==1 else 1+(rng.random()<.6)):
                    e=nz(nz(np.cross(dd,rvec()))*.85+dd*.75+np.array([0,.1,0])); br(q[k],e,L*rng.uniform(.38,.62),r*(1-.82*k/(n-1))*.72+.004,lv+1)
        if lv>=lev-1: leaves(q[-1],dd,.6)
    for i in range(nb):
        t=first+(1-first)*(i+rng.random())/nb*.98; k=np.interp(t,np.linspace(0,1,len(tp)),np.arange(len(tp))); p=tp[int(k)]*(1-k%1)+tp[min(int(k)+1,len(tp)-1)]*(k%1)
        a=i*2.4+rng.normal(0,.4); el=rng.uniform(.15,.5)+up*t; d=nz(np.array([math.cos(a),el,math.sin(a)])); L=height*.36*(1.15-t)**.7*rng.uniform(.75,1.15); br(p,d,L,r0*.42*(1.12-t),1)
    rng=keep; return w,l
def cedar(seed,h,far):
    global rng; keep=rng; rng=np.random.default_rng(seed); w=M();l=M(); tube(w,[[0,-.2,0],[0,h*.95,0]],[.11,.02],6)
    n=26 if far else 80
    for i in range(n):
        t=(i+rng.random())/n; a=i*2.4; R=h*.23*(1-t)**.75+.12; y=h*(.05+.8*t); d=nz(np.array([math.cos(a),.9,math.sin(a)])); s=nz(np.cross(d,[0,1,0])); z=R*(2.3 if far else 1.9); quad(l,np.array([math.cos(a)*R*.05,y,math.sin(a)*R*.05]),d,s,z,z,.2+.3*t,rng.uniform(.7,1.05))
    rng=keep; return w,l
for far in(0,1): w,l=grow(far,142,19,.24,.60,9,.2,.62); write(f't11_{"f" if far else "n"}_w',w); write(f't11_{"f" if far else "n"}_l',l)
for i,(h,r,f,nb,lf) in enumerate([(20,.24,.34,15,.08),(17,.19,.30,13,.02),(22,.30,.38,16,.20),(18,.20,.36,13,.05),(14,.13,.32,11,.03)]):
    for far in(0,1): w,l=grow(far,100+i,h,r,f,nb,lf,.62); write(f't{i}_{"f" if far else "n"}_w',w); write(f't{i}_{"f" if far else "n"}_l',l)
for i,(h,r,lf) in enumerate([(4.5,.035,.35),(3.2,.026,.95)]):
    for far in(0,1): w,l=grow(far,200+i,h,r,.22,9,lf,.42,2,.4); write(f't{5+i}_{"f" if far else "n"}_w',w); write(f't{5+i}_{"f" if far else "n"}_l',l)
for i,h in enumerate((5.5,3.6)):
    for far in(0,1): w,l=cedar(300+i,h,far); write(f't{7+i}_{"f" if far else "n"}_w',w); write(f't{7+i}_{"f" if far else "n"}_l',l)
for far in(0,1): # tall tangled bramble
    r2=np.random.default_rng(41); w=M();l=M()
    for k in range(12 if far else 30):
        a=r2.uniform(0,6.28);R=r2.uniform(.4,1.15);h=r2.uniform(.8,1.75); q=[np.array([math.cos(a)*R*t+.12*math.cos(a*3),h*math.sin(t*2.3),math.sin(a)*R*t+.12*math.sin(a*3)]) for t in((0,.33,.66,1) if far else np.linspace(0,1,9))]; tube(w,q,[.012,.010,.008,.003] if far else list(np.linspace(.0085,.0025,9)),3 if far else 4,sway=(.1,.7))
        for j_ in range(1 if far else 2):
            qq=q if far else q[::3] if len(q)==9 else q; qq=[q[0],q[3],q[5],q[8]] if not far else q; c=qq[1+j_%2]*.6+qq[2]*.4; sz=(1.0 if far else .66)*r2.uniform(.8,1.2); quad(l,c-np.array([0,sz*.45,0]),nz(np.array([math.cos(a)*.5,1,math.sin(a)*.5])),nz(np.array([-math.sin(a+j_),0,math.cos(a+j_)])),sz,sz,.6,r2.uniform(.65,1.05))
    write(f't9_{"f" if far else "n"}_w',w); write(f't9_{"f" if far else "n"}_l',l)
for far in(0,1): # low briars and dead ferns
    r2=np.random.default_rng(43); w=M();l=M()
    for k in range(4 if far else 9):
        a=r2.uniform(0,6.28);R=r2.uniform(.1,.6); c=np.array([math.cos(a)*R,-.04,math.sin(a)*R]); sz=r2.uniform(.6,.95)*(1.3 if far else 1); quad(l,c,nz(np.array([math.cos(a)*.35,1,math.sin(a)*.35])),nz(np.array([-math.sin(a*2.3),0,math.cos(a*2.3)])),sz,sz*.85,.5,r2.uniform(.6,1.0))
        tube(w,[c,c+np.array([math.cos(a)*.2,.4,math.sin(a)*.2]),c+np.array([math.cos(a)*.45,.62,math.sin(a)*.45])],[.007,.005,.002],3,sway=(.1,.6))
    write(f't12_{"f" if far else "n"}_w',w); write(f't12_{"f" if far else "n"}_l',l)
for far in(0,1): m=M(); tube(m,[[-3,.1,0],[-1,.16,.1],[1.2,.13,.05],[3.2,.12,-.2]],[.17,.16,.13,.08],6 if far else 10); write(f't10_{"f" if far else "n"}_w',m)
open(D+'mesh.bin','wb').write(blob); json.dump(meshes,open(D+'mesh.json','w')); print(len(blob)/1e6,'MB', 'trunk radii')
