# Sounds for 0.8, added behind the ones sounds3.py made: nothing that is already in bank.bin / woods.bin is touched.
# Recorded footsteps on a sandy path, pine needles, swamp water, briars, the climber, the paper map, dawn birds.
# Run:  python3 sounds4.py OUTDIR [bank] [own] [loops]      (OUTDIR must hold bank.* and woods.* to add to; running it again replaces only its own sounds)
import numpy as np, soundfile as sf, json, sys, subprocess, struct, os
from scipy.signal import butter,sosfiltfilt,sosfilt,resample_poly,fftconvolve,stft,istft,find_peaks
from scipy.ndimage import uniform_filter
from walk4 import walk,declick
from where import RAW,TMP,packer
SR=44100; SR2=32000; R3=16000; FS=RAW+'/snd/fs/'; DL=TMP+'/'; OUT=sys.argv[1].rstrip('/')+'/'; WHAT=sys.argv[2:] or ['bank','own','loops']; ENC=packer() if 'bank' in WHAT else ''
MINE=['bootsand','bootneedle','bootwater','brushing','needle','splash','cardinal','wren','turkey','woodduck']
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
    M=feet(); B=birds()
    add('bootsand',M['bootsand'],12,[-40],'dry',-4); add('bootneedle',M['bootneedle'],12,[-40],'dry',-10); add('bootwater',M['bootwater'],12,[-40],'dry',-2,1.5); add('brushing',M['brushing'],6,[-20],'dry',-3)
    add('needle',M['needle'],24,[-25],'dry',-8,2.0); add('splash',M['splash'],24,[-25],'dry',2,1.8)
    add('cardinal',B['cardinal'],8,[15],'crow',-3); add('wren',B['wren'],8,[10],'crow',-2); add('turkey',B['turkey'],8,[5],'crow',-3,0,band=(400,6000)); add('woodduck',B['woodduck'],8,[5],'crow',-3,0)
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
    for name in('needle','splash'):
        vs,ref,gdb=TAIL[name]; vs=vs[:4]; ref=ref[:4]; o=[]; na=8
        for v,rf in zip(vs,ref):
            m16=resample_poly(v,160,441); En=(rf.astype(float)**2).sum()/2/SR2*10**(gdb/10)
            for a in range(na): H=hrir(a*45,-10); dr=np.stack([resample_poly(fftconvolve(v,H[:,c]),160,441) for c in(0,1)],1); ir_=irs[tr.integers(6)]; y=np.stack([.8*fftconvolve(m16,ir_[:,c])[:nt+2000]+.75*fftconvolve(dr[:,c],ir_[:,c])[:nt+2000] for c in(0,1)],1); y=y/np.sqrt((y**2).sum()/2/R3)*np.sqrt(En); q=int(.12*R3); y[-q:]*=np.linspace(1,0,q)[:,None]**2; o.append(y)
        n=13520; o=np.array([np.pad(y[:n],((0,max(0,n-len(y))),(0,0))) for y in o]); o[:,-600:]*=np.linspace(1,0,600)[None,:,None]; g=min(.8/np.abs(o).max(),30.); o*=g; tm[name]=dict(n=n,nv=len(vs),naz=na,els=[0],db=round(float(-20*np.log10(g)),2)); tc.append((name,(o*32767).astype('<i2')))
    append('woods',tc,tm)

def save(n,x,p=None,sr=SR):
    if p: x=x*p/np.abs(x).max()
    sf.write(OUT+n+'.wav',np.clip(x,-.98,.98),sr,subtype='PCM_16'); print(n,'%.2fs peak %.2f'%(len(x)/sr,np.abs(x).max()))
