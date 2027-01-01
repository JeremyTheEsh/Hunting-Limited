# The rustles heard in the wind loop, as deer steps in dry leaves. Added behind what sounds4.py made
# Sounds for 0.8, added behind the ones sounds3.py made: nothing that is already in bank.bin / woods.bin is touched.
# Recorded footsteps on a sandy path, pine needles, swamp water, briars, the climber, the paper map, dawn birds.
# Run:  python3 sounds4.py OUTDIR [bank] [own] [loops]      (OUTDIR must hold bank.* and woods.* to add to; running it again replaces only its own sounds)
import numpy as np, soundfile as sf, json, sys, subprocess, struct, os
from scipy.signal import butter,sosfiltfilt,sosfilt,resample_poly,fftconvolve,stft,istft,find_peaks
from scipy.ndimage import uniform_filter
from walk4 import walk,declick
from where import RAW,TMP,packer
SR=44100; SR2=32000; R3=16000; FS=RAW+'/snd/fs/'; DL=TMP+'/'; OUT=sys.argv[1].rstrip('/')+'/'; WHAT=sys.argv[2:] or ['bank','own','loops']; ENC=packer() if 'bank' in WHAT else ''
MINE=['rustle']
rng=np.random.default_rng(48); N=lambda t:int(t*SR); C={}
def filt(x,lo=0,hi=0,o=2):
    if lo and hi: s=butter(o,[lo/(SR/2),hi/(SR/2)],'band',output='sos')
    elif lo: s=butter(o,lo/(SR/2),'high',output='sos')
    else: s=butter(o,hi/(SR/2),'low',output='sos')
    return sosfiltfilt(s,x,axis=0)
