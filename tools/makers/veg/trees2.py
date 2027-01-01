from veg import *; import json,sys
D=GAME+'/data/'; R=np.random.default_rng(1)
class M:
    def __init__(s): s.p=[];s.n=[];s.u=[];s.c=[];s.i=[];s.k=0
    def add(s,p,n,u,c,i): s.p.append(np.asarray(p,float));s.n.append(np.asarray(n,float));s.u.append(np.asarray(u,float));s.c.append(np.asarray(c,float));s.i.append(np.asarray(i)+s.k);s.k+=len(p)
    def all(s): return np.vstack(s.p),np.vstack(s.n),np.vstack(s.u),np.vstack(s.c),np.concatenate(s.i)
def rv(): return nz(R.standard_normal(3))
def tube(m,pts,rad,sides,vs=1.25,uw=None,sway=(0,0),flare=0.,ph=0.,rough=0.,butt=None,shade=1.):
    uw=uw or max(1,round(2*math.pi*max(rad)/1.0)); pts=np.array(pts,float); n=len(pts); a=np.linspace(0,2*np.pi,sides+1); P=[];N=[];U=[];C=[];L=0; ref=np.array([.3,.1,1.])
    for k in range(n):
        d=nz(pts[min(k+1,n-1)]-pts[max(k-1,0)]); s=nz(np.cross(d,ref)); t=np.cross(d,s)
        if k: L+=np.linalg.norm(pts[k]-pts[k-1])
        r=np.cos(a)[:,None]*s+np.sin(a)[:,None]*t; q=np.full(sides+1,rad[k])
        if rough: q=q*(1+rough*(np.sin(3*a+ph+pts[k][1]*.7)+.6*np.sin(5*a+2*ph-pts[k][1])))
        if flare: q=q*(1+flare*math.exp(-max(pts[k][1],0)/.30)*(.5+.5*np.maximum(np.cos(4*a+ph),0)))
        if butt: q=q*(1+butt*math.exp(-max(pts[k][1],0)/1.1)*(.7+.75*np.abs(np.cos(3.5*a+ph))**1.5))      # swamp trees: fluted, swollen feet
        P.append(pts[k]+r*q[:,None]);N.append(r);U.append(np.stack([a/6.2832*uw,np.full(sides+1,L/vs)],1)); w=sway[0]+(sway[1]-sway[0])*k/(n-1); C.append(np.tile([w,shade,1,1],(sides+1,1)))
    I=[];q=sides+1
    for k in range(n-1):
        for j in range(sides): A=k*q+j; I+=[A,A+q,A+1,A+1,A+q,A+q+1]
    m.add(np.vstack(P),np.vstack(N),np.vstack(U),np.vstack(C),I)