if 'own' in WHAT:
    al=lambda a,T=.42,k=1.,hi=3200:filt(pitch(filt(rd('880238'),130)[N(a):N(a+T*k)],k),0,hi,1)      # aluminium, as in the ladder
    bark=filt(rd('663304')[N(.38):N(.62)],250,5200); claw=denoise(filt(rd('827322'),350,6000),over=1.3); cl=filt(rd('850705'),250,4500); tick=lambda i,a,T,lo=600,hi=7000:fade(filt(rd(i),lo,hi)[N(a):N(a+T)],.002,T*.5)
    cr=[('797993',.55,.75),('797992',.52,.8),('797994',.95,.8),('797993',.80,.6)]
    # one bite of the climber: weight comes off, the metal slides down the trunk, the teeth go in, and the platform takes you with a creak
    for k in range(4):
        T=[1.15,1.25,1.05,1.2][k]; i,a,L=cr[k]; c=fade(filt(pitch(rd(i),[.92,.85,1.,.78][k]),120,3200)[N(a):N(a+L-.12)],.05,.25); b=.30+.05*k%.12; sc=fade(pitch(claw,[.8,.7,.9,.75][k])[N([.95,1.4,.9,1.2][k]):][:N(.30)],.06,.08)
        save(f'climb_bite{k}',fade(mix(T,[(0,.10,nz(fade(cl[N(2+k):N(2.5+k)],.1,.25))),(.02,.16,nz(al([1.20,2.42,3.10,4.70][k],.3,.8,1800))),(.08,.34,nz(sc)),(b,.62,nz(fade(pitch(bark,[.62,.7,.56,.66][k]),.003,.16))),(b,.55,thud(.3,[86,94,80,90][k],.045)),(b+.004,.34,nz(fade(al([2.42,4.70,1.20,3.10][k],.40,.72,2600),.002,.25))),(b+.12,.5,nz(c)),(b+.36,.07,nz(tick('204045',[1.02,1.86,3.05,4.95][k],.12,600,4500)))]),.01,.15),.46)
    # strap: slide it snug, four clicks of the buckle, lean on it
    sl=lambda a,b_,g=250:fade(filt(rd('391946'),g,3600)[N(a):N(b_)],.05,.12)
    save('climb_set',fade(mix(1.95,[(0,.30,nz(sl(.05,.55))),(.42,.24,nz(sl(.62,1.1)))]+[(t,g,nz(tick('249159',a,.10,500,5500))) for t,g,a in((.72,.42,1.13),(.92,.46,1.74),(1.10,.44,2.37),(1.27,.52,2.86))]+[(1.42,.30,nz(fade(filt(rd('797992'),120,3000)[N(.85):N(1.28)],.06,.2))),(1.42,.35,thud(.3,84,.05)),(1.43,.18,nz(al(2.42,.4,.75,2200)))]),.01,.15),.42)
    # the climber going round the trunk: set it down, feed the cable round behind, pin it
    cab=fade(pitch(claw,.85)[N(3.2):N(4.1)],.15,.3); save('climb_attach',fade(mix(2.6,[(.0,.40,nz(al(3.10,.42,.85,2200))),(.0,.30,thud(.3,78,.05)),(.28,.16,nz(al(1.20,.35,1.,2600))),(.45,.20,nz(cab)),(.50,.12,nz(sl(1.18,1.85))),(.62,.13,nz(tick('204045',1.02,.2,500,5000))),(.93,.10,nz(tick('204045',4.12,.2,500,5000))),(1.30,.15,nz(tick('204045',5.52,.22,500,5000))),(1.62,.26,nz(al(4.70,.35,1.1,3000))),(1.92,.50,nz(tick('708408',.54,.16,500,6500))),(1.94,.12,thud(.2,150,.03)),(2.16,.16,nz(al(2.42,.35,.9,2400)))]),.01,.2),.42)
    # on your back: metal that touches metal through straps and a coat
    for k,(a,b_) in enumerate(((1.02,3.10),(1.86,1.20),(3.05,4.70))): save(f'clink{k}',fade(mix(.42,[(0,.7,nz(filt(tick('204045',a,.22,350,3500),0,1900,1))),(.05+.03*k,.45,nz(al(b_,.3,1.1,1500)))]),.004,.2),.20)
    # hauling the bow up: hand over hand on a cord, and it knocks the platform once
    for k in range(3): a=[(.05,.55),(.62,1.10),(1.18,1.85)]; p,q=a[k],a[(k+1)%3]; save(f'rope{k}',fade(mix(1.15,[(0,.6,nz(sl(*p,300))),(.50,.5,nz(sl(*q,300))),([.40,.78,.60][k],.34,thud(.2,[150,172,138][k],.022)),([.40,.78,.60][k],.12,nz(tick('708408',.54,.08,400,2500)))]),.02,.2),.30)
    save('paper0',declick(seg('541254',.15,1.75,180,9000,fa=.03,fb=.2)),.36); save('paper1',seg('447931',.05,1.36,180,9000,fa=.05,fb=.2),.36); save('paper2',seg('405452',2.62,4.85,220,9000,fa=.05,fb=.25),.36)
    save('compass_open',fade(mix(.42,[(0,.10,nz(tick('261385',8.29,.1,700,8000))),(.05,.8,nz(fade(filt(rd('261385'),500,9000)[N(8.708):N(8.95)],.002,.14)))]),.003,.12),.26)