def rd(i,mono=True,a=0,b=None):
    k=(i,mono,a,b)
    if k not in C:
        inf=sf.info(f'{FS}{i}.ogg'); x,sr=sf.read(f'{FS}{i}.ogg',start=int(a*inf.samplerate),stop=int(b*inf.samplerate) if b else None,always_2d=True)
        if mono: x=x[:,np.argmax((x**2).sum(0))][:,None]
        if sr!=SR: g=np.gcd(sr,SR); x=resample_poly(x,SR//g,sr//g,axis=0)
        C[k]=x[:,0] if mono else (x if x.shape[1]>1 else np.repeat(x,2,1))
    return C[k]
def denoise(x,q=12,over=1.5,floor=.12,nf=1024):
    f,t,Z=stft(x,SR,nperseg=nf,noverlap=nf*3//4); P=uniform_filter(np.abs(Z)**2,(3,3)); n=np.percentile(P,q,axis=1)[:,None]; g=np.clip(1-over*n*1.6/np.maximum(P,1e-16),floor**2,1)**.5; g=uniform_filter(g,(3,3))
    y=istft(Z*g,SR,nperseg=nf,noverlap=nf*3//4)[1]; return np.pad(y,(0,max(0,len(x)-len(y))))[:len(x)]
def rms(x,w): c=np.cumsum(np.concatenate([[0.],x**2])); i=np.arange(len(x)); a=np.clip(i-w//2,0,len(x)); b=np.clip(i-w//2+w,0,len(x)); return np.sqrt(np.maximum(c[b]-c[a],0)/w)
def loud(x,sr=SR,band=(1000,8000)): s=butter(2,[band[0]/(sr/2),band[1]/(sr/2)],'band',output='sos'); y=sosfiltfilt(s,x,axis=0); y=y if y.ndim==1 else np.sqrt((y**2).mean(1)); return rms(y,int(.06*sr)).max()
def fade(x,a=.006,b=.04):
    x=x.copy(); n,m=N(a),N(b); x[:n]*=np.linspace(0,1,n)**2; x[-m:]*=np.cos(np.linspace(0,np.pi/2,m))**2; return x
def soft(x,p=.95): k=p*.6; a=np.abs(x); return np.where(a<k,x,np.sign(x)*(k+(p-k)*np.tanh((a-k)/(p-k))))
def seg(i,a,b,lo=0,hi=0,dn=False,fa=.01,fb=.08,over=1.5):
    m=1.2; x=rd(i,True,max(0,a-m),b+m); x=filt(x,lo,hi) if lo or hi else x; x=denoise(x,over=over) if dn else x; k=N(min(a,m)); return fade(x[k:k+N(b-a)],fa,fb)
def nz(x): return x/(np.abs(x).max()+1e-9)
def eq(x): return x/(rms(x,N(.06)).max()+1e-9)*.25      # same body, whatever the spikes do
def mix(T,parts):
    y=np.zeros(N(T))
    for t,g,x in parts: i=N(t); m=min(len(x),len(y)-i); y[i:i+m]+=x[:m]*g
    return y
def thud(T,f,d): t=np.arange(N(T))/SR; return np.sin(2*np.pi*(f*t+f*.012*(1-np.exp(-t/.012))))*np.exp(-t/d)*np.minimum(t/.004,1)
def pitch(x,k): return np.interp(np.arange(0,len(x)-1,k),np.arange(len(x)),x)
def steps(i,hp,longest,want,a=0,b=None,shortest=.09,gap=.28,win=.03,drop=24,top=1200,dn=True):
    x=filt(rd(i,True,a,b),hp); x=denoise(x,over=1.1) if dn else x; h=N(.005); e=20*np.log10(rms(filt(x,top),N(win))[::h]+1e-7); p,_=find_peaks(e,distance=int(gap/.005),prominence=6); med=np.median(e[p]); o=[]
    for k in p:
        if abs(e[k]-med)>9: continue
        s=k
        while s>1 and k-s<.16/.005 and e[s]>e[k]-20: s-=1
        t=k
        while t<len(e)-2 and t-s<longest/.005 and e[t]>e[k]-drop and not(t-k>shortest/.005 and e[t:t+8].mean()>e[t]+5): t+=1
        if (t-s)*.005<shortest or t>=len(e)-3 or s<2: continue
        y=x[max(0,s*h-N(.01)):t*h+N(.05)]; o.append((e[k]-max(e[s-2],e[t+2]),fade(y,.008,min(.10,len(y)/SR*.35))))
    o.sort(key=lambda q:-q[0]); r=[q[1] for q in o[:want]]; print(f'  {i}: {len(p)} heard, kept {len(r)}, clean by {o[0][0]:.0f}..{o[min(want,len(o))-1][0]:.0f} dB, {np.mean([len(q) for q in r])/SR:.2f}s'); return r
def even(vs,k=.5):
    """lean every step half way toward the average tone, so one hissy or dull take does not stick out"""
    f=np.fft.rfftfreq(32768,1/SR); E=np.geomspace(150,14000,15); S=np.array([[10*np.log10((np.abs(np.fft.rfft(v,32768))**2)[(f>=a)&(f<b)].mean()+1e-15) for a,b in zip(E[:-1],E[1:])] for v in vs]); S-=S.mean(1)[:,None]; M=np.median(S,0); c=np.sqrt(E[1:]*E[:-1]); o=[]
    for v,s in zip(vs,S): g=10**(np.interp(np.log(np.maximum(f,1)),np.log(c),np.clip((M-s)*k,-8,8))/20); o.append(np.fft.irfft(np.fft.rfft(v,32768)*g)[:len(v)])
    return o

# ---------- the sounds themselves ----------
crk=lambda: filt(denoise(rd('846422'),over=1.0),1700,9000)      # dry conifer needles rubbed close to a microphone
def needles(x,amt,cut,T,body,bf,seed):
    """a step taken on pine needles: the push without the crunch, a little dry crinkle in it, and the soft give of the ground"""
    r=np.random.default_rng(seed); y=filt(x,0,cut,1); y=y*np.minimum(1,1.5*rms(y,N(.06))/np.maximum(rms(y,N(.008)),1e-7)); y=eq(y)[:N(T)]; e=rms(y,N(.03)); c=CR; i=r.integers(0,len(c)-len(y)); q=c[i:i+len(y)]*np.sqrt(e/e.max()); q=eq(q)
    z=mix(T,[(0,1,y),(0,amt,q),(.012+.02*r.random(),body,thud(.22,bf*r.uniform(.9,1.12),.035))]); return fade(z,.012,T*.35)
def feet():
    global CR; CR=crk(); w=even(walk(32)); M={'bootsand':[fade(x[:N(.385)],.006,.09) for x in w[:18]]}
    M['bootneedle']=[needles(x,.30,1500,.32,.16,70,k) for k,x in enumerate(w[18:30])]
    d=steps('628400',300,.22,30,win=.014); M['needle']=[needles(x,.22,1300,.20,.07,95,60+k) for k,x in enumerate(d[8:20])]
    sw=steps('334252',90,.60,7,0,60,shortest=.25,gap=.6,win=.05,top=500)+steps('342932',90,.60,2,14,26.4,shortest=.2,gap=.6,win=.05,top=500)
    M['bootwater']=[mix(.61,[(0,1,eq(filt(x,0,6500,1))),(.0,.12,thud(.3,62,.06))]) for x in even(sw,.35)[:10]]; M['bootwater']=[fade(x,.012,.16) for x in M['bootwater']]
    sp=steps('342932',120,.42,4,0,14,shortest=.16,gap=.4,top=700)+steps('265582',140,.40,4,0,11,shortest=.14,gap=.4,top=700); M['splash']=[fade(x[:N(.35)],.006,.13) for x in (lambda q:q[:3]+q[4:6])(even(sp,.4))]
    # briars: stems dragging along canvas, letting go one after another
    dry=rd('618113'); d2=rd('770088'); cl=filt(rd('850705'),300,5000); d=[]; H=N(.01); r=np.random.default_rng(5)
    for src,hp in((dry,350),(d2,300)):
        x=filt(src,hp,11000); e=rms(x,N(.12))[::H]; L=95; sc=[]
        for a in range(int(1.2/.01),len(e)-L-120,6): q=e[a:a+L]; sc.append((q[20:70].mean()/(q[0]+q[-1]+1e-6)*np.sqrt(q.max()/np.percentile(e,90)),a))
        sc.sort(reverse=True); used=[]
        for s,a in sc:
            if all(abs(a-u)>L for u in used): used.append(a); d.append((s,x[a*H:a*H+N(.95)]))
            if len(used)==(5 if src is dry else 3): break
    snag=[seg('379176',.45,.85,700),seg('379176',2.4,2.75,700),seg('114300',.33,.70,700)]; o=[]
    for k,(s,x) in enumerate(d):
        T=[.95,.82,.95,.75,.9,.95,.8,.95][k]; x=x[:N(T)]; x=x*np.minimum(1,1.8*rms(x,N(.08))/np.maximum(rms(x,N(.005)),1e-7)); t=np.linspace(0,1,len(x)); x=x*np.sin(np.pi*t**.8)**.5; j=r.integers(3,6); w=.30+.70*np.clip(sum(np.exp(-((t-m-.10*r.uniform(-1,1)/j)/(.32/j))**2) for m in (np.arange(j)+.5)/j),0,1); x=x*w; a=r.integers(N(1.5),N(10)); c=cl[a:a+len(x)]*np.sin(np.pi*t)
        o.append(fade(mix(T,[(0,1,eq(x)),(0,.55,eq(c))]+[(r.uniform(.12,T-.45),r.uniform(.22,.42),nz(snag[r.integers(3)])*.8) for _ in range(r.integers(2,5))]),.05,.2))
    M['brushing']=o; return M
def birds():
    B={}; sg=lambda i,a,b,lo,hi,fa=.03,fb=.15,ov=1.5:seg(i,a,b,lo,hi,dn=True,fa=fa,fb=fb,over=ov)
    B['cardinal']=[sg('513945',4.82,6.93,1100,10000),sg('737543',.05,1.83,900,9000)]
    B['wren']=[sg('703459',1.98,3.75,1300,9000,fb=.2),sg('636744',2.72,4.5,1300,10000,fb=.25),sg('512083',2.05,3.82,1300,9000)]
    B['turkey']=[sg('811204',1.05,2.55,350,6000),sg('811204',8.92,10.35,350,6000),filt(sg('684815',1.36,2.6,300,5000,fa=.015,fb=.25),0,2500,1)]
    B['woodduck']=[sg('392406',7.35,9.45,700,8000,fa=.05),sg('392406',15.15,17.25,900,8000,fa=.06,fb=.3)]
    return B

if 'bank' in WHAT:
    h=np.load(DL+'hr.npz'); ir=h['ir'].astype(float); src=np.stack([h[k] for k in h.files if k!='ir']).reshape(-1,3)
    F=np.fft.rfft(ir,1024,axis=1); avg=np.sqrt((np.abs(F)**2).mean((0,2))); f=np.fft.rfftfreq(1024,1/SR); inv=1/np.maximum(avg,avg.max()*.06); inv[f<150]=inv[np.argmin(abs(f-150))]; inv[f>15000]=inv[np.argmin(abs(f-15000))]
    k=9; inv=np.convolve(np.pad(inv,k//2,'edge'),np.ones(k)/k,'valid'); cep=np.fft.irfft(np.log(inv)); w=np.zeros(1024); w[0]=w[512]=1; w[1:512]=2; mp=np.exp(np.fft.rfft(cep*w)); IR=np.fft.irfft(F*mp[None,:,None],1024,axis=1)[:,:400]; IR/=np.sqrt((IR**2).sum(1).mean())
    i90=np.argmin(abs(src[:,0]-90)+abs(src[:,1])*3); E=(IR[i90]**2).sum(0); ccw=E[0]>E[1]
    def hrir(az,el): a=(-az)%360 if ccw else az%360; da=(src[:,0]-a+180)%360-180; return IR[np.argmin((da*np.cos(np.radians(el)))**2+(src[:,1]-el)**2)]
    old=json.load(open(DL+'bank_raw.json'))['sounds']; raw=np.memmap(DL+'bank_raw.bin','<i2','r')      # loudness is counted from the same old sounds as in sounds3.py
    def was(n):
        m=old[n]; r=[]
        for v in range(m['nv']): o=m['off']//2+v*len(m['els'])*m['naz']*m['n']*2; r.append(loud(raw[o:o+m['n']*2].reshape(-1,2)/32768.,32000))
        return float(np.mean(r))
    clips=[]; meta={}; TAIL={}
    def add(name,vs,naz,els,ref,db=0.,spread=1.2,band=(1000,8000)):
        want=was(ref)*10**(db/20); vs=[v/loud(v)*10**(rng.normal(0,spread)/20) for v in vs]; n=int(np.ceil(max(len(v) for v in vs)*SR2/SR))+260; o=[]
        for v in vs:
            for el in els:
                for a in range(naz):
                    az=a*360/naz; H=hrir(az,el); s=np.stack([fftconvolve(v,H[:,c]) for c in(0,1)],1); b=(1-np.cos(np.radians(az)))/2; s=s*(1-.35*b)+filt(s,0,4500,1)*.35*b; s=resample_poly(s,320,441,axis=0)[:n]; o.append(np.pad(s,((0,n-len(s)),(0,0))))
        o=np.array(o); L=np.mean([loud(o[j*len(els)*naz],SR2,band) for j in range(len(vs))]); o*=want/L; pk=np.percentile(np.abs(o).max((1,2)),90); g=min(.80/pk,16.); o=soft(o*g)
        meta[name]=dict(n=n,nv=len(vs),naz=naz,els=els,db=round(float(-20*np.log10(g)),2)); clips.append((name,(o*32767).astype('<i2'))); TAIL[name]=(vs[:6],o[::len(els)*naz][:6].copy(),meta[name]['db'])
        print(f'{name}: {len(vs)} x {n/SR2:.2f}s, stored gain {-meta[name]["db"]:+.1f} dB, level {20*np.log10(want):.1f} dB, peak {np.abs(o).max():.2f}')
    from rustle import cuts
    v=cuts(); print(len(v),'rustles'); v=[np.asarray(q)/loud(q) for q in v]; v=[v[k] for k in (0,1,2,3,4,5,6,8,9,11,12,13,14,15,16,18)]
    add('rustle',v,24,[-20],'dry',-1.0,1.8)
    def enc(sets):
        inp=bytearray()
        for name,o in sets:
            for c in o: inp+=struct.pack('<i',len(c))+c.tobytes()
        out=subprocess.run([ENC],input=bytes(inp),stdout=subprocess.PIPE,check=True).stdout; p=0
        for name,o in sets:
            r=[]
            for c in o: z,=struct.unpack_from('<i',out,p); r.append(out[p+4:p+4+z]); p+=4+z
            yield name,r
    def append(stem,sets,mt):
        """behind everything that was there before; put in place in one move, sounds first and then the list"""
        J=json.load(open(OUT+stem+'.json')); S={k:v for k,v in J['sounds'].items() if k not in MINE}; end=max(v['off']+v['nv']*len(v['els'])*v['naz']*v['sz'] for v in S.values()); base=open(OUT+stem+'.bin','rb').read()[:end]; assert len(base)==end; b=bytearray(base)
        for name,r in enc(sets): mt[name]['off']=len(b); mt[name]['sz']=len(r[0]); assert len({len(q) for q in r})==1; b+=b''.join(r); S[name]=mt[name]; print(f'  {stem}/{name} {sum(map(len,r))/1e6:.2f} MB')
        J['sounds']=S
        open(OUT+stem+'.bin.new','wb').write(b); json.dump(J,open(OUT+stem+'.json.new','w')); os.replace(OUT+stem+'.bin.new',OUT+stem+'.bin'); os.replace(OUT+stem+'.json.new',OUT+stem+'.json'); print(stem,end/1e6,'->',len(b)/1e6,'MB')
    append('bank',clips,meta)
    # what the woods give back, made just as in sounds3.py
    tr=np.random.default_rng(77); T3=.72; nt=int(T3*R3); t=np.arange(nt)/R3
    def band(x,lo,hi): return sosfilt(butter(2,[lo,hi],'bandpass',fs=R3,output='sos'),x)
    def late(): return sum(g*band(tr.standard_normal(nt),lo,hi)*np.exp(-6.9*t/rt) for lo,hi,rt,g in((250,700,.62,.55),(700,1600,.72,1.),(1600,3200,.52,.85),(3200,6000,.30,.45)))*np.minimum(t/.022,1)**.7
    def early():
        x=np.zeros((nt,2))
        for k in range(22):
            ti=.006+.13*tr.random()**1.4; i=int(ti*R3); itd=tr.integers(-9,10); g=np.exp(-ti/.055)*tr.uniform(.4,1)*tr.choice([-1,1]); w=np.array([1,.7,.3]) if tr.random()<.6 else np.array([.6,1,.6,.2]); il=tr.uniform(-.35,.35)
            for c in(0,1): j=i+(max(itd,0) if c else max(-itd,0)); x[j:j+len(w),c]+=w*g*(1+(il if c else -il))
        return x
    irs=[]
    for k in range(6): e=early(); l=np.stack([late(),late()],1); mid=late()[:,None]; l=.75*l+.5*mid; irs.append(e/np.sqrt((e**2).sum())*.62+l/np.sqrt((l**2).sum())*.78)
    tm={}; tc=[]
    for name in('rustle',):
        vs,ref,gdb=TAIL[name]; vs=vs[:4]; ref=ref[:4]; o=[]; na=8
        for v,rf in zip(vs,ref):
            m16=resample_poly(v,160,441); En=(rf.astype(float)**2).sum()/2/SR2*10**(gdb/10)
            for a in range(na): H=hrir(a*45,-10); dr=np.stack([resample_poly(fftconvolve(v,H[:,c]),160,441) for c in(0,1)],1); ir_=irs[tr.integers(6)]; y=np.stack([.8*fftconvolve(m16,ir_[:,c])[:nt+2000]+.75*fftconvolve(dr[:,c],ir_[:,c])[:nt+2000] for c in(0,1)],1); y=y/np.sqrt((y**2).sum()/2/R3)*np.sqrt(En); q=int(.12*R3); y[-q:]*=np.linspace(1,0,q)[:,None]**2; o.append(y)
        n=13520; o=np.array([np.pad(y[:n],((0,max(0,n-len(y))),(0,0))) for y in o]); o[:,-600:]*=np.linspace(1,0,600)[None,:,None]; g=min(.8/np.abs(o).max(),30.); o*=g; tm[name]=dict(n=n,nv=len(vs),naz=na,els=[0],db=round(float(-20*np.log10(g)),2)); tc.append((name,(o*32767).astype('<i2')))
    append('woods',tc,tm)