def card(m,cell,base,up,side,w,h,sway,shade,cen=None,cols=2,soft=.65,bend=0.):
    up=nz(up); side=nz(side-np.dot(side,up)*up); f=nz(np.cross(side,up)); f=f if f[1]>=0 else -f
    x0,y0=(cell%cols)/cols,(cell//cols)/cols; e=.004; u=[(x0+e,y0+1/cols-e),(x0+1/cols-e,y0+1/cols-e),(x0+1/cols-e,y0+e),(x0+e,y0+e)]; P=np.array([base-side*w/2,base+side*w/2,base+side*w/2+up*h,base-side*w/2+up*h]); 
    if bend: P[2:]+=np.array([0,-bend*h,0])
    N=[]
    for p in P: o=nz((p-cen)*np.array([1,.8,1])) if cen is not None else np.array([0,1.,0]); N.append(nz(o*soft+f*(1-soft)+np.array([0,.25,0])))
    m.add(P,N,u,[[sway*.75,shade*.92,1,1]]*2+[[sway,shade,1,1]]*2,[0,1,2,0,2,3])
fam_=lambda n:n.rstrip('0123456789')
def pine(sd,h,r,first,nb,cs,lod,clumps=7,pole=False):
    global R; R=np.random.default_rng(sd); w=M();l=M(); K=15; ln=R.normal(0,.016,2)*h; wb=R.normal(0,.09,(K,2))
    ts=np.array([0,.012,.03,.06,.1,.17,.25,.34,.43,.52,.62,.72,.82,.92,1.]); tp=np.array([[ln[0]*t**1.5+wb[k,0]*t*1.6,h*t-(1.0 if k==0 else 0),ln[1]*t**1.5+wb[k,1]*t*1.6] for k,t in enumerate(ts)]); rd=r*(1-.88*ts**1.25)
    at=lambda t:np.array([np.interp(t,ts,tp[:,k]) for k in range(3)])
    if lod==0: tube(w,tp,rd,16,1.6,sway=(0,.30),flare=.38,ph=sd,rough=.018)
    else: s=[0,2,5,8,10,12,14]; tube(w,tp[s],rd[s],6,1.6,sway=(0,.30),flare=.2,ph=sd)
    cen=at(first*.45+.55)
    for i in range(int(9+R.integers(7)) if not pole else 9):    # dead stubs below the crown
        t=R.uniform(first*.10,first*1.02); a=R.uniform(0,6.28); d=nz([math.cos(a),R.uniform(-.1,.3),math.sin(a)]); L=R.uniform(.4,1.9)*(1 if R.random()<.7 else .4); p=at(t); 
        if lod==0: tube(w,[p,p+d*L*.5+[0,.03,0],p+d*L-[0,.06*L,0]],[.022,.015,.006],4,sway=(.2,.3))
    for i in range(nb):
        t=first+(1-first)*((i+R.uniform(0,.9))/nb)**.92*.985; u=(t-first)/(1-first); a=i*2.39996+R.normal(0,.5); L=h*(.165 if not pole else .12)*(math.sin(min(1,u*1.25+.22)*math.pi*.62)**.8)*(1.12-u*.72)*R.uniform(.65,1.25); el=lerp(-.05,.95,u)+R.normal(0,.13); d=nz([math.cos(a),el,math.sin(a)]); p=at(t); q=[p]
        for k in range(4): d=nz(d+rv()*.13+np.array([0,.085,0])); q.append(q[-1]+d*L/4)
        rb=np.interp(t,ts,rd)*.36+.012
        if lod==0: tube(w,q,np.linspace(rb,.010,5),5,sway=(.3,.6))
        elif lod==1: tube(w,[q[0],q[2],q[4]],[rb,rb*.6,.012],3,sway=(.3,.6))
        n=clumps if lod==0 else max(4,int(clumps*.55)); sz=cs*(1 if lod==0 else 1.28)
        for k in range(n):
            f=1-(k/n)**1.2*.62*(1 if L>1.6 else .8); x=f*4; j=min(int(x),3); b=q[j]*(1-(x-j))+q[j+1]*(x-j); o=nz(d*.8+rv()*.75+np.array([0,.42,0])) if k else nz(d+[0,.15,0]); 
            c=b+rv()*np.array([.40,.20,.40])*L*.24*(k>0); s=sz*R.uniform(.75,1.15)*(.8+.2*min(1,L/2.5)); lit=.62+.38*min(1,np.linalg.norm((c-cen)/np.array([L+1e-3,h*(1-first)*.5,L+1e-3]))); 
            if lod==0 and k<3 and L>1.2: tube(w,[q[max(j-1,0)],(q[j]+c)/2,c],[.012,.009,.004],3,sway=(.5,.7))
            card(l,int(R.integers(4)),c-o*s*.18,o,rv(),s,s*1.16,.75,lit*R.uniform(.82,1.12),cen)
    return w,l
def lerp(a,b,t): return a+(b-a)*t
def ypine(sd,h,lod,atl=4):                      # planted pines in a cutover, green to the ground
    global R; R=np.random.default_rng(sd); w=M();l=M(); r=.010+.011*h; ln=R.normal(0,.03,2)*h; top=np.array([ln[0],h,ln[1]]); tube(w,[[0,-.2,0],top*.5+[R.normal(0,.03),0,0],top],[r,r*.65,.006],6 if lod==0 else 4,sway=(0,.5)); wh=max(4,int(h*2.6)); cen=np.array([0,h*.45,0])
    if lod==1: wh=max(3,wh//2+1)
    for i in range(wh):
        u=(i+.35)/wh; y=h*u; nb=(5 if lod==0 else 3)+(R.random()<.5); L=(h*.32*(1-u)**.8+.16)*R.uniform(.85,1.15); ph=R.uniform(0,6.28)
        for k in range(nb):
            a=ph+k*6.283/nb+R.normal(0,.2); d=nz([math.cos(a),.35+.75*u,math.sin(a)]); p=top*u; e=p+d*L*.75; e[1]+=.10*L
            if lod==0: tube(w,[p,(p+e)/2,e],[.006+.004*h*.4,.006,.004],3,sway=(.3,.6))
            m=(1 if L<.45 else (2 if L<.85 else 3)) if lod==0 else 1; sz=.62*(1 if lod==0 else 1.5)*(.8+.12*h)
            for j in range(m): b=p+(e-p)*(1-.36*j); o=nz(d+rv()*.35+[0,.25,0]); cell=3 if (u<.45 and R.random()<.16) else int(R.integers(3)); card(l,cell,b-o*sz*.42,o,rv(),sz*.95,sz*1.05,.5+.3*u,(.62+.42*min(1,u+.35*(1-j/3)))*R.uniform(.85,1.12),cen,soft=.55)
    card(l,0,top-[0,.30,0],[0,1,0],rv(),.62,.68,.8,1.05,cen); card(l,1,top-[0,.30,0],[0,1,0],rv(),.62,.68,.8,1.05,cen); return w,l
def bush(sd,h,wd,lod,n,cs,first=.08,stems=1,kind='holly'):       # holly and leafy understory trees
    global R; R=np.random.default_rng(sd); w=M();l=M(); cen=np.array([0,h*.45,0])
    for s_ in range(stems):
        ln=R.normal(0,.05 if stems==1 else .16,2)*h; H=h*(1 if s_==0 else R.uniform(.6,.9)); tp=np.array([[0+s_*.08*math.cos(s_*2),-.3,s_*.08*math.sin(s_*2)],[ln[0]*.25,H*.35,ln[1]*.25],[ln[0]*.6,H*.7,ln[1]*.6],[ln[0],H,ln[1]]]); r=.012+.0085*h; tube(w,tp,[r,r*.75,r*.45,.006],8 if lod==0 else 4,sway=(0,.5)); m=(n if lod==0 else max(6,int(n*.36)))//stems
        for i in range(m):
            u=first+(1-first)*((i+R.random())/m)*.98; y=u*H; a=i*2.39996+R.normal(0,.4); prof=(math.sin(min(1.,(u-first)/(1-first)*1.05+.17)*math.pi*.80)**.7 if kind=='holly' else math.sin(min(1.,u*.85+.12)*math.pi)**.6); L=wd*prof*R.uniform(.35,1.05); d=nz([math.cos(a),.25+.55*u,math.sin(a)]); p=np.array([np.interp(y,tp[:,1],tp[:,k]) for k in range(3)]); e=p+d*L
            if lod==0 and L>.25 and i%2==0: tube(w,[p,(p+e)/2+[0,.05,0],e],[.004+.0016*h,.005,.003],3,sway=(.3,.6))
            sz=cs*(1 if lod==0 else 1.6)*R.uniform(.8,1.2); o=nz(d*.8+rv()*.6+[0,.30,0]); card(l,int(R.integers(4)),e-o*sz*.45,o,rv(),sz,sz,.45+.35*u,(.50+.55*min(1,(L/wd)*.8+.25*u))*R.uniform(.85,1.12),cen,soft=.6 if kind=='holly' else .3)
    return w,l
def snag(sd,h,r,lod):
    global R; R=np.random.default_rng(sd); w=M(); ln=R.normal(0,.05,2)*h; ts=np.linspace(0,1,10 if lod==0 else 4); tp=[[ln[0]*t*t+R.normal(0,.05)*t,h*t-(.6 if t==0 else 0),ln[1]*t*t+R.normal(0,.05)*t] for t in ts]; tube(w,tp,r*(1-.62*ts),12 if lod==0 else 5,1.5,sway=(0,.1),flare=.3,ph=sd,rough=.03); tp=np.array(tp)
    e=tp[-1]; tube(w,[e-[0,.05,0],e+[.03,.18,.02],e+[.06,.42,.02]],[r*.38,r*.22,.004],6,sway=(.1,.1))
    for i in range(8 if lod==0 else 4):
        t=R.uniform(.3,.97); p=np.array([np.interp(t,ts,tp[:,k]) for k in range(3)]); a=R.uniform(0,6.28); d=nz([math.cos(a),R.uniform(.1,.9),math.sin(a)]); L=R.uniform(.3,2.2)*(h/10); q=[p]; 
        for k in range(4): d=nz(d+rv()*.28); q.append(q[-1]+d*L/4)
        tube(w,q,np.linspace(r*.30,.012,5),5 if lod==0 else 3,sway=(.1,.2))
    return w,M()
def hard(sd,h,r,first,nb,lod,leafk=None,butt=None,cs=1.9,tint=1.):    # bare hardwoods: real limbs, photographed-fine twigs at the ends
    global R; R=np.random.default_rng(sd); w=M();l=M(); K=12; ts=np.linspace(0,1,K)**1.25; wb=R.normal(0,.16,(K,2)); wb=(wb+np.roll(wb,1,0)+np.roll(wb,-1,0))*.55; wb[:4]*=np.array([0,.3,.5,.8])[:,None]; ln=R.normal(0,.03,2)*h; tp=np.array([[ln[0]*t+wb[k,0]*t*2,h*t-(1.0 if k==0 else 0),ln[1]*t+wb[k,1]*t*2] for k,t in enumerate(ts)]); rd=r*(1-.9*ts**1.1)
    if lod==0: tube(w,tp,rd,16 if butt else 14,1.5,sway=(0,.35),flare=0 if butt else .45,ph=sd,rough=.025,butt=butt)
    else: s=[0,1,3,5,8,11]; tube(w,tp[s],rd[s],6,1.5,sway=(0,.35),butt=butt,ph=sd)
    at=lambda t:np.array([np.interp(t,ts,tp[:,k]) for k in range(3)]); cen=at(.75)
    def limb(p,d,L,rr,lv):
        n=5; q=[p]
        for k in range(n-1): d=nz(d+rv()*.24+np.array([0,.10,0])); q.append(q[-1]+d*L/(n-1))
        if lod==0 or lv==1: tube(w,q if lod==0 else [q[0],q[2],q[4]],np.linspace(rr,rr*.25,5 if lod==0 else 3),[6,4,3][lv-1] if lod==0 else 3,sway=(.3,.5+.1*lv))
        if lv<2:
            for k in (1,2,2,3,3,4): 
                if R.random()<.9: limb(q[k],nz(d*.7+nz(np.cross(d,rv()))*.8+[0,.12,0]),L*R.uniform(.38,.62),rr*(1-.18*k)*.55+.004,lv+1)
        if lv==2 or lv==1:
            for _ in range(2 if lod==0 else 1): s=cs*R.uniform(.75,1.2)*(1 if lod==0 else 1.35); o=nz(d+rv()*.45); b=q[-1] if lv==1 or R.random()<.6 else q[2]; card(l,int(R.integers(4)),b-o*s*.06,o,rv(),s,s,.75,tint*R.uniform(.8,1.1),None,soft=.2)
    for i in range(nb): t=first+(1-first)*(i+R.random())/nb*.98; a=i*2.4+R.normal(0,.4); limb(at(t),nz([math.cos(a),R.uniform(.25,.6)+.6*t,math.sin(a)]),h*.27*(1.2-t)**.75*R.uniform(.7,1.2),r*.42*(1.12-t),1)
    return w,l
def treetop(sd,L,lod):                          # a blown-down top lying on its limbs
    global R; w,l=hard(sd,L,.085+.006*L,.18,7,lod,cs=1.3); th=1.38; c,s=math.cos(th),math.sin(th); Q=np.array([[1,0,0],[0,c,-s],[0,s,c]])
    def turn(m,sq):
        for k in range(len(m.p)): p=m.p[k]@Q.T; p[:,1]=np.where(p[:,1]<0,p[:,1]*.12,p[:,1]*.80)+.09; m.p[k]=p; m.n[k]=m.n[k]@Q.T; m.c[k]=m.c[k]*np.array([.25,1,1,1])
    turn(w,0); turn(l,0); return w,l
def clump(sd,cells,n,rad,sz,lod,tilt=.35,sway=.7,stem=None,shade=(.65,1.1),low=0.,flat=False):
    global R; R=np.random.default_rng(sd); w=M();l=M(); n=n if lod==0 else max(3,int(n*.42))
    for i in range(n):
        a=R.uniform(0,6.28); r=rad*math.sqrt(R.random()); b=np.array([math.cos(a)*r,-.03-low*R.random(),math.sin(a)*r]); s=R.uniform(*sz)*(1 if lod==0 else 1.35); up=nz([math.cos(a)*tilt*r/max(rad,.01),1,math.sin(a)*tilt*r/max(rad,.01)]); a2=R.uniform(0,6.28); card(l,cells[R.integers(len(cells))],b,up,np.array([math.cos(a2),0,math.sin(a2)]),s,s,sway,R.uniform(*shade),np.array([0,-.4,0]) if not flat else np.array([0,-9.,0]),soft=.7 if not flat else .97)
    if stem and lod==0:
        for i in range(stem[0]):
            a=R.uniform(0,6.28); r0=rad*.7*R.random(); p=np.array([math.cos(a)*r0,-.05,math.sin(a)*r0]); d=nz([R.normal(0,.5),1.1,R.normal(0,.5)]); q=[p]
            for k in range(7): d=nz(d+rv()*.30+np.array([0,.12-.10*k,0])); q.append(q[-1]+d*stem[1]/7)
            tube(w,q,np.linspace(stem[2],stem[2]*.4,8),4,sway=(.1,.6))
    return w,l
def knee(sd,lod):
    global R; R=np.random.default_rng(sd); w=M()
    for i in range(7): a=R.uniform(0,6.28); r=.75*math.sqrt(R.random()); h=R.uniform(.12,.55); p=np.array([math.cos(a)*r,-.2,math.sin(a)*r]); tube(w,[p,p+[0,.2+h*.5,0],p+[.01,.2+h*.9,0],p+[.01,.2+h,.01]],[.085,.055,.040,.012],7 if lod==0 else 4,ph=i,rough=.06)
    return w,M()
KIND=[('pine0',lambda q:pine(21,27,.235,.56,40,1.08,q,17),'pinebark','pine'),('pine1',lambda q:pine(22,24,.20,.60,35,1.05,q,16),'pinebark','pine'),('pine2',lambda q:pine(23,30,.275,.58,46,1.15,q,18),'pinebark','pine'),('pine3',lambda q:pine(24,21,.155,.52,33,1.0,q,14),'pinebark','pine'),
 ('pole0',lambda q:pine(25,15,.095,.42,22,.92,q,7,True),'pinebark','pine'),('pole1',lambda q:pine(26,11,.075,.32,20,.88,q,7,True),'pinebark','pine'),
 ('ypine0',lambda q:ypine(31,1.5,q),'pinebark','pinetuft'),('ypine1',lambda q:ypine(32,2.5,q),'pinebark','pinetuft'),('ypine2',lambda q:ypine(33,3.9,q),'pinebark','pinetuft'),
 ('holly0',lambda q:bush(41,2.6,1.05,q,120,.92),'bark3','holly'),('holly1',lambda q:bush(42,4.8,1.5,q,205,1.05),'bark3','holly'),('holly2',lambda q:bush(43,8.0,1.9,q,280,1.25,.10),'bark3','holly'),
 ('gum0',lambda q:bush(51,4.6,1.5,q,34,1.05,.22,1,'gum'),'bark4','gum'),('gum1',lambda q:bush(52,7.0,2.0,q,48,1.2,.25,1,'gum'),'bark4','gum'),
 ('snag0',lambda q:snag(61,11,.17,q),'snagbark',None),('snag1',lambda q:snag(62,7,.13,q),'snagbark',None),
 ('oak0',lambda q:hard(71,22,.24,.34,13,q),'bark','bare'),('oak1',lambda q:hard(72,19,.19,.36,12,q),'bark4','bare'),('oak2',lambda q:hard(73,17,.15,.38,11,q),'bark2','bare'),('slim0',lambda q:hard(74,11,.07,.36,8,q,cs=1.4),'bark4','bare'),('slim1',lambda q:hard(75,7.5,.042,.28,8,q,cs=1.15),'bark2','bare'),
 ('cyp0',lambda q:hard(81,23,.30,.50,15,q,butt=1.05,cs=1.7),'cypbark','bare'),('cyp1',lambda q:hard(82,18,.22,.46,13,q,butt=1.0,cs=1.6),'cypbark','bare'),
 ('top0',lambda q:treetop(91,7.5,q),'bark4','bare'),('top1',lambda q:treetop(92,5.5,q),'snagbark','bare'),
 ('briar0',lambda q:clump(101,[0,1,2],20,1.05,(.95,1.5),q,.45,.55,(14,2.1,.0045)),'vine','greenbriar'),('briar1',lambda q:clump(102,[1,2,3,0],13,.75,(.75,1.15),q,.5,.55,(9,1.5,.004)),'vine','greenbriar'),('briar2',lambda q:clump(103,[0,2,2],24,.85,(1.3,2.0),q,.25,.5,(12,2.8,.005),low=0),'vine','greenbriar'),
 ('reed0',lambda q:clump(111,[0,1,1],9,.55,(1.5,2.1),q,.22,.9),None,'reeds'),('reed1',lambda q:clump(112,[1,0],7,.40,(1.1,1.6),q,.25,.9),None,'reeds'),
 ('sedge0',lambda q:clump(121,[2,3,2],7,.38,(.75,1.15),q,.55,1.,shade=(.78,1.1),flat=True),None,'reeds'),('sedge1',lambda q:clump(122,[3,3,2],6,.40,(.45,.75),q,.7,1.,shade=(.78,1.1),flat=True),None,'reeds'),
 ('knee0',lambda q:knee(131,q),'cypbark',None)]
RAD={'pine0':.235,'pine1':.20,'pine2':.275,'pine3':.155,'pole0':.095,'pole1':.075,'snag0':.17,'snag1':.13,'oak0':.24,'oak1':.19,'oak2':.15,'slim0':.07,'slim1':.045,'cyp0':.42,'cyp1':.32,'ypine2':.05,'holly1':.05,'holly2':.08,'gum0':.05,'gum1':.07}
TALL=[k[0] for k in KIND if k[0].rstrip('0123456789') in('pine','pole','ypine','holly','gum','snag','oak','slim','cyp')]
if __name__=='__main__':
    blob=bytearray(); meta={}
    from scipy import ndimage
    # bleached dead wood, swamp bark and vine skin come from barks we already have
    b=cv2.imread(T+'bark4.png')[...,:3].astype(np.float32); l=b.mean(-1,keepdims=True); cv2.imwrite(T+'snagbark.png',np.uint8(np.clip((l+(b-l)*.35)*np.array([.96,1.,1.04])*1.22+12,0,255))); cv2.imwrite(T+'snagbark_n.png',cv2.imread(T+'bark4_n.png'))
    b=cv2.imread(T+'bark.png')[...,:3].astype(np.float32); l=b.mean(-1,keepdims=True); cv2.imwrite(T+'cypbark.png',np.uint8(np.clip((l+(b-l)*.6)*np.array([.93,.98,1.08])*.95,0,255))); cv2.imwrite(T+'cypbark_n.png',cv2.imread(T+'bark_n.png'))
    TX={}
    def tx(n):
        if n not in TX: i=cv2.imread(T+n+'.png',-1); i=cv2.cvtColor(i,cv2.COLOR_BGRA2RGBA) if i.shape[2]==4 else cv2.cvtColor(i,cv2.COLOR_BGR2RGBA); i=cv2.resize(i,(1024,1024),interpolation=cv2.INTER_AREA) if i.shape[0]>1024 else i; TX[n]=i.astype(np.float32)/255
        return TX[n]
    CW,CH=512,1024; cols=8; n=len(TALL)*2; rows=math.ceil(n/cols); A=np.zeros((rows*CH,cols*CW,3),np.float32); AA=np.zeros((rows*CH,cols*CW),np.float32); info={}
    views=[]
    for name,f,wood,leaf_ in KIND:
        m0=None
        for lod in(0,1):
            w,l=f(lod)
            for tag,m in(('w',w),('l',l)):
                if not m.p or (tag=='w' and wood is None): continue
                p,nn,u,c,i=m.all(); e=dict(nv=len(p),ni=len(i))
                for k,x in dict(v=p,n=nn,u=u,c=c).items(): e[k]=len(blob); blob.extend(x.astype('<f4').tobytes())
                e['i']=len(blob); blob.extend(i.astype('<i4').tobytes()); e['mat']=wood if tag=='w' else leaf_; meta[f'{name}_{"nf"[lod]}_{tag}']=e
            if lod==0: m0=(w,l)
        t=lambda q:sum(meta[k]['ni']//3 for k in meta if k.startswith(name+'_'+q)); h=max((x.max(0)[1] for m in m0 for x in m.p)); wd=max((np.abs(x[:,[0,2]]).max() for m in m0 for x in m.p)); print(name,t('n'),t('f'),'h %.1f r %.1f'%(h,wd),flush=True)
        if name in TALL:
            vs=[];ts=[];k=0; tex=[]
            for m,tn in((m0[0],wood),(m0[1],leaf_)):
                if tn is None or not m.p: continue
                p,nn,u,c,i=m.all(); vs.append(np.hstack([p,nn,u,np.repeat(c[:,1:2],3,1)])); ts.append(np.hstack([i.reshape(-1,3)+k,np.full((len(i)//3,1),len(tex))])); k+=len(p); tex.append(tx(tn))
            wd=max(wd*1.02,h*.25*.5); g=(np.vstack(vs),np.vstack(ts)); info[name]=[TALL.index(name)*2,round(float(wd*2),2),round(float(h*1.01),2)]
            for q in(0,1):
                c,a,_=bake(g,(-wd,0,wd,h*1.01),CW,CH,3,tex,.35,q*1.5708); 
                if fam_(name) in('oak','slim','snag','gum'):          # bare twigs are thinner than a pixel from any distance: thicken them so the tree keeps its branches
                    w=cv2.GaussianBlur(a.astype(np.float32),(0,0),2.4); k=cv2.GaussianBlur((c*a[...,None]).astype(np.float32),(0,0),2.4)/np.maximum(w,1e-4)[...,None]; b=np.clip(w*1.7,0,1); c=np.where((a>.5)[...,None],c,k); a=np.maximum(a,b*.62)
                j=TALL.index(name)*2+q; y,x=(j//cols)*CH,(j%cols)*CW; A[y:y+CH,x:x+CW]=c; AA[y:y+CH,x:x+CW]=np.clip(a*(2.3 if fam_(name) in('oak','slim','cyp','snag','gum') else 1.25),0,1)
    save('faraway',A,AA); meta['_far']=dict(cols=cols,rows=rows,of=info); meta['_rad']=RAD
    open(D+'veg.bin','wb').write(blob); json.dump(meta,open(D+'veg.json','w')); print(len(blob)/1e6,'MB',A.shape)
    s=A*AA[...,None]+.72*(1-AA[...,None]); cv2.imwrite(TMP+'/far.jpg',cv2.cvtColor(np.uint8(np.clip(s,0,1)*255),cv2.COLOR_RGB2BGR))
