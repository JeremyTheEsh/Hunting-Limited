# Sound bank and loops for 0.7, cut from real recordings (Freesound, CC0 / CC BY; see src_ext/CREDITS.txt).
# Run:  python3 sounds3.py [bank] [own] [loops]
import numpy as np, soundfile as sf, json, sys, subprocess, struct
from scipy.signal import butter,sosfiltfilt,resample_poly,fftconvolve,stft,istft,find_peaks
from where import GAME,RAW,TMP,packer
SR=44100; FS=RAW+'/snd/fs/'; OUT=GAME+'/snd/'; DL=TMP+'/'; WHAT=sys.argv[1:] or ['bank','own','loops']; ENC=packer() if 'bank' in WHAT else ''
rng=np.random.default_rng(12); N=lambda t:int(t*SR); C={}
def filt(x,lo=0,hi=0,o=2):
    if lo and hi: s=butter(o,[lo/(SR/2),hi/(SR/2)],'band',output='sos')
    elif lo: s=butter(o,lo/(SR/2),'high',output='sos')
    else: s=butter(o,hi/(SR/2),'low',output='sos')
    return sosfiltfilt(s,x,axis=0)
def rd(i,mono=True,a=0,b=None):
    k=(i,mono,a,b)
    if k not in C:
        inf=sf.info(f'{FS}{i}.ogg'); x,sr=sf.read(f'{FS}{i}.ogg',start=int(a*inf.samplerate),stop=int(b*inf.samplerate) if b else None,always_2d=True)
        if mono: x=x[:,np.argmax((x**2).sum(0))][:,None]      # one microphone, not a comb-filtered mix of two
        if sr!=SR: g=np.gcd(sr,SR); x=resample_poly(x,SR//g,sr//g,axis=0)
        C[k]=x[:,0] if mono else x
    return C[k]
def denoise(x,q=8,over=1.6,floor=.05,nf=1024):
    """take away what is there all the time (hiss, hum, insects), leaving what happens"""
    f,t,Z=stft(x,SR,nperseg=nf,noverlap=nf*3//4); P=np.abs(Z)**2; n=np.percentile(cv(P),q,axis=1)[:,None]; g=np.clip(1-over*n*1.6/np.maximum(P,1e-14),floor**2,1)**.5
    y=istft(Z*g,SR,nperseg=nf,noverlap=nf*3//4)[1]; return np.pad(y,(0,max(0,len(x)-len(y))))[:len(x)]
def cv(P,k=5): return np.apply_along_axis(lambda r:np.convolve(r,np.ones(k)/k,'same'),1,P)
def rms(x,w): c=np.cumsum(np.concatenate([[0.],x**2])); i=np.arange(len(x)); a=np.clip(i-w//2,0,len(x)); b=np.clip(i-w//2+w,0,len(x)); return np.sqrt(np.maximum(c[b]-c[a],0)/w)
def loud(x,sr=SR,band=(1000,8000)):      # loudest 60 ms between 1 and 8 kHz: what decides whether a step is heard
    s=butter(2,[band[0]/(sr/2),band[1]/(sr/2)],'band',output='sos'); y=sosfiltfilt(s,x,axis=0); y=y if y.ndim==1 else np.sqrt((y**2).mean(1)); return rms(y,int(.06*sr)).max()
def fade(x,a=.006,b=.04):
    x=x.copy(); n,m=N(a),N(b); x[:n]*=np.linspace(0,1,n)**2; x[-m:]*=np.cos(np.linspace(0,np.pi/2,m))**2; return x
def soft(x,p=.95):      # tame the odd spike without dulling it
    k=p*.6; a=np.abs(x); return np.where(a<k,x,np.sign(x)*(k+(p-k)*np.tanh((a-k)/(p-k))))
def steps(i,hp,longest,want,a=0,b=None,shortest=.09,dn=True,gap=.28,win=.02):
    """cut clean single steps out of a walk"""
    x=filt(rd(i,True,a,b),hp); x=denoise(x) if dn else x; h=N(.005); e=20*np.log10(rms(filt(x,1200),N(win))[::h]+1e-7); p,_=find_peaks(e,distance=int(gap/.005),prominence=7); med=np.median(e[p]); o=[]
    for k in p:
        if abs(e[k]-med)>8: continue
        s=k
        while s>1 and k-s<.13/.005 and e[s]>e[k]-20 and not(k-s>6 and e[s-1]>e[s]+.6 and e[s]<e[k]-9): s-=1
        t=k
        while t<len(e)-2 and t-s<longest/.005 and e[t]>e[k]-24 and not(t-k>shortest/.005 and e[t:t+8].mean()>e[t]+5): t+=1
        if (t-s)*.005<shortest or t>=len(e)-3 or s<2: continue
        y=x[max(0,s*h-N(.008)):t*h+N(.03)]; o.append((e[k]-max(e[max(s-3,0)],e[min(t+3,len(e)-1)]),fade(y,.006,min(.06,len(y)/SR*.3))))
    o.sort(key=lambda q:-q[0]); r=[q[1] for q in o[:want]]; print(f'  {i}: {len(p)} steps heard, kept {len(r)}, clean by {o[0][0]:.0f}..{o[min(want,len(o))-1][0]:.0f} dB, {np.mean([len(q) for q in r])/SR:.2f}s'); return r
def level(vs,to): return [v*to/loud(v) for v in vs]
def seg(i,a,b,lo=0,hi=0,dn=False,mono=True,fa=.01,fb=.08,over=1.6): 
    m=1.0; x=rd(i,mono,max(0,a-m),b+m); x=filt(x,lo,hi) if lo or hi else x; x=denoise(x,over=over) if dn else x; k=N(min(a,m)); return fade(x[k:k+N(b-a)],fa,fb)
def mix(T,parts):
    y=np.zeros(N(T))
    for t,g,x in parts: i=N(t); m=min(len(x),len(y)-i); y[i:i+m]+=x[:m]*g
    return y
def noise(T): return rng.standard_normal(N(T))
def thud(T,f,d): t=np.arange(N(T))/SR; return np.sin(2*np.pi*(f*t+f*.012*(1-np.exp(-t/.012))))*np.exp(-t/d)*np.minimum(t/.004,1)
def pitch(x,k): return np.interp(np.arange(0,len(x)-1,k),np.arange(len(x)),x)

def material():
    M={}
    print('deer'); d=steps('628400',400,.27,30,win=.014); M['deer']=d
    print('boots'); b=steps('635875',160,.36,8,0,8.2,dn=False)+steps('66631',160,.42,7)+steps('329599',160,.40,4)+steps('329601',160,.40,3)+steps('683958',160,.38,3); M['boot']=b
    print('wet'); w=steps('455063',160,.34,14)+steps('503262',160,.32,6)
    def dull(x):      # damp leaves: same movement, no snap to it
        y=filt(x,0,2600,1); y=y*.8+x*.10; e=rms(y,N(.012)); return y*np.minimum(1,(np.percentile(e,80)/np.maximum(e,1e-6))**.5)
    M['wet']=[dull(x) for x in w]
    print('grass'); M['grass']=steps('726887',300,.34,9)+steps('578453',400,.30,5)
    return M

if 'bank' in WHAT or 'own' in WHAT: M=material()
from importlib import util
if 'bank' in WHAT:
    h=np.load(DL+'hr.npz'); ir=h['ir'].astype(float); src=np.stack([h[k] for k in h.files if k!='ir']).reshape(-1,3)
    F=np.fft.rfft(ir,1024,axis=1); avg=np.sqrt((np.abs(F)**2).mean((0,2))); f=np.fft.rfftfreq(1024,1/SR); inv=1/np.maximum(avg,avg.max()*.06); inv[f<150]=inv[np.argmin(abs(f-150))]; inv[f>15000]=inv[np.argmin(abs(f-15000))]
    k=9; inv=np.convolve(np.pad(inv,k//2,'edge'),np.ones(k)/k,'valid'); cep=np.fft.irfft(np.log(inv)); w=np.zeros(1024); w[0]=w[512]=1; w[1:512]=2; mp=np.exp(np.fft.rfft(cep*w)); IR=np.fft.irfft(F*mp[None,:,None],1024,axis=1)[:,:400]; IR/=np.sqrt((IR**2).sum(1).mean())
    i90=np.argmin(abs(src[:,0]-90)+abs(src[:,1])*3); E=(IR[i90]**2).sum(0); ccw=E[0]>E[1]
    def hrir(az,el):
        a=(-az)%360 if ccw else az%360; da=(src[:,0]-a+180)%360-180; return IR[np.argmin((da*np.cos(np.radians(el)))**2+(src[:,1]-el)**2)]
    # how loud the old bank was, so every volume in the game still means the same thing
    old=json.load(open(DL+'bank_raw.json'))['sounds']; raw=np.memmap(DL+'bank_raw.bin','<i2','r')
    def was(n):
        m=old[n]; r=[]
        for v in range(m['nv']): o=m['off']//2+v*len(m['els'])*m['naz']*m['n']*2; r.append(loud(raw[o:o+m['n']*2].reshape(-1,2)/32768.,32000))
        return float(np.mean(r))
    SR2=32000; clips=[]; meta={}; TAILSRC={}
    def add(name,vs,naz,els,ref,db=0.,spread=1.5,band=(1000,8000)):
        """ref: old sound whose loudness this one keeps; db: difference from it"""
        want=was(ref)*10**(db/20); vs=[v*10**(rng.normal(0,spread)/20) for v in level(vs,1.)]; n=int(np.ceil(max(len(v) for v in vs)*SR2/SR))+260; o=[]
        for v in vs:
            for el in els:
                for a in range(naz):
                    az=a*360/naz; H=hrir(az,el); s=np.stack([fftconvolve(v,H[:,c]) for c in(0,1)],1); b=(1-np.cos(np.radians(az)))/2; s=s*(1-.35*b)+filt(s,0,4500,1)*.35*b; s=resample_poly(s,320,441,axis=0)[:n]; o.append(np.pad(s,((0,n-len(s)),(0,0))))
        o=np.array(o); L=np.mean([loud(o[j*len(els)*naz],SR2,band) for j in range(len(vs))]); o*=want/L; pk=np.percentile(np.abs(o).max((1,2)),60); g=min(1.,.80/pk) if pk>.8 else 1.; g=max(g,min(.80/pk,4.)); o=soft(o*g); meta[name]=dict(n=n,nv=len(vs),naz=naz,els=els,db=round(float(-20*np.log10(g)),2)); clips.append((name,(o*32767).astype('<i2')))
        TAILSRC[name]=(vs[:6],o[:: len(els)*naz][:6].copy(),meta[name]['db'])
        print(f'{name}: {len(vs)} x {len(v)/SR:.2f}s, stored gain {-meta[name]["db"]:+.1f} dB, level {20*np.log10(want):.1f} dB')
    d=M['deer']; b=M['boot']; wet=M['wet']; gr=M['grass']; tw=lambda i,a,b_,**k:seg(i,a,b_,600,0,**k)
    snaps=[tw('251464',0,.30),tw('114300',.33,.75),tw('683793',.55,1.25),tw('766038',.55,.95,dn=True),tw('766038',2.65,3.05,dn=True),tw('766038',6.25,6.7,dn=True),tw('766038',11.55,12.0,dn=True),tw('379176',.45,.85),tw('379176',2.4,2.75)]
    add('dry',d[:20],24,[-40,-10],'dry',3,2.0); add('hop',[fade(x[:N(.17)],.004,.05) for x in d[10:22]],24,[-20],'hop',3)
    add('wet',wet[:8],24,[-40,-10],'wet'); add('hopwet',[fade(x[:N(.16)],.004,.05) for x in wet[9:15]],24,[-20],'hopwet'); add('grass',[fade(x[:N(.29)],.006,.07) for x in gr[:6]],24,[-40,-10],'grass')
    add('boot',b[:9]+b[12:21],12,[-40],'dry',0,1.5); add('bootwet',wet[:12],12,[-40],'wet'); add('bootgrass',gr[:9],12,[-40],'grass')
    heavy=[mix(.42,[(0,.7,b[i]/np.abs(b[i]).max()),(.03,.7,d[i]/np.abs(d[i]).max()),(.0,.45,thud(.2,58,.045))]) for i in range(6)]; add('bound',heavy,24,[-20],'bound',3)
    add('twig',[mix(.42,[(0,1,s/np.abs(s).max()),(rng.uniform(0,.05),.20,d[k]/np.abs(d[k]).max())]) for k,s in enumerate(snaps[:2]+snaps[3:9])],24,[-20],'twig',2)
    # the snort: a real whitetail, recorded across a hollow. One clean blow, and it is never the same pitch twice
    s=seg('816601',44.20,44.95,650,12000,dn=True,over=2.2,fa=.012,fb=.22); s1=seg('816601',40.69,41.22,600,2600,dn=True,over=2.,fa=.012,fb=.2); hi=filt(s,2600)[:len(s1)]; s1=s1.copy(); s1[:len(hi)]+=hi*.8*loud(s1)/loud(s); add('blow',[s,pitch(s,1.07),s1],24,[-10],'blow')
    add('stomp',[mix(.3,[(0,.8,thud(.25,64,.05)),(.0,.5,b[i]/np.abs(b[i]).max())]) for i in(2,9)],24,[-20],'stomp')
    br=seg('663304',.36,.75,200); add('crash',[mix(1.4,[(0,.8,b[1]/np.abs(b[1]).max()),(.10,.8,br/np.abs(br).max()),(.22,.8,b[8]/np.abs(b[8]).max()),(.34,.9,thud(.35,46,.09)),(.36,1,b[9]/np.abs(b[9]).max()),(.46,.6,snaps[1]/np.abs(snaps[1]).max()),(.60,.7,b[10]/np.abs(b[10]).max()),(.78,.5,d[4]/np.abs(d[4]).max()),(.95,.4,d[7]/np.abs(d[7]).max())])],24,[-10],'crash')
    # arrow into a tree, into the ground, into a deer
    hit=seg('179996',.43,.80,90,dn=False,fa=.002,fb=.2); add('wood',[mix(.4,[(0,1,hit/np.abs(hit).max()),(0,.4,thud(.3,170,.05))])],24,[0],'wood')
    add('dirt',[mix(.35,[(0,.7,thud(.2,120,.028)),(.0,.7,d[3]/np.abs(d[3]).max())])],24,[-20],'dirt')
    n=N(.4); env=lambda a,dd:np.minimum(np.arange(n)/SR/a,1)*np.exp(-np.maximum(np.arange(n)/SR-a,0)/dd); q=filt(noise(.4),70,420)*env(.002,.035); q2=filt(noise(.4),900,2600)*env(.001,.010); add('body',[q/np.abs(q).max()+.5*q2/np.abs(q2).max()],24,[-20],'body')
    J=json.load(open(DL+'bank_raw.json')); m=old['grunt']; meta['grunt']=dict(n=m['n'],nv=m['nv'],naz=m['naz'],els=m['els'],db=0.); clips.append(('grunt',np.array(raw[m['off']//2:m['off']//2+m['nv']*m['naz']*m['n']*2]).reshape(-1,m['n'],2)))
    # birds
    cr=lambda a,b_:seg('804828',a,b_,650,2700,dn=True,fa=.03,fb=.15); add('crow',[cr(22.35,24.15),cr(51.35,53.2),cr(27.75,29.0)],12,[20],'crow')
    add('chick',[seg('703254',0,1.36,1500,11000,fa=.02,fb=.1),seg('574255',1.05,2.5,1800,9500,dn=True,fa=.02),seg('574255',7.05,8.45,1800,9500,dn=True,fa=.02)],12,[10],'chick')
    add('jay',[seg('464787',1.85,3.0,1500,9000,dn=True,fa=.03,fb=.15),seg('464787',3.7,5.1,1500,9000,dn=True,fa=.03,fb=.15)],12,[15],'crow',-1)
    add('drum',[seg('344226',.25,1.18,150,9000,fa=.02,fb=.06),seg('344226',5.62,6.88,150,9000,fa=.02,fb=.03)],12,[20],'crow',-4,band=(300,8000))
    ge=seg('423346',1.2,6.2,280,3200,dn=True,fa=.8,fb=1.6); ge=filt(ge,0,1500,1)*.8+ge*.2; add('geese',[ge],8,[20],'crow',-4)
    add('owl',[seg('467414',2.15,5.65,180,1400,dn=True,fa=.05,fb=.4)],12,[10],'crow',-6,band=(200,1500))
    inp=bytearray(); cnt=[]
    for name,o in clips:
        for c in o: inp+=struct.pack('<i',len(c))+c.tobytes()
    out=subprocess.run([ENC],input=bytes(inp),stdout=subprocess.PIPE,check=True).stdout; p=0; res=bytearray()
    for name,o in clips:
        meta[name]['off']=len(res)
        for c in o: z,=struct.unpack_from('<i',out,p); res+=out[p+4:p+4+z]; p+=4+z; meta[name]['sz']=z
        print(name,(len(res)-meta[name]['off'])/1e6)
    open(OUT+'bank.bin','wb').write(res); json.dump(dict(sr=SR2,sounds=meta),open(OUT+'bank.json','w')); print('bank',len(res)/1e6,'MB')
    # What the woods give back: the same sound after it has bounced around between the trunks. Mostly mids, no edges,
    # and only loosely from one side. The game mixes this in with distance. Loudness matches the clean clip's energy.
    R3=16000; tr=np.random.default_rng(77); T3=.72; nt=int(T3*R3); t=np.arange(nt)/R3
    def band(x,lo,hi): S=butter(2,[lo,hi],'bandpass',fs=R3,output='sos'); from scipy.signal import sosfilt; return sosfilt(S,x)
    def late(): return sum(g*band(tr.standard_normal(nt),lo,hi)*np.exp(-6.9*t/rt) for lo,hi,rt,g in((250,700,.62,.55),(700,1600,.72,1.),(1600,3200,.52,.85),(3200,6000,.30,.45)))*np.minimum(t/.022,1)**.7
    def early():
        x=np.zeros((nt,2)); 
        for k in range(22):
            ti=.006+.13*tr.random()**1.4; i=int(ti*R3); itd=tr.integers(-9,10); g=np.exp(-ti/.055)*tr.uniform(.4,1)*tr.choice([-1,1]); w=np.array([1,.7,.3]) if tr.random()<.6 else np.array([.6,1,.6,.2]); il=tr.uniform(-.35,.35)
            for c in(0,1): j=i+(max(itd,0) if c else max(-itd,0)); x[j:j+len(w),c]+=w*g*(1+(il if c else -il))
        return x
    irs=[]
    for k in range(6): e=early(); l=np.stack([late(),late()],1); mid=late()[:,None]; l=.75*l+.5*mid; irs.append(e/np.sqrt((e**2).sum())*.62+l/np.sqrt((l**2).sum())*.78)
    tm={}; tc=[]
    for name in ('dry','wet','grass','hop','hopwet','twig','bound','blow','stomp','crash','wood','dirt','body'):
        vs,ref,gdb=TAILSRC[name]; o=[]; na=8
        for v,rf in zip(vs,ref):
            m16=resample_poly(v,160,441); En=(rf.astype(float)**2).sum()/2/SR2*10**(gdb/10)
            for a in range(na):
                H=hrir(a*45,-10); dr=np.stack([resample_poly(fftconvolve(v,H[:,c]),160,441) for c in(0,1)],1); ir_=irs[tr.integers(6)]; y=np.stack([.8*fftconvolve(m16,ir_[:,c])[:nt+2000]+.75*fftconvolve(dr[:,c],ir_[:,c])[:nt+2000] for c in(0,1)],1); y=y/np.sqrt((y**2).sum()/2/R3)*np.sqrt(En); q=int(.12*R3); y[-q:]*=np.linspace(1,0,q)[:,None]**2; o.append(y)
        n=max(map(len,o)); o=np.array([np.pad(y,((0,n-len(y)),(0,0))) for y in o]); g=min(.8/np.abs(o).max(),30.); o*=g; tm[name]=dict(n=n,nv=len(vs),naz=na,els=[0],db=round(float(-20*np.log10(g)),2)); tc.append((name,(o*32767).astype('<i2')))
    inp=bytearray()
    for name,o in tc:
        for c in o: inp+=struct.pack('<i',len(c))+c.tobytes()
    out=subprocess.run([ENC],input=bytes(inp),stdout=subprocess.PIPE,check=True).stdout; p=0; rs3=bytearray()
    for name,o in tc:
        tm[name]['off']=len(rs3)
        for c in o: z,=struct.unpack_from('<i',out,p); rs3+=out[p+4:p+4+z]; p+=4+z; tm[name]['sz']=z
    open(OUT+'woods.bin','wb').write(rs3); json.dump(dict(sr=R3,sounds=tm),open(OUT+'woods.json','w')); print('woods',len(rs3)/1e6,'MB',{k:v['db'] for k,v in tm.items()})

def save(n,x,p=None):
    x=x if x.ndim>1 else np.stack([x,x],1)
    if p: x=x*p/np.abs(x).max()
    sf.write(OUT+n+'.wav',np.clip(x,-.98,.98),SR,subtype='PCM_16'); print(n,'%.2fs peak %.2f'%(len(x)/SR,np.abs(x).max()))
if 'own' in WHAT:
    st=lambda i,a,b_,lo,hi,fa=.03,fb=.1:seg(i,a,b_,lo,hi,mono=False,fa=fa,fb=fb)
    for k,(i,a,b_) in enumerate([('850705',2.0,2.75),('850705',6.4,7.2),('837948',.30,.95),('837948',6.6,7.2)]): save(f'cloth{k}',seg(i,a,b_,250,7000,fa=.08,fb=.25),.27)
    for k,i in enumerate(('797993','797992')): x=rd(i); x=filt(x,140); q=N([.75,.55][k]); save(f'creak{k}',fade(x[q:q+N(.55)],.03,.2),.27)
    # climbing: aluminium rungs taking weight
    for k,a in enumerate((1.20,2.42,3.10,4.70)): save(f'rung{k}',fade(filt(rd('880238'),160)[N(a):N(a+.42)],.01,.18),.30)
    # drawing a compound: sleeve and glove, then the cams rolling over
    T=1.55; sl=seg('850705',4.2,5.75,300,5000,fa=.15,fb=.4); t=np.arange(N(T))/SR; tick=np.zeros(N(T)); 
    for q in np.cumsum(rng.uniform(.018,.05,60)):
        if q<1.25: i=N(q); L=N(.012); tt=np.arange(L)/SR; tick[i:i+L]+=np.sin(2*np.pi*rng.uniform(1700,3400)*tt)*np.exp(-tt/.0018)*rng.uniform(.2,1)*np.interp(q,[0,.3,.95,1.25],[.2,.7,1,.1])
    y=mix(T,[(0,1,sl/np.abs(sl).max()*.8),(0,.16,filt(tick,900,6000))]); save('draw',y,.30); save('letdown',mix(.9,[(0,1,seg('850705',7.4,8.25,250,4000,fa=.1,fb=.4))]),.24)
    # the shot: a real string and limbs, with the low knock of a compound under it
    bw=seg('209399',.018,.33,90,fa=.0015,fb=.16); lo=seg('384918',.03,.30,45,900,fa=.002,fb=.15); save('shot',mix(.40,[(0,.95,bw/np.abs(bw).max()),(.002,.55,lo/np.abs(lo).max()),(0,.18,thud(.3,92,.06))]),.74)
    # heartbeat: felt more than heard
    h_=rd('216221'); h_=filt(h_,28,230); e=rms(h_,N(.03)); pk,_=find_peaks(e,distance=N(.55),height=e.max()*.4); k=pk[len(pk)//2]; x=fade(h_[k-N(.09):k+N(.53)],.02,.15); save('heart',x,.72)
if 'loops' in WHAT:
    def loop(x,f=3.0): m=N(f); w=np.linspace(0,1,m)[:,None]; y=x[:-m].copy(); y[:m]=y[:m]*np.sqrt(w)+x[-m:]*np.sqrt(1-w); return np.vstack([y,y[:8]])      # ears.gd stops 8 samples short
    def even(x,r,w=2.5,k=.7):      # gusts come from the game, so level the recording's own
        e=np.sqrt(sum(np.maximum(fftconvolve(x[:,c]**2,np.hanning(N(w))/np.hanning(N(w)).sum(),'same'),1e-12) for c in(0,1))/2); x=x*((np.median(e)/np.maximum(e,np.median(e)*.15))**k)[:,None]; return np.clip(x*r/x.std(),-.98,.98)
    b=lambda i,a,e_,lo,hi:filt(rd(i,False,a,e_),lo,hi)
    calm=b('574284',84,111,110,6000)*1.0; calm/=calm.std(); c2=b('209339',104,131,250,7000); c2/=c2.std(); save('air',loop(even(calm[:N(27)]*.55+c2[:N(27)]*.8,.05)))
    save('wind_low',loop(even(b('209339',30,57,60,900),.12)))
    g1=[b('209339',44.5,53.5,1500,11000),b('209339',139.5,154.5,1500,11000),b('209339',57.5,66,1500,11000)]; g1=[even(x,1.,1.5,1.) for x in g1]; m=N(2); y=g1[0]
    for q in g1[1:]: w=np.linspace(0,1,m)[:,None]; y=np.vstack([y[:-m],y[-m:]*np.sqrt(1-w)+q[:m]*np.sqrt(w),q[m:]])
    # dry leaves scraping along the ground and ticking on the trees, thin on top of the wind
    rs=rd('750284',False,4,46); rs=filt(rs,1800); r=np.zeros_like(y); 
    for k in range(46): i=rng.integers(0,len(rs)-N(.9)); q=rs[i:i+N(rng.uniform(.25,.8))]; q=q/(q.std()+1e-6)*np.hanning(len(q))[:,None]*rng.uniform(.15,1); j=rng.integers(0,len(r)-len(q)); r[j:j+len(q)]+=q
    y=y/y.std()+.45*r/r.std(); save('wind_leaf',loop(np.clip(y*.10/y.std(),-.9,.9)))
    d=b('578067',4,24,220,12000); d/=d.std(); e_=rd('736280',True,10,30); e_=filt(e_,500,12000); e2=rd('736280',True,34,54); e2=filt(e2,500,12000); e_=np.stack([e_,e2[:len(e_)]],1); e_/=e_.std(); n=min(len(d),len(e_)); y=d[:n]*.75+e_[:n]*.55; save('rain',loop(np.clip(y*.027/y.std(),-.9,.9)))
