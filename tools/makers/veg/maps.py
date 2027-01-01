from veg import *; import json,sys,gzip
from skimage.graph import route_through_array
from scipy.spatial import cKDTree
from scipy import ndimage
import trees2
D=GAME+'/data/'; Y=.9144; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); RAD=trees2.RAD
SOLID={**RAD,'cyp0':.42,'cyp1':.32}
def pn(n,base,octs,p=.5,seed=0):
    r=np.random.default_rng(seed); o=np.zeros((n,n),np.float32);a=1
    for k in range(octs): g=r.random((int(base*2**k)+3,)*2).astype(np.float32); o+=a*cv2.resize(g,(n,n),interpolation=cv2.INTER_CUBIC);a*=p
    return (o-o.mean())/o.std()
class Map:
    def __init__(s,id,name,size,cell,seed):
        s.id=id;s.name=name;s.size=size;s.half=size/2;s.cell=cell;s.n=int(size/cell)+1;s.r=np.random.default_rng(seed);s.seed=seed; a=np.linspace(-s.half,s.half,s.n); s.X,s.Z=np.meshgrid(a,a); s.S=1024; b=(np.arange(s.S)+.5)/s.S*size-s.half; s.SX,s.SZ=np.meshgrid(b,b); s.items=[]; s.solid=np.zeros((0,3)); s.routes=[]; s.thick=[]; s.paths=[]
    def ix(s,x,S=None): return np.clip(((np.asarray(x)+s.half)/s.size*(S or s.S)).astype(int),0,(S or s.S)-1)
    def at(s,im,x,z): return im[s.ix(z,im.shape[0]),s.ix(x,im.shape[1])]
    def hat(s,x,z): return ndimage.map_coordinates(s.H,[(np.asarray(z)+s.half)/s.cell,(np.asarray(x)+s.half)/s.cell],order=1,mode='nearest')
    def line(s,pts,w,soft=1.0):
        l=np.zeros((s.S,s.S),np.uint8); p=np.int32((np.array(pts)+s.half)/s.size*s.S*16); cv2.polylines(l,[p.reshape(-1,1,2)],False,255,max(1,int(round(w/s.size*s.S))),cv2.LINE_AA,4); return cv2.GaussianBlur(l.astype(np.float32)/255,(0,0),max(.3,soft/s.size*s.S))
    def scatter(s,names,prob,gap,sc,clear=0.,dens=1.,w=None,sink=None,solidgap=.6,wild=1.):
        """dart throwing on a jittered grid. prob(x,z) -> 0..1"""
        r=s.r; k=int(s.size/gap)+1; g=(np.stack(np.meshgrid(np.arange(k),np.arange(k)),-1).reshape(-1,2)+r.uniform(0,1,(k*k,2))*.96)*gap-s.half; g=g[(np.abs(g)<s.half-1).all(1)]; g=g[r.random(len(g))<np.clip(prob(g[:,0],g[:,1])*dens,0,1)]
        if clear: g=g[s.at(s.keep,g[:,0],g[:,1])>=clear]
        d=np.hypot(g[:,0],g[:,1]); g=g[d>3.3]
        if len(g)==0: return 0
        if len(s.solid): q,_=cKDTree(s.solid[:,:2]).query(g); g=g[q>solidgap]
        p=cKDTree(g).query_pairs(gap*.62,output_type='ndarray'); bad=np.zeros(len(g),bool)
        for a,b in p: 
            if not bad[a]: bad[b]=True
        g=g[~bad]; nm=r.choice(len(names),len(g),p=w); 
        for (x,z),m in zip(g,nm): s.put(names[m],x,z,r.uniform(*sc),r.uniform(0,6.283))
        q=[(x,z,SOLID[names[m]]) for (x,z),m in zip(g,nm) if names[m] in SOLID and SOLID[names[m]]>=.07]
        if q: s.solid=np.vstack([s.solid,q])
        return len(g)
    def put(s,n,x,z,sc,rot): s.items.append((n,x,z,sc,rot))
    def path(s,a,b,cost,reuse=.95):
        ij=lambda p:(int(np.clip(round((p[1]+s.half)/s.cell),0,s.n-1)),int(np.clip(round((p[0]+s.half)/s.cell),0,s.n-1))); p,_=route_through_array(cost,ij(a),ij(b),fully_connected=True,geometric=True); q=np.array(p); cost[q[:,0],q[:,1]]*=reuse; p=q[:,::-1]*s.cell-s.half; p=p.astype(float); p[0]=a;p[-1]=b; return p
    def smooth(s,q,it=6,step=1.5):
        q=np.array(q,float)
        for _ in range(it): q[1:-1]=(q[:-2]+2*q[1:-1]+q[2:])/4
        L=np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]; t=np.arange(0,L[-1],step); return np.stack([np.interp(t,L,q[:,0]),np.interp(t,L,q[:,1])],1)
    def save(s,extra):
        # splat: R open, G deer trail, B plant density.  zone: R pine straw, G sand path, B mud.  feel: R water depth (0..2 m), G thicket, B slow briars
        im=lambda *a:cv2.cvtColor(np.uint8(np.clip(np.dstack(a),0,1)*255+.5),cv2.COLOR_RGB2BGR)
        cv2.imwrite(T+f'splat_{s.id}.png',im(s.den,s.trail,s.open_)); cv2.imwrite(T+f'zone_{s.id}.png',im(s.straw,s.sand,s.mud)); cv2.imwrite(T+f'feel_{s.id}.png',im(np.clip(s.deep/2,0,1),s.dense,s.briar)); cv2.imwrite(T+f'under_{s.id}.png',np.uint8(np.clip(s.ug,0,1)*255))
        can=np.zeros((256,256),np.float32); low=np.zeros((256,256),np.float32)
        for n,x,z,sc,_ in s.items:
            i,j=s.ix(z,256),s.ix(x,256)
            if n.startswith(('pine','pole')): can[i,j]+=[.75,.45][n.startswith('pole')]*sc
            elif n.startswith(('oak','cyp')): can[i,j]+=.32
            elif n.startswith('holly'): low[i,j]+=.5*sc
            elif n.startswith('ypine'): low[i,j]+=.35*sc
            elif n.startswith(('briar','gum')): low[i,j]+=.18
        px=s.size/256; can=1-np.exp(-cv2.GaussianBlur(can/px/px,(0,0),5.0/px)*22); low=1-np.exp(-cv2.GaussianBlur(low/px/px,(0,0),2.2/px)*7); cv2.imwrite(T+f'canopy_{s.id}.png',im(can,low,can*0)); print('canopy',can.mean().round(2),low.mean().round(2)); s.can=can
        names=sorted(set(i[0] for i in s.items)); g={}
        for n,x,z,sc,ro in s.items: g.setdefault((names.index(n),int((x+s.half)//32),int((z+s.half)//32)),[]).append((x,z,sc,ro))
        rec=[];idx=[];k=0
        for key in sorted(g): idx.append([*key,k,len(g[key])]); k+=len(g[key]); rec+=g[key]
        rec=np.array(rec); a=np.zeros(len(rec),dtype=[('x','<i2'),('z','<i2'),('s','u1'),('r','u1')]); a['x']=np.round(rec[:,0]*50);a['z']=np.round(rec[:,1]*50);a['s']=np.clip(np.round((rec[:,2]-.2)*100),0,255);a['r']=np.round(rec[:,3]/6.2832*255)
        gz=lambda b:gzip.compress(b,9); open(D+f'{s.id}_p.bin','wb').write(gz(a.tobytes())); open(D+f'{s.id}_h.bin','wb').write(gz(s.H.astype('<f4').tobytes()))
        j=dict(id=s.id,name=s.name,size=s.size,n=s.n,cell=s.cell,names=names,groups=np.array(idx).reshape(-1).tolist(),count=len(rec),routes=s.routes,beds=s.beds,thick=[[round(float(v),1) for v in t[:3]]+[t[3]] for t in s.thick]); j.update(extra); json.dump(j,open(D+f'{s.id}.json','w'),separators=(',',':')); from collections import Counter; print(s.id,len(rec),'things',len(idx),'groups',os.path.getsize(D+f'{s.id}_p.bin')//1024,'KB',Counter(i[0].rstrip('0123456789_') for i in s.items).most_common(30))
def addroute(s,bed,name,q):
    d=np.hypot(q[:,0],q[:,1]).min()/Y; s.routes.append(dict(bed=bed,name=name,min_yd=round(float(d),1),pts=[[round(float(u),2) for u in p] for p in q]))
def thicket(s,x,z,R,kind):
    """so tight you can hardly see into it"""
    w=lambda X,Z:R*(1+.22*np.sin(3*np.arctan2(Z-z,X-x)+x)+.10*np.sin(5*np.arctan2(Z-z,X-x)+z)); inn=lambda X,Z:(np.hypot(X-x,Z-z)<w(X,Z)); s.thick.append((x,z,R,kind)); m=inn(s.SX,s.SZ)&(s.open_<.5)&(s.keep>.6); s.den[m]=1; s.dense=np.maximum(s.dense,cv2.GaussianBlur(m.astype(np.float32),(0,0),.8)); 
    if kind!='pine': s.briar=np.maximum(s.briar,cv2.GaussianBlur((m&(np.hypot(s.SX-x,s.SZ-z)<w(s.SX,s.SZ)*.9)).astype(np.float32),(0,0),.8))
    P=lambda X,Z:inn(X,Z)*(s.at(s.open_,X,Z)<.4)*(s.at(s.deep,X,Z)<.12); n=0
    if kind=='pine': n+=s.scatter(['ypine2','ypine1','ypine0'],P,1.75,(.8,1.35),.6,w=[.6,.3,.1]); n+=s.scatter(['briar1','briar0','sedge0'],P,2.6,(.7,1.2),.6,w=[.5,.2,.3])
    elif kind=='holly': n+=s.scatter(['holly1','holly0','holly2'],P,2.0,(.75,1.25),.6,w=[.45,.4,.15]); n+=s.scatter(['briar0','briar2','brush1','brush3'],P,2.5,(.7,1.15),.6,w=[.4,.2,.2,.2])
    else: n+=s.scatter(['briar0','briar2','briar1'],P,1.65,(.8,1.3),.6,w=[.45,.35,.2]); n+=s.scatter(['gum0','honey0','holly0','slim1'],P,2.7,(.7,1.2),.6,w=[.3,.3,.2,.2])
    return n
# =====================================================================  the farm, with its middle left exactly as it was
def farm():
    s=Map('farm','The farm',512,2.0,11); old=json.load(open(HERE+'/veg/farm_old.json')); oh=np.fromfile(HERE+'/veg/farm_old_h.bin','<f4').reshape(257,257); X,Z=s.X,s.Z
    base=lambda X,Z:13*ss(10,-165,X)-2.2*ss(5,105,X)+11*ss(112,190,X)+4*ss(-70,-190,Z)+2.5*ss(80,190,Z)
    cx,cz=np.clip(X,-192,192),np.clip(Z,-192,192); inner=ndimage.map_coordinates(oh,[(cz+192)/1.5,(cx+192)/1.5],order=1); b=base(X,Z); res=inner-base(cx,cz); out=np.hypot(X-cx,Z-cz); k=ss(45,0,out); r0=cv2.GaussianBlur(res.astype(np.float32),(0,0),6); s.H=(b+res*k+r0*0+(1-k)*(res*.3+pn(s.n,5,4,.5,31)*1.6)).astype(np.float32); s.H=np.where(out==0,inner,s.H)
    os_=cv2.imread(HERE+'/veg/farm_old_splat.png')[...,::-1].astype(np.float32)/255; m=768; o0=(1024-m)//2; pad=cv2.copyMakeBorder(cv2.resize(os_,(m,m),interpolation=cv2.INTER_AREA),o0,o0,o0,o0,cv2.BORDER_REPLICATE); ins=np.zeros((1024,1024),bool); ins[o0:o0+m,o0:o0+m]=True
    s.open_=np.where(ins,pad[...,2],ss(126,134,s.SX+4*np.sin(s.SZ/20))); s.trail=np.where(ins,pad[...,1],0); dn=np.clip(pn(1024,9,3,.5,8)*.35+.4,0,.85); s.den=np.where(ins,pad[...,0],dn*(s.open_<.3)); s.dense=np.zeros((1024,1024),np.float32);s.briar=s.dense.copy();s.deep=s.dense.copy();s.sand=s.dense.copy();s.mud=s.dense.copy()
    s.routes=[dict(bed=int(r['bed']),name=r['name'],min_yd=r['min_yd'],pts=r['pts']) for r in old['routes']]; s.beds=old['beds']; allp=np.vstack([r['pts'] for r in s.routes])
    tr=np.zeros_like(s.open_)
    for r in s.routes: tr=np.maximum(tr,s.line(r['pts'],2.2,.35))
    lan=np.zeros_like(tr)
    for r in s.routes:
        if r['min_yd']<48: q=np.array(r['pts']); e=q[np.argmin(np.hypot(q[:,0],q[:,1]))]; lan=np.maximum(lan,s.line([(0,0),tuple(e*1.05)],2.6,.3)); e=q[-1]; lan=np.maximum(lan,s.line([(0,0),tuple(e)],2.6,.3))
    s.keep=1-np.maximum(tr,lan)
    nk={0:'oak0',1:'oak1',2:'pine2',3:'oak1',4:'oak2',5:'slim1',6:'gum0',7:'ypine2',8:'holly0',9:'briar1',12:'briar1'}; ks={2:.92,5:.62,6:.72,7:1.25,8:1.1,9:.95,12:.72,3:1.02}; r=s.r
    TR={0:.24,1:.19,2:.30,3:.20,4:.13}
    for x,z,k,sc,ro in old['trees']:
        k=int(k)
        if k==10: s.put('log2' if (ro*7)%1<.5 else 'log1',x,z,1.25*sc,ro); continue
        n=nk[k]; 
        if k==0 and (x*7.3+z)%1<.22: n='pine0'
        if k==6 and (x*3.1+z)%1<.3: n='holly1' if (z*5)%1<.4 else 'holly0'
        q=sc*ks.get(k,1.); s.put(n,x,z,q,ro)
        if n in SOLID and k<5: s.solid=np.vstack([s.solid,(x,z,SOLID[n]*q)])
    for x,z,n,sc,ro in old['under']: s.put(n,x,z,sc,ro)
    W=lambda X,Z:(s.at(s.open_,X,Z)<.04); O=lambda X,Z:(np.maximum(abs(X),abs(Z))>189)*W(X,Z)
    s.straw=np.clip(pn(1024,6,3,.5,17)*.3+.12,0,1)*(s.open_<.4)
    print('ring trees',s.scatter(['oak0','oak1','oak2','pine0','pine2'],O,5.0,(.8,1.2),.7,w=[.32,.28,.2,.12,.08]),s.scatter(['slim1','slim0','gum0','holly0','holly1'],O,5.2,(.7,1.2),.7,dens=.75,w=[.3,.2,.2,.18,.12]),s.scatter(['brush0','brush1','brush2','brush3','honey0','briar1'],O,4.0,(.5,1.0),.6,dens=.55),'pasture',s.scatter(['oak0','oak1'],lambda X,Z:X>140,30,(.9,1.2),0,dens=.3))
    s.scatter(['sprig0','sprig1','sprig2','sprig3','fern0','fern3'],O,2.6,(.7,1.4),.5,dens=.4); s.scatter(['log1','log2','top0','top1'],lambda X,Z:W(X,Z)*(np.hypot(X,Z)>26),11,(.75,1.25),.8,dens=.45,w=[.17,.17,.33,.33],solidgap=1.4); s.scatter(['limb0','limb1','limb2','stick0'],W,3.0,(.55,1.4),.45,dens=.5,w=[.32,.30,.24,.14],solidgap=.35)
    # the edge of the field was never mown straight: brush and young trees come out into it in clumps, and an old hedgerow stands along the fence
    eg=pn(1024,17,3,.55,63); eo=cv2.GaussianBlur(s.open_.astype(np.float32),(0,0),7); edge=lambda X,Z:ss(.02,.10,s.at(s.open_,X,Z))*ss(.93,.62,s.at(eo,X,Z)+.12*s.at(eg,X,Z))*(X<120); home=lambda X,Z:~((X>100)&(Z>16)&(Z<50)); print('edge',s.scatter(['brush1','brush3','honey0','briar1','holly0','gum0','slim1'],lambda X,Z:edge(X,Z)*np.clip(.10+.9*ss(.1,.9,s.at(eg,X,Z)),0,1),1.7,(.55,1.15),.75,dens=.75,w=[.24,.22,.14,.16,.08,.12,.04]),
      'hedge',s.scatter(['brush0','brush1','briar0','honey0','gum0','gum1','holly1','oak1','slim1'],lambda X,Z:np.exp(-((X-131.5)/2.6)**2)*np.clip(.35+.6*s.at(eg,X*0+40,Z),0,1)*home(X,Z),1.9,(.6,1.2),0,dens=.9,w=[.16,.16,.16,.14,.14,.08,.07,.04,.05]))
    t=0
    for x,z,R,k in[(-148,-34,11,'holly'),(-138,46,11,'briar'),(-112,-96,11,'pine'),(-94,72,14,'briar'),(-62,-78,13,'holly'),(-205,2,19,'pine'),(-212,-120,20,'briar'),(-196,118,20,'pine'),(38,-122,17,'pine'),(58,112,16,'briar'),(-52,168,18,'pine'),(-30,-205,19,'holly'),(80,205,18,'holly'),(66,-190,16,'briar'),(-120,205,17,'holly')]: t+=thicket(s,x,z,R,k)
    print('thickets',len(s.thick),'plants',t); s.scatter(['sedge0','sedge1'],lambda X,Z:np.exp(-((s.at(s.open_,X,Z)-.35)/.22)**2)*(X<126),1.0,(.65,1.25),.4,dens=.95)
    ug=cv2.imread(HERE+'/veg/farm_old_under.png',0).astype(np.float32)/255; ug=cv2.copyMakeBorder(cv2.resize(ug,(m,m)),o0,o0,o0,o0,cv2.BORDER_REPLICATE); s.ug=np.where(ins,ug,np.clip(pn(1024,20,3,.6,5)*.25+.2,0,1)*(s.open_<.4))
    s.save(dict(start=[113,33,1.25],home=[108,24,142,42],fence=True,ridge=True,water=[],sun=[232,250],greet='Your stand is in the trees at the far side of this field, straight ahead. Deer bed on the ridge behind it.')); return s
# =====================================================================  the pine woods
def pocomoke():
    s=Map('pocomoke','Pocomoke woods',1024,2.0,29); X,Z,SX,SZ=s.X,s.Z,s.SX,s.SZ; n=s.n; S=s.S
    swd=lambda x,z:((-x-z*-1.0)-560)/1.414 if 0 else (-(x)+z-560)/1.414          # how far into the southwest corner
    sw0=pn(S,9,3,.5,3)*22; SW=ss(-26,34,swd(SX,SZ)+sw0)
    P0=(-196,-158); ang=np.arctan2(SZ-P0[1],SX-P0[0]); rp=np.hypot((SX-P0[0])/44,(SZ-P0[1])/29)/(1+.16*np.sin(2*ang+.8)+.10*np.sin(3*ang+2)+.05*np.sin(7*ang)); PD=ss(1.12,.55,rp)
    H=pn(n,5,4,.5,1)*.85+pn(n,40,2,.5,2)*.09+.9*ss(-300,300,-Z)+.8*ss(0,300,X); to=lambda a:cv2.resize(a.astype(np.float32),(n,n),interpolation=cv2.INTER_AREA)
    cr=[(-150,-150),(-128,-92),(-140,-20),(-176,60),(-230,130),(-275,215),(-330,280)]; cr=s.smooth(cr,2,4); CR=s.line(cr,3.2,3.0)*1.4; H-=.95*to(np.clip(CR,0,1))           # the drain from the pond to the swamp
    lvl=-1.55; mound=pn(S,46,3,.55,9); swf=lvl-.42+np.clip(mound,-1.4,1.9)*.42; chan=np.exp(-((np.abs(pn(S,8,2,.5,14)))/.16)**2); swf-=chan*.75
    H=H*(1-to(SW))+to(SW)*to(swf); pl=float(H[int((P0[1]+512)/2),int((P0[0]+512)/2)])-.75; H=H*(1-to(ss(1.5,1.05,rp)))+to(ss(1.5,1.05,rp))*(pl+.30); H-=to(PD)*2.5
    H=cv2.GaussianBlur(H.astype(np.float32),(0,0),1.1); H-=H[256,256]; off=0; s.H=H.astype(np.float32); hS=cv2.resize(s.H,(S,S),interpolation=cv2.INTER_LINEAR)
    lvl_s=float(np.percentile(hS[SW>.97],47)); lvl_p=float(np.median(hS[(rp>1.03)&(rp<1.10)]))-.10; s.deep=np.where(SW>.35,np.clip(lvl_s-hS,0,3),0)+np.where((np.abs(SX-P0[0])<63)&(np.abs(SZ-P0[1])<47),np.clip(lvl_p-hS,0,3),0); s.deep=s.deep.astype(np.float32); print('levels',lvl_s,lvl_p,'swamp wet',(s.deep[SW>.9]>.05).mean(),'deep',(s.deep[SW>.9]>.7).mean())
    # clearings: [x, z, rx, rz, kind]
    C=[(62,-6,50,42,'cut'),(300,-196,44,36,'sedge'),(-214,-352,40,32,'cut'),(252,322,34,28,'sedge'),(-52,-262,24,20,'sedge'),(392,60,30,38,'cut')]; s.open_=np.zeros((S,S),np.float32); cut=s.open_.copy()
    for x,z,a,b,k in C: t=np.arctan2((SZ-z)/b,(SX-x)/a); r=np.hypot((SX-x)/a,(SZ-z)/b)/(1+.10*np.sin(3*t+x)+.06*np.sin(5*t+z)+.04*np.sin(9*t)); o=ss(1.06,.94,r); s.open_=np.maximum(s.open_,o); cut=np.maximum(cut,o*(k=='cut'))
    s.open_=np.maximum(s.open_,ss(1.45,1.15,rp)*ss(.95,1.05,rp)*(SX<P0[0]+30)*.75)
    # old logging roads
    roads=[[(92,512),(84,430),(96,350),(74,268),(58,190),(66,120),(38,66),(12,40)],[(74,268),(140,214),(196,140),(214,40),(256,-60),(292,-150)],[(58,190),(-30,150),(-104,110),(-150,30),(-160,-60),(-172,-116)],[(-160,-60),(-96,-150),(-60,-236),(-120,-310),(-190,-340)],[(214,40),(300,52),(372,62)],[(140,214),(206,270),(236,306)],[(-60,-236),(60,-250),(170,-226),(262,-200)]]
    s.paths=[s.smooth(r,3,2.) for r in roads]; j=np.random.default_rng(5); 
    for i,p in enumerate(s.paths): w=ndimage.gaussian_filter1d(j.normal(0,1,(len(p),2)),7,axis=0); w*=9; w[:6]*=np.linspace(0,1,6)[:,None]; w[-6:]*=np.linspace(1,0,6)[:,None]; s.paths[i]=p+w
    s.sand=np.zeros((S,S),np.float32)
    for i,p in enumerate(s.paths): s.sand=np.maximum(s.sand,s.line(p,2.4 if i<3 else 1.9,.55)*(1. if i<3 else .72))
    kind=pn(S,6,3,.5,21); wet=np.clip(np.maximum(cv2.GaussianBlur(SW,(0,0),18),np.clip(CR,0,1)*.8)+ss(2.4,1.2,rp)*.6,0,1); s.pine=np.clip(ss(-.60,.40,kind+.75)*(1-wet*.85),0,1); s.straw=np.clip(s.pine*1.25+.05+.12*pn(S,30,2,.5,4),0,1)*(s.open_<.6); s.mud=np.clip(ss(.25,-.25,hS-np.where(SW>.35,lvl_s,-99))+ss(.35,-.1,hS-np.where(rp<1.5,lvl_p,-99))+np.clip(CR,0,1)*.7,0,1)
    s.den=np.clip(pn(S,14,3,.5,8)*.30+.45,0,.88)*(1-s.open_); s.dense=np.zeros((S,S),np.float32); s.briar=s.dense.copy(); s.trail=s.dense.copy(); s.keep=np.ones((S,S),np.float32)
    TH=[(-66,58,15,'holly'),(-74,-52,16,'pine'),(-128,-8,19,'briar'),(20,-92,17,'holly'),(118,52,15,'pine'),(120,-78,19,'briar'),(-20,118,18,'pine'),(-250,-40,24,'holly'),(-330,-110,25,'pine'),(-300,60,22,'briar'),(-140,-240,22,'briar'),(-330,-300,26,'pine'),(-60,-370,24,'holly'),(110,-350,26,'pine'),(210,-320,22,'briar'),(400,-280,26,'holly'),(350,-90,24,'pine'),(200,-120,20,'holly'),(280,130,25,'pine'),(420,190,26,'briar'),(330,260,20,'holly'),(150,320,22,'pine'),(-20,260,22,'briar'),(-120,250,20,'holly'),(180,430,24,'holly'),(-30,400,24,'pine'),(330,420,26,'pine'),(-420,-420,26,'briar'),(-430,-200,24,'holly'),(440,-440,24,'pine'),(-440,60,22,'holly'),(60,-450,22,'briar')]
    # deer: from the thickets to the clearings, the pond and the oaks
    cost=1.4+np.clip(pn(n,48,3,.6,5),-1.4,3)*.45+1.2; gy,gx=np.gradient(H,2.); cost+=np.hypot(gx,gy)*6; cost+=60*to((s.deep>.45).astype(np.float32))+5*to((s.deep>.1).astype(np.float32)); cost+=2.6*to(s.open_); cost+=5*np.exp(-(np.hypot(X,Z)/9)**2); cost-=.45*to(np.clip(s.sand,0,1)); cost=np.maximum(cost,.35)
    beds=[(-66,58),(-74,-52),(-128,-8),(20,-92),(120,-78),(-20,118),(-250,-40),(-140,-240),(350,-90),(200,-120),(280,130),(-20,260),(110,-350),(-330,-110)]; s.beds=[list(b) for b in beds]
    F={'c1w_n':((-4,-15),(16,-22)),'c1w_s':((-2,22),(18,24)),'c1_back':((-15,3),(14,12)),'c1n':((14,-42),(48,-44)),'c1s':((20,46),(60,34)),'c1e':((112,-6),(104,-2)),'pond_e':((-150,-140),(-148,-150)),'pond_s':((-190,-112),(-196,-124)),'c2':((262,-170),(270,-186)),'c3':((-190,-318),(-204,-330)),'c4':((226,300),(236,308)),'c5':((-52,-236),(-54,-250)),'c6':((366,50),(374,56)),'oaks_s':((-90,170),(-112,196)),'oaks_n':((40,-190),(60,-214)),'oaks_e':((240,30),(262,20))}
    want={0:['c1w_s','c1_back','c1w_n','oaks_s'],1:['c1w_n','c1_back','pond_e','c1n'],2:['c1w_n','c1w_s','c1_back','pond_s'],3:['c1n','c1w_n','oaks_n'],4:['c1e','c1n','c2'],5:['c1s','c1w_s','oaks_s'],6:['pond_s','c1_back','c1w_s'],7:['c5','c3','pond_e'],8:['c2','c6','oaks_e'],9:['c2','c1e','oaks_e'],10:['c6','c4','oaks_e'],11:['c1s','oaks_s','c4'],12:['oaks_n','c5','c2'],13:['pond_s','c3']}
    for b,fs in want.items():
        for f in fs:
            a,e=F[f]; q=np.vstack([s.path(beds[b],a,cost),s.path(a,e,cost)[1:]]); addroute(s,b,f'{f}_{b}',s.smooth(q))
    print('routes',len(s.routes),[ (r['name'],r['min_yd']) for r in s.routes if r['min_yd']<45])
    for r in s.routes: s.trail=np.maximum(s.trail,s.line(r['pts'],.8,.45)*.62)
    tr=np.zeros((S,S),np.float32)
    for r in s.routes: tr=np.maximum(tr,s.line(r['pts'],2.2,.35))
    lan=np.zeros((S,S),np.float32)
    for e in((16,-22),(18,24),(14,12),(-15,3),(-4,-15),(-2,22),(34,-9),(38,0),(34,10),(30,-20),(28,20),(-12,-24),(-20,16)): lan=np.maximum(lan,s.line([(0,0),e],2.4,.3))
    s.keep=1-np.maximum.reduce([tr,lan,np.clip(s.sand*2.2,0,1)])
    A=s.at; W=lambda x,z:(A(s.open_,x,z)<.05)*(A(s.deep,x,z)<.15); pin=lambda x,z:A(s.pine,x,z); sp=lambda x,z:A(SW,x,z)
    print('pines',s.scatter(['pine0','pine1','pine2','pine3','pole0'],lambda x,z:W(x,z)*(.12+.88*pin(x,z))*(sp(x,z)<.5),4.3,(.82,1.18),.75,dens=.92,w=[.27,.24,.15,.22,.12]))
    print('oaks',s.scatter(['oak0','oak1','oak2','slim0'],lambda x,z:W(x,z)*(.85-.62*pin(x,z))*(sp(x,z)<.7),5.2,(.8,1.15),.75,dens=.8,w=[.3,.28,.24,.18],solidgap=1.7))
    print('cypress',s.scatter(['cyp0','cyp1'],lambda x,z:(sp(x,z)>.45)*(A(s.deep,x,z)<1.0)*.8+(A(s.deep,x,z)<.5)*np.exp(-((A(rp,x,z)-1.02)/.07)**2)*.35,5.4,(.75,1.2),.7,solidgap=1.5)); s.scatter(['knee0'],lambda x,z:(sp(x,z)>.5)*(A(s.deep,x,z)<.5)*.6,4.6,(.8,1.6),.6)
    s.scatter(['slim0','oak2','gum1'],lambda x,z:(sp(x,z)>.4)*(A(s.deep,x,z)<.2),5.5,(.7,1.1),.7,dens=.6)
    print('snags',s.scatter(['snag0','snag1'],lambda x,z:.06+.5*(A(cut,x,z)>.3)*.6+.5*(sp(x,z)>.6),13,(.8,1.2),.7,dens=.7))
    t=sum(thicket(s,*q) for q in TH); print('thickets',len(TH),'plants',t)
    hn=pn(S,17,3,.55,77); hol=lambda x,z:W(x,z)*np.clip(A(hn,x,z)*.42+.30,.03,.95)*(A(s.dense,x,z)<.3)
    print('holly',s.scatter(['holly0','holly1','holly2'],hol,3.9,(.7,1.2),.7,w=[.42,.40,.18],solidgap=.8),'under',s.scatter(['slim1','slim0','gum0','gum1','pole1','ypine1'],lambda x,z:W(x,z)*.8*(A(s.dense,x,z)<.3),4.2,(.7,1.2),.7,w=[.34,.18,.18,.12,.10,.08],solidgap=.7))
    bn=pn(S,24,3,.55,55); print('briars',s.scatter(['briar0','briar1','briar2'],lambda x,z:W(x,z)*ss(.55,1.25,A(bn,x,z))*(A(s.dense,x,z)<.3),2.0,(.7,1.2),.65,w=[.45,.40,.15],dens=.8)); m=cv2.GaussianBlur((ss(.6,1.0,bn)*(s.open_<.1)*(s.deep<.1)).astype(np.float32),(0,0),1); s.briar=np.maximum(s.briar,m*.8*(s.keep>.5)); s.den=np.maximum(s.den,np.where((m>.6)&(s.keep>.5),.92,0))
    # the cutovers: young pines standing in copper grass, slash left where it fell
    print('young pines',s.scatter(['ypine0','ypine1','ypine2'],lambda x,z:ss(.5,.9,A(cut,x,z))*np.clip(.50+.30*A(bn,x,z)+.4*ss(.98,.6,A(cut,x,z)),.26,1),2.0,(.55,1.25),.6,dens=.9,w=[.5,.36,.14])); s.scatter(['top0','top1','log1','limb0','limb1'],lambda x,z:A(cut,x,z),8,(.7,1.15),.6,dens=.42,w=[.2,.3,.1,.2,.2])
    print('sedge',s.scatter(['sedge0','sedge1','sedge0'],lambda x,z:ss(.25,.7,A(s.open_,x,z))*(A(s.deep,x,z)<.1)*np.clip(.92+.40*A(bn,x,z),.18,1),0.80,(.60,1.25),0,dens=.85)); s.scatter(['sedge1','brush1','brush3'],lambda x,z:W(x,z)*.10,3,(.6,1.1),.6)
    reed=np.exp(-((rp-1.04)/.13)**2)*(s.deep<.5)*(.35+.65*(np.sin(2*ang+1)>-.2)); print('reeds',s.scatter(['reed0','reed1'],lambda x,z:A(reed,x,z)+.35*(sp(x,z)>.3)*(sp(x,z)<.8)*(A(s.deep,x,z)<.35)*(A(mound,x,z)>0),1.35,(.7,1.15),.3,dens=.8))
    print('ferns',s.scatter(['fern0','fern1','fern2','fern3'],lambda x,z:W(x,z)*(.05+.7*A(wet,x,z)+.25*(A(hn,x,z)>.9)),2.3,(.7,1.5),.55,dens=.6)); s.scatter(['sprig0','sprig1','sprig2','sprig3'],lambda x,z:W(x,z)*(.35-.2*pin(x,z)),2.8,(.7,1.4),.55); s.scatter(['brush0','brush1','brush2','brush3','honey0','honey1'],lambda x,z:W(x,z)*.35*(.4+.6*(A(s.open_*1.,x+6,z)>.2)),3.4,(.5,1.1),.65,w=[.2,.2,.2,.2,.1,.1])
    blw=pn(S,30,3,.55,91); blow=lambda x,z:ss(.4,1.2,A(blw,x,z))                    # storms leave their mess in patches
    print('down wood',s.scatter(['top0','top1','log1','log2'],lambda x,z:W(x,z)*(np.hypot(x,z)>14)*np.clip(.30+1.1*blow(x,z),0,1),8.5,(.7,1.25),.8,dens=.75,w=[.38,.38,.12,.12],solidgap=1.2),s.scatter(['limb0','limb1','limb2','stick0','stump'],lambda x,z:W(x,z)*np.clip(.35+.9*blow(x,z),0,1),2.6,(.55,1.5),.45,dens=.62,w=[.30,.30,.25,.12,.03],solidgap=.35))
    s.ug=np.clip(pn(S,40,3,.6,6)*.20+.10+.5*cv2.GaussianBlur(s.open_,(0,0),9)+.3*wet*(1-SW),0,1)*(1-s.sand)*(s.deep<.05)*(1-.6*s.straw)
    s.save(dict(start=[74,268,math.pi*.03],home=[62,256,88,282],fence=False,ridge=False,water=[dict(kind='pond',y=round(lvl_p,3),box=[P0[0]-62,P0[1]-46,P0[0]+62,P0[1]+46]),dict(kind='swamp',y=round(lvl_s,3),box=[-512,40,60,512])],sun=[232,250],greet='An old logging road runs north from here. Your stand is off its end, on the west side of the cutover.')); s.C=C; s.cut=cut; s.SW=SW; s.rp=rp; return s
if __name__=='__main__':
    import pickle; w=sys.argv[1:] or['farm','pocomoke']
    for k in w: m=globals()[k](); pickle.dump({q:getattr(m,q) for q in('id','name','size','half','S','H','open_','trail','deep','dense','sand','briar','thick','paths','beds')}|{'can':m.can,'pine':getattr(m,'pine',None),'SW':getattr(m,'SW',None),'start':json.load(open(D+k+'.json'))['start']},open(TMP+f'/{k}.pkl','wb'))
