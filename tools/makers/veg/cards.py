from veg import *
R=np.random.default_rng(7)
def rv(): return nz(R.standard_normal(3))
def jit(c,k=.12): return np.clip(np.asarray(c,float)*(1+R.normal(0,k))*(1+R.normal(0,k*.35,3)),0,1)
NEED=[(.200,.270,.150),(.235,.310,.165),(.165,.235,.140),(.275,.335,.175)]; BROWN=[(.50,.33,.17),(.44,.29,.16)]
def needles(g,p,ax,n,L,spread=(.25,1.25),brown=0.,w=.00085,tone=1.):
    ax=nz(ax); a=nz(np.cross(ax,rv())); b=np.cross(ax,a)
    for i in range(n):
        ph=R.uniform(0,6.283); th=R.uniform(*spread); d=nz(ax*math.cos(th)+(a*math.cos(ph)+b*math.sin(ph))*math.sin(th)); l=L*R.uniform(.72,1.1); q=p-ax*R.uniform(0,.055); base=NEED[R.integers(4)] if R.random()>=brown else BROWN[R.integers(2)]; c=jit(base)
        droop=np.array([0,-1,0])*l*R.uniform(.05,.28); pts=[q+d*l*t+droop*t*t for t in(0,.35,.7,1)]
        ribbon(g,pts,[w*1.0,w*1.1,w*.9,w*.25],np.outer(np.array([.30,.66,1.12,1.55])*tone,c))      # the game's pinetuft.png is older than this shading: it has [.62,.95,1.08,1.18] here
def twig(g,pts,r,c): ribbon(g,pts,np.linspace(r,r*.35,len(pts)),np.asarray(c))
def pinespray(sd,brown=.02,big=1.):
    global R; R=np.random.default_rng(sd); g=G(); W=(.23,.17,.12)
    main=[np.array([0,0,0.])]; d=np.array([0,1,0.])
    for k in range(7): d=nz(d+rv()*[.16,.05,.1]+[0,.08,0]); main.append(main[-1]+d*.125)
    twig(g,main,.0065,W); tips=[(main[-1],d,1.)]
    for k in(1,2,2,3,3,4,4,5,5,6):
        s=R.choice([-1,1]) if k not in(3,5) else (1 if len(tips)%2 else -1); e=nz([s*R.uniform(.6,1.0),R.uniform(.45,.9),R.uniform(-.7,.7)]); q=[main[k]]; ln=R.uniform(.16,.40)*(1.15-.08*k)
        for j in range(4): e=nz(e+[0,.13,0]); q.append(q[-1]+e*ln/4)
        twig(g,q,.004,W); tips.append((q[-1],e,.95)); 
        if R.random()<.8: tips.append((q[2],nz(e+rv()*.4),.55))
    for p,e,s in tips:
        tn=R.uniform(.72,1.28); needles(g,p,e,int(74*s*big),.138,(.12,1.0),brown,tone=tn); needles(g,p-e*.05,e,int(30*s*big),.125,(.6,1.6),brown*3,tone=tn*.8)
    return g,(-.5,-.03,.5,1.13)
def tuft(sd,brown=0.):
    global R; R=np.random.default_rng(sd); g=G(); e=np.array([0,1,0.]); twig(g,[[0,0,0],[.01,.2,0],[0,.36,0]],.006,(.25,.18,.12)); needles(g,np.array([0,.36,0.]),e,230,.20,(.08,1.1),brown); needles(g,np.array([0,.27,0.]),e,130,.19,(.7,1.75),max(brown,.10)); needles(g,np.array([0,.17,0.]),e,60,.18,(.9,1.9),max(brown,.35)); return g,(-.27,0,.27,.60)