if 'loops' in WHAT:
    LR=22050; dec=lambda x:resample_poly(x,1,2,axis=0)
    def loop(x,f=4.0,sr=LR): m=int(f*sr); w=np.linspace(0,1,m)[:,None]; y=x[:-m].copy(); y[:m]=y[:m]*np.sqrt(w)+x[-m:]*np.sqrt(1-w); return np.vstack([y,y[:8]])      # ears.gd stops 8 samples short
    def level(x,w=2.,k=.8):
        e=np.sqrt(sum(np.maximum(fftconvolve(x[:,c]**2,np.hanning(N(w))/np.hanning(N(w)).sum(),'same'),1e-14) for c in(0,1))/2); return x*((np.median(e)/np.maximum(e,np.median(e)*.15))**k)[:,None]
    def calmest(i,T,lo,hi,a=2):
        x=filt(rd(i,False),lo,hi); e=rms(x[:,0],N(.08))[::N(.05)]; L=int(T/.05); s=[(np.log(e[j:j+L]+1e-9).std()+.35*np.log(e[j:j+L].max()/np.median(e[j:j+L])),j) for j in range(int(a/.05),len(e)-L-20,10)]; j=min(s)[1]; print(f'  {i}: calm from {j*.05:.0f}s of {len(x)/SR:.0f}s, wobble {min(s)[0]:.2f}'); return x[j*N(.05):j*N(.05)+N(T)]
    def calm(d,q,k):      # hold back whatever sat near the microphone
        f,t_,Z=stft(d.T,SR,nperseg=1024); P=np.abs(Z); lim=np.percentile(P,q,axis=2)[:,:,None]*1.3; return istft(Z*np.minimum(1,(lim/np.maximum(P,1e-12))**k),SR,nperseg=1024)[1].T
    # before light: still air, and the last few crickets a long way off
    T=24; ck=level(filt(calm(calmest('857163',T,2600,6500),60,1.),0,4200,1)); a_=level(filt(calm(rd('574284',False,84,84+T),80,1.),130,2500)); n=min(len(ck),len(a_)); y=a_[:n]/a_.std()+ck[:n]/ck.std()*.36; y=dec(y); save('night',loop(y*.045/y.std()),sr=LR)
    # first light: birds all through the timber, none of them close
    T=30; d=filt(rd('683586',False,20,20+T),900,7000); d=np.stack([denoise(d[:,c],q=15,over=1.3) for c in(0,1)],1); d=calm(d,95,.7)      # and none of them sings right in your ear
    r=np.random.default_rng(3); nt=N(.9); tt=np.arange(nt)/SR; tail=np.stack([filt(r.standard_normal(nt),700,4500,1)*np.exp(-tt/.16) for _ in(0,1)],1); tail/=np.sqrt((tail**2).sum(0)); wet=np.stack([fftconvolve(d[:,c],tail[:,c])[:len(d)] for c in(0,1)],1); d=filt(d*.6+wet*.55,0,3800,1); d=level(d,3.,.5); a2=level(filt(rd('574284',False,84,84+T),120,2500)); n=min(len(d),len(a2)); y=d[:n]/d.std()+a2[:n]/a2.std()*.35; y=dec(y); save('dawn',loop(np.clip(y*.045/y.std(),-.6,.6)),sr=LR)