def atlas(name,cells,S,cols=2,ss=3,normal=True):
    rows=math.ceil(len(cells)/cols); C=[];
    im=np.zeros((S*rows,S*cols,3),np.float32); al=np.zeros((S*rows,S*cols),np.float32); nn=np.zeros((S*rows,S*cols,3),np.float32)
    for i,(g,b) in enumerate(cells):
        c,a,n=bake(g,b,S,S,ss); y,x=(i//cols)*S,(i%cols)*S; im[y:y+S,x:x+S]=c; al[y:y+S,x:x+S]=a; nn[y:y+S,x:x+S]=n
    print(name,im.shape,'cover',[round(float(al[(i//cols)*S:(i//cols)*S+S,(i%cols)*S:(i%cols)*S+S].mean()),2) for i in range(len(cells))]); save(name,im,np.clip(al*1.15,0,1),nn if normal else None)
# American holly: stiff dark leaves, spines on the edge, a few berries
HOL=[(0,.05),(.12,.55),(.18,.42),(.30,.88),(.38,.66),(.52,1.0),(.60,.70),(.74,.80),(.80,.48),(.90,.36),(1,.0)]
def spray(sd,kind,n_side,cols,LW,leafn,twigc,curl=.15,berries=0,box=(-.36,-.02,.36,.70),shape=None,length=.60,gap=.03,droop=0.,fold=.25,vein=.8):
    global R; R=np.random.default_rng(sd); g=G(); main=[np.array([0,0,0.])]; d=np.array([R.normal(0,.1),1,0.])
    for k in range(8): d=nz(d+rv()*[.18,.06,.12]-np.array([0,droop*.1,0])); main.append(main[-1]+d*length/8)
    st=[(main,.004)]
    for k in range(n_side):
        i=1+k*6//max(1,n_side); s=1 if k%2 else -1; e=nz([s*R.uniform(.5,1.1),R.uniform(.45,1.0),R.uniform(-.8,.8)]); q=[main[i]]; ln=length*R.uniform(.35,.62)*(1.1-.09*i)
        for j in range(5): e=nz(e+rv()*.12+np.array([0,.06-droop*.12,0])); q.append(q[-1]+e*ln/5)
        st.append((q,.0025))
    for q,r in st:
        twig(g,q,r,twigc); q=np.array(q); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; s=.05 if len(q)>7 else .015; sd_=1
        while s<L[-1]+.002:
            p=np.array([np.interp(s,L,q[:,k]) for k in range(3)]); i=min(int(np.searchsorted(L,s)),len(q)-1); t=nz(q[i]-q[max(i-1,0)]); sd_=-sd_
            if R.random()<leafn:
                o=nz(np.cross(t,rv())*.8+np.array([sd_*.8,.15,.25])); e=nz(t*R.uniform(.35,.9)+o); l=LW[0]*R.uniform(.7,1.15); leaf(g,p,e,rv()+np.array([0,0,.6]),shape,l,l*LW[1],jit(cols[R.integers(len(cols))],.13)*((.45+.85*min(1.,np.linalg.norm(p-np.array([0,.25,0]))/.36)) if kind=='h' else 1.),curl*R.uniform(.2,2),vein,fold)
            if berries and R.random()<berries:
                c=p+rv()*.012; a=np.linspace(0,6.283,9)[:-1]; P=[[*(c+np.array([0,0,.004]))]]+[[c[0]+.005*math.cos(x),c[1]+.005*math.sin(x),c[2]] for x in a]; g.add(P,[[0,0,1]]+[[math.cos(x)*.8,math.sin(x)*.8,.5] for x in a],(0,0),(.62,.07,.05),sum([[0,1+k,1+(k+1)%8] for k in range(8)],[]))
            s+=gap*R.uniform(.7,1.3)
    return g,box
STAR=None
def starleaf(g,p,d,side,L,col):                # sweetgum: five points
    d=nz(d); side=nz(side-np.dot(side,d)*d); n=nz(np.cross(side,d)); n=n if n[2]>0 else -n; P=[p];C=[np.asarray(col)*.8]; k=0
    for a,r in((-2.3,.34),(-1.9,.80),(-1.35,.40),(-.95,.98),(-.45,.45),(0,1.12),(.45,.45),(.95,.98),(1.35,.40),(1.9,.80),(2.3,.34)): P.append(p+d*L*.12+(d*math.cos(a)+side*math.sin(a))*L*r*.62-n*L*.08*r*r); C.append(np.asarray(col)*(1.05 if r>.6 else .92))
    g.add(P,n,(0,0),C,sum([[0,i,i+1] for i in range(1,11)],[]))
    for a,r in((-1.9,.74),(-.95,.90),(0,1.02),(.95,.90),(1.9,.74)): ribbon(g,[p+n*.0012,p+d*L*.12+(d*math.cos(a)+side*math.sin(a))*L*r*.60-n*L*.08*r*r+n*.0012],.0009,np.asarray(col)*.62)
def gum(sd,pal,dens=.8):
    global R; R=np.random.default_rng(sd); g=G(); main=[np.array([0,0,0.])]; d=np.array([0,1,0.]); TW=(.33,.29,.25); st=[]
    for k in range(8): d=nz(d+rv()*[.25,.06,.15]); main.append(main[-1]+d*.105)
    st.append(main)
    for k in range(9): i=1+k*7//9; s=1 if k%2 else -1; e=nz([s,R.uniform(.35,.9),R.uniform(-.8,.8)]); q=[main[i]]; ln=R.uniform(.2,.42); q+= [q[0]+e*ln*t+np.array([0,.05*t*t,0]) for t in(.35,.7,1)]; st.append(q)
    for q in st:
        twig(g,q,.003,TW)
        for j in range(1,len(q)):
            for _ in range(3):
                if R.random()<dens: e=nz(rv()+np.array([0,-.75,.2])); l=R.uniform(.058,.095); p=q[j]+rv()*.02; ribbon(g,[p,p+e*l*.6],.0007,(.45,.35,.18)); starleaf(g,p+e*l*.6,e,rv(),l,jit(pal[R.integers(len(pal))],.12))
    return g,(-.5,-.02,.5,.98)
def bare(sd,lev=3,c=(.36,.33,.31)):
    global R; R=np.random.default_rng(sd); g=G()
    def br(p,d,L,r,l):
        q=[p]; 
        for k in range(6): d=nz(d+rv()*[.17,.10,.12]+np.array([0,.05,0])); q.append(q[-1]+d*L/6)
        ribbon(g,q,np.linspace(r,r*.4,7),jit(c,.08))
        if l<lev:
            for k in range(1,7):
                if R.random()<(.95 if l<3 else .6):
                    s=1 if (k+l)%2 else -1; br(q[k],nz(d*.8+np.array([s*R.uniform(.5,1.0),.15,R.uniform(-.7,.7)])),L*R.uniform(.35,.6)*(1.1-.09*k),r*.55,l+1)
    br(np.array([0,0,0.]),np.array([0,1,0.]),.95,.0062,1); return g,(-.68,-.02,.68,1.34)
HEART=[(0,.02),(.03,.62),(.12,.96),(.28,1.0),(.45,.82),(.62,.56),(.80,.28),(1,.0)]
OVAL=[(0,.03),(.15,.55),(.35,.95),(.55,1.0),(.75,.72),(.9,.35),(1,0)]
def vine(sd,dens,cols):
    global R; R=np.random.default_rng(sd); g=G()
    for v in range(9):
        x=R.uniform(-.42,.42); p=np.array([x,-.02,R.uniform(-.2,.2)]); d=nz([R.normal(0,.5),1,R.normal(0,.3)]); q=[p]
        for k in range(16): d=nz(d+rv()*[.32,.26,.2]+np.array([0,.10-.022*k,0])); q.append(q[-1]+d*.085)
        c=jit([(.24,.33,.13),(.29,.36,.15),(.33,.30,.17)][R.integers(3)],.1); ribbon(g,q,np.linspace(.0036,.0014,17),c); s=1
        for k in range(2,17):
            s=-s; 
            if R.random()<.7: e=nz([s*.8,.3,R.normal()]); ribbon(g,[q[k],q[k]+e*.012],[.0012,.0003],(.16,.10,.06))        # thorn
            if R.random()<dens: e=nz(np.array([s*R.uniform(.3,1),R.uniform(-.8,.3),R.uniform(-.2,.6)])); l=R.uniform(.05,.085); leaf(g,q[k]+e*.012,e,rv()+np.array([0,0,.8]),HEART,l,l*.44,jit(cols[R.integers(len(cols))],.12),.18,1.18,.12)
    return g,(-.52,0,.52,1.04)
def reeds(sd,n,h,pal,cat=0,box=None,lean=.10,w=.0062):
    global R; R=np.random.default_rng(sd); g=G()
    for i in range(n):
        x=R.normal(0,.13); H=h*R.uniform(.6,1.0); l=R.normal(0,lean)+x*.35; b=R.uniform(-.5,.5); brk=R.random()<.16; p=[]
        for t in np.linspace(0,1,8): y=H*(t-.10*t*t*abs(b)); p.append(np.array([x+l*t*H*.6+b*t**3*H*.30,y if not(brk and t>.6) else H*(1.2-t*.95)*.95,R.uniform(-.1,.1)+(i/n)*.3]))
        c=jit(pal[R.integers(len(pal))],.10); ribbon(g,p,w*np.array([.8,1,1,1,.9,.7,.45,.1]),np.outer(np.linspace(.62,1.12,8),c))
    for i in range(cat):
        x=R.normal(0,.12); H=h*R.uniform(.85,1.0); l=R.normal(0,.07); p=[np.array([x+l*t*H,H*t,.4]) for t in np.linspace(0,1,5)]; ribbon(g,p,.0035,(.50,.42,.27)); a=p[3]*.6+p[4]*.4; e=p[4]; ribbon(g,[a,a*.8+e*.2,a*.2+e*.8,e],[.006,.013,.013,.004],(.25,.15,.08)); ribbon(g,[e,e+np.array([0,.09,0])],[.002,.0008],(.45,.36,.22))
    return g,box
if __name__=='__main__':
    import sys; only=sys.argv[1:]; _a=atlas
    def atlas(n,*a,**k):
        if not only or n in only: _a(n,*a,**k)
    PG=[(.13,.185,.10),(.16,.22,.115),(.19,.25,.13)]
    atlas('pine',not(not only or 'pine' in only) or [pinespray(3),pinespray(11),pinespray(19,.06),pinespray(28,.03,1.2)],1024)
    atlas('pinetuft',[tuft(4),tuft(5,.03),tuft(6,.10),tuft(8,.55)],512)
    atlas('holly',[spray(s,'h',15,PG,(.052,.29),.74,(.30,.29,.24),.12,b,shape=HOL,gap=.0108,vein=1.25,box=(-.33,-.02,.33,.64),length=.55) for s,b in((1,.0),(2,.10),(3,.0),(4,.03))],768)
    atlas('gum',[gum(1,[(.62,.55,.16),(.70,.60,.18),(.45,.47,.16)]),gum(2,[(.55,.24,.10),(.62,.32,.12),(.42,.13,.09)],.6),gum(3,[(.36,.42,.16),(.55,.52,.18)]),gum(4,[(.50,.33,.18),(.40,.25,.14)],.35)],768,normal=False)
    atlas('bare',[bare(1,4),bare(2,4),bare(3,4),bare(4,4)],1024,normal=False)
    atlas('greenbriar',[vine(1,.75,[(.24,.33,.12),(.36,.40,.14),(.46,.42,.16)]),vine(2,.5,[(.28,.34,.13),(.45,.34,.16)]),vine(3,.85,[(.22,.31,.12),(.30,.37,.14)]),vine(4,.3,[(.44,.33,.17),(.34,.36,.14)])],768,normal=False)
    TAN=[(.66,.56,.39),(.72,.62,.44),(.56,.46,.31)]; CU=[(.66,.53,.38),(.73,.60,.44),(.58,.44,.30),(.62,.46,.31)]
    atlas('reeds',[reeds(1,46,1.0,TAN,4,(-.5,0,.5,1.06)),reeds(2,60,.95,TAN,0,(-.5,0,.5,1.06)),reeds(3,170,.98,CU,0,(-.5,0,.5,1.06),.34,.0021),reeds(4,190,.78,CU,0,(-.5,0,.5,1.06),.50,.0021)],768,normal=False)
    import subprocess
    fs=['pine','pinetuft','holly','gum','bare','greenbriar','reeds']; sh=[]
    for f in fs: i=cv2.imread(T+f+'.png',-1).astype(np.float32); i=cv2.resize(i,(640,640),interpolation=cv2.INTER_AREA); a=i[...,3:]/255; sh.append(i[...,:3]*a+np.array([190,185,175])*(1-a))
    sh.append(sh[0]*0); cv2.imwrite(TMP+'/cards.jpg',np.vstack([np.hstack(sh[:4]),np.hstack(sh[4:])]))
