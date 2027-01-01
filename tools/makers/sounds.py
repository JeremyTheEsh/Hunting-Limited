import numpy as np, soundfile as sf, json
from scipy.signal import butter,sosfilt,resample_poly,fftconvolve,lfilter
from where import GAME,RAW,TMP
rng=np.random.default_rng(7)
SR=44100; OUT=GAME+'/snd/'
def bp(x,lo,hi,o=2):
    if lo<=0: s=butter(o,hi/(SR/2),'low',output='sos')
    elif hi>=SR/2: s=butter(o,lo/(SR/2),'high',output='sos')
    else: s=butter(o,[lo/(SR/2),hi/(SR/2)],'band',output='sos')
    return sosfilt(s,x)
def N(t): return int(t*SR)
def env(n,a,d):
    t=np.arange(n)/SR; return np.minimum(t/a,1)*np.exp(-np.maximum(t-a,0)/d)
def norm(x,p=.9): return x*p/(np.abs(x).max()+1e-9)
rec,_=sf.read(RAW+'/esc/4-117630-A-25.wav')
rec=bp(rec,180,20000)
# loudest regions of the real woodland footsteps
e=np.sqrt(np.convolve(rec**2,np.ones(882)/882,'same')); hot=np.where(e>np.percentile(e,72))[0]; hot=hot[hot<len(rec)-N(.2)]
def crackle(T,density,lo=1500,hi=9000,shape=None):
    """dry leaves: a swarm of tiny snaps, each ringing for a millisecond or two"""
    n=N(T); y=np.zeros(n+2000)
    k=rng.poisson(density*T)
    for _ in range(k):
        t=rng.random()
        if shape is not None and rng.random()>np.interp(t,shape[0],shape[1]): continue
        f=np.exp(rng.uniform(np.log(lo),np.log(hi))); d=rng.uniform(.0004,.0030)
        m=N(d*6); tt=np.arange(m)/SR
        g=np.exp(-tt/d)*np.sin(2*np.pi*f*tt+rng.uniform(0,6.28))*rng.pareto(2.2)
        i=int(t*n); y[i:i+m]+=g[:len(y)-i]
    return y[:n]
def grain(T):
    i=rng.choice(hot); g=rec[i:i+N(T)].copy(); g*=np.hanning(len(g)); return norm(g,1)
def step_dry(T=.38,heavy=1.):
    n=N(T); y=np.zeros(n)
    # toe pushes in, weight comes down, leaves settle
    y+=norm(crackle(T,900,shape=([0,.06,.2,.45,1],[.1,1,.5,.18,.02])))*.75
    for _ in range(4):
        g=grain(rng.uniform(.05,.13)); i=int(rng.uniform(0,.13)*SR); y[i:i+len(g)]+=g*rng.uniform(.25,.6)
    sw=bp(rng.standard_normal(n),900,5200)*env(n,.03,.07); y+=norm(sw)*.28
    th=bp(rng.standard_normal(n),50,170)*env(n,.012,.035); y+=norm(th)*.35*heavy
    y[-N(.05):]*=np.linspace(1,0,N(.05)); return norm(y,rng.uniform(.6,.9))
def step_wet(T=.30):
    n=N(T); y=norm(bp(rng.standard_normal(n),200,1400)*env(n,.025,.05))*.5
    y+=norm(bp(rng.standard_normal(n),45,150)*env(n,.012,.04))*.6
    y+=norm(crackle(T,60,900,3500,([0,.1,.4,1],[.2,1,.2,0])))*.2
    y[-N(.05):]*=np.linspace(1,0,N(.05)); return norm(y,rng.uniform(.6,.85))
def step_grass(T=.25):
    n=N(T); y=norm(bp(rng.standard_normal(n),1800,7000)*env(n,.035,.045))*.5
    y+=norm(bp(rng.standard_normal(n),50,160)*env(n,.012,.03))*.4
    y[-N(.05):]*=np.linspace(1,0,N(.05)); return norm(y,rng.uniform(.5,.75))
def twig(T=.5):
    n=N(T); y=norm(crackle(T,300,1200,6000,([0,.2,.5,1],[.2,.8,.4,.05])))*.35
    y+=norm(bp(rng.standard_normal(n),1500,7000)*np.hanning(n))*.22
    if rng.random()<.6:
        i=N(rng.uniform(.03,.25)); m=N(.05); t=np.arange(m)/SR; f=rng.uniform(900,2200)
        s=(np.sin(2*np.pi*f*t)*.6+rng.standard_normal(m)*.6)*np.exp(-t/.006); y[i:i+m]+=s*.9
    y[-N(.06):]*=np.linspace(1,0,N(.06)); return norm(y,.8)
def hop(T=.30):
    # the same leaves as a deer step, just less weight on them. Only the rhythm gives a squirrel away
    n=N(T); y=step_dry(.38,.55)[:n]; y[-N(.06):]*=np.linspace(1,0,N(.06)); return norm(y,rng.uniform(.6,.9))
def hop_wet(T=.24):
    n=N(T); y=step_wet(.30)[:n]; y[-N(.05):]*=np.linspace(1,0,N(.05)); return norm(y,rng.uniform(.55,.8))
def voice(T,f0,forms,rough=.1,noise=.05,a=.02,r=.06,pulse=.25):
    """glottal pulse train through resonances. f0 & forms may be curves"""
    n=N(T); f=np.interp(np.linspace(0,1,n),np.linspace(0,1,len(f0)),f0)*(1+rough*bp(rng.standard_normal(n),0,60)*8)
    ph=np.cumsum(f)/SR; sawp=ph%1; x=np.where(sawp<pulse,np.sin(np.pi*sawp/pulse)**2,0); x=np.diff(x,prepend=0)*20
    x+=rng.standard_normal(n)*noise
    y=np.zeros(n)
    for (c0,c1,bw,g) in forms:
        # split into blocks for moving formants
        B=256; out=np.zeros(n); z=np.zeros(2)
        for i in range(0,n,B):
            c=c0+(c1-c0)*i/n; R=np.exp(-np.pi*bw/SR); th=2*np.pi*c/SR
            out[i:i+B],z=lfilter([1-R],[1,-2*R*np.cos(th),R*R],x[i:i+B],zi=z)
        y+=norm(out)*g
    t=np.arange(n)/SR; y*=np.minimum(t/a,1)*np.minimum((T-t)/r,1).clip(0); return norm(y)
def grunt(T=.55): return voice(T,[62,74,70,58],[(260,240,90,1),(620,560,130,.6),(1300,1200,220,.25),(2300,2200,300,.1)],rough=.22,noise=.12,a=.04,r=.12,pulse=.18)
def mert(): return voice(.34,[165,215,205,170],[(330,620,80,1),(1150,1550,120,.7),(2400,2500,200,.35),(3400,3400,280,.12)],rough=.02,noise=.05,a=.03,r=.045,pulse=.35)
def blow(T=.8):
    n=N(T); t=np.arange(n)/SR; x=rng.standard_normal(n)
    y=norm(bp(x,900,3600))*.8+norm(bp(x,3000,9000))*.35
    y*=np.minimum(t/.012,1)*(np.exp(-t/.16)+.25*np.exp(-t/.4)); y*=1+.35*np.sin(2*np.pi*38*t)*np.exp(-t/.2)
    y[-N(.1):]*=np.linspace(1,0,N(.1)); return norm(y)
def stomp(T=.3):
    n=N(T); y=norm(bp(rng.standard_normal(n),45,190)*env(n,.004,.045))+norm(crackle(T,500,shape=([0,.05,.3,1],[1,1,.2,0])))*.35
    return norm(y)
def crash(T=1.4):
    n=N(T); y=np.zeros(n)
    for k in range(9):
        s=step_dry(.38,1.6) if k%2 else twig(.4); i=int(rng.uniform(0,.95)*(n-len(s))); y[i:i+len(s)]+=s*rng.uniform(.4,1)
    i=N(.35); m=N(.4); y[i:i+m]+=norm(bp(rng.standard_normal(m),40,120)*env(m,.01,.09))*1.2
    return norm(y)
def bound(T=.38):
    y=step_dry(T,2.2); n=len(y); y+=norm(bp(rng.standard_normal(n),40,130)*env(n,.006,.05))*.6; return norm(y)
def hitwood(T=.4):
    n=N(T); t=np.arange(n)/SR; return norm((np.sin(2*np.pi*310*t)*.6+np.sin(2*np.pi*740*t)*.3+rng.standard_normal(n)*.4*np.exp(-t/.004))*np.exp(-t/.035)+.12*np.sin(2*np.pi*64*t)*np.exp(-t/.12))
def hitdirt(T=.4):
    n=N(T); return norm(norm(bp(rng.standard_normal(n),80,500)*env(n,.002,.03))+norm(crackle(T,500,shape=([0,.1,.3,1],[1,.6,.1,0])))*.4)
def hitbody(T=.4):
    n=N(T); return norm(norm(bp(rng.standard_normal(n),70,420)*env(n,.002,.035))+norm(bp(rng.standard_normal(n),900,2600)*env(n,.001,.008))*.5)
def crow(f,a,b):
    x,_=sf.read(RAW+f'/esc/{f}.wav'); y=bp(x[N(a):N(b)],350,9000); y[:300]*=np.linspace(0,1,300); y[-3000:]*=np.linspace(1,0,3000); return norm(y)
def chick():
    y=np.zeros(N(1.3))
    def ton(t0,T,f0,f1,am=0,noise=0):
        n=N(T); t=np.arange(n)/SR; f=np.linspace(f0,f1,n); s=np.sin(2*np.pi*np.cumsum(f)/SR)
        if am: s*=.5+.5*np.sign(np.sin(2*np.pi*am*t))*.8; s+=.5*np.sin(2*np.pi*np.cumsum(f*1.17)/SR)
        s*=np.hanning(n)**.5; i=N(t0); y[i:i+n]+=s
    ton(0,.05,7800,6300);ton(.07,.05,7400,5600)
    for k in range(rng.integers(2,5)): ton(.17+k*.19,.14,3900,3700,am=420)
    return norm(y)*.8
# --- binaural bank -----------------------------------------------------
h=np.load(TMP+'/hr.npz'); ir=h['ir'].astype(float); src=np.stack([h[k] for k in h.files if k!='ir']).reshape(-1,3)
F=np.fft.rfft(ir,1024,axis=1); avg=np.sqrt((np.abs(F)**2).mean((0,2)))
f=np.fft.rfftfreq(1024,1/SR); inv=1/np.maximum(avg,avg.max()*.06); inv[f<150]=inv[np.argmin(abs(f-150))]; inv[f>15000]=inv[np.argmin(abs(f-15000))]
k=9; inv=np.convolve(np.pad(inv,k//2,'edge'),np.ones(k)/k,'valid')
cep=np.fft.irfft(np.log(inv)); w=np.zeros(1024); w[0]=w[512]=1; w[1:512]=2; mp=np.exp(np.fft.rfft(cep*w))
IR=np.fft.irfft(F*mp[None,:,None],1024,axis=1)[:,:400]
IR/=np.sqrt((IR**2).sum(1).mean())
# which way does azimuth run?
i90=np.argmin(abs(src[:,0]-90)+abs(src[:,1])*3); E=(IR[i90]**2).sum(0); ccw=E[0]>E[1]; print('az 90 energy L,R',E,'ccw' if ccw else 'cw')
def hrir(az_cw,el):
    a=(-az_cw)%360 if ccw else az_cw%360
    da=(src[:,0]-a+180)%360-180
    return IR[np.argmin((da*np.cos(np.radians(el)))**2+(src[:,1]-el)**2)]
SR2=32000; bank=bytearray(); meta={}
def add(name,vs,naz,els,gain=1.):
    n=int(np.ceil(max(len(v) for v in vs)*SR2/SR))+300
    meta[name]=dict(off=len(bank),n=n,nv=len(vs),naz=naz,els=els)
    pk=0; o=[]
    for v in vs:
        for el in els:
            for a in range(naz):
                az=a*360/naz; H=hrir(az,el); s=np.stack([fftconvolve(v,H[:,c]) for c in(0,1)],1)
                b=(1-np.cos(np.radians(az)))/2   # behind: slightly duller, the way an outer ear shades it
                lo=np.stack([bp(s[:,c],0,4500,1) for c in(0,1)],1); s=s*(1-.35*b)+lo*.35*b
                s=resample_poly(s,320,441,axis=0)[:n]; s=np.pad(s,((0,n-len(s)),(0,0))); o.append(s)
    o=np.array(o); o*=gain*.85/np.abs(o).max(); bank.extend((o*32767).astype('<i2').tobytes()); print(name,o.shape,len(bank)//1000000,'MB')
E2=[-40,-10]
add('dry',[step_dry() for _ in range(14)],24,E2); add('wet',[step_wet() for _ in range(8)],24,E2); add('grass',[step_grass() for _ in range(6)],24,E2)
add('bound',[bound() for _ in range(6)],24,[-20]); add('twig',[twig() for _ in range(6)],24,[-20]); add('hop',[hop() for _ in range(12)],24,[-20]); add('hopwet',[hop_wet() for _ in range(6)],24,[-20])
add('grunt',[grunt(),grunt(.42)],24,[-20]); add('blow',[blow(),blow()],24,[-10]); add('stomp',[stomp(),stomp()],24,[-20]); add('crash',[crash()],24,[-10])
add('wood',[hitwood()],24,[0]); add('dirt',[hitdirt()],24,[-20]); add('body',[hitbody()],24,[-20])
add('crow',[crow('1-56233-A-9',0,1.55),crow('4-188287-A-9',0,1.4),crow('1-56233-A-9',1.3,2.5)],16,[20]); add('chick',[chick(),chick()],16,[10])
open(OUT+'bank.bin','wb').write(bank); json.dump(dict(sr=SR2,sounds=meta),open(OUT+'bank.json','w'))
# --- player's own sounds (stereo, not positioned) ----------------------
def st(x,w=.0): 
    d=int(w*SR); return np.stack([x,np.roll(x,d)],1)
def save(n,x): sf.write(OUT+n+'.wav',x if x.ndim>1 else st(x),SR,subtype='PCM_16')
save('mert',mert()*.9); save('call',grunt(.75)*.9)
n=N(1.2); save('draw',norm(bp(rng.standard_normal(n),250,1800)*np.hanning(n)*(1+.5*np.sin(np.arange(n)/SR*2*np.pi*23)))*.35)
n=N(.8); save('letdown',norm(bp(rng.standard_normal(n),250,1500)*np.hanning(n))*.3)
n=N(.45); t=np.arange(n)/SR
save('shot',norm(np.sin(2*np.pi*(150*np.exp(-t/.05)+70)*t)*np.exp(-t/.06)+bp(rng.standard_normal(n),700,5000)*np.exp(-t/.012)*1.3+.35*np.sin(2*np.pi*410*t)*np.exp(-t/.05))*.8)
n=N(.12); t=np.arange(n)/SR; save('nock',norm((np.sin(2*np.pi*2600*t)+rng.standard_normal(n)*.5)*np.exp(-t/.007))*.4)
for i in range(3):
    n=N(.5); save(f'cloth{i}',norm(bp(rng.standard_normal(n),700,4200)*np.hanning(n)*(1+.7*bp(rng.standard_normal(n),0,18)*20))*.3)
for i in range(2):
    T=.6; f0=[210,260,235,300][i:i+3]; save(f'creak{i}',voice(T,f0,[(700,900,90,1),(1700,1900,160,.6),(3000,3100,250,.3)],rough=.25,noise=.02,a=.05,r=.2,pulse=.1)*.3)
# loops: wind. brown-ish roar, leaf hiss with slow flutter
def loop(x,f=2.0):
    m=N(f); w=np.linspace(0,1,m)[:,None]; y=x[:-m].copy(); y[:m]=y[:m]*np.sqrt(w)+x[-m:]*np.sqrt(1-w); return y
L=N(26)
def nz(lo,hi): return np.stack([bp(rng.standard_normal(L),lo,hi,1) for _ in(0,1)],1)
def slow(hz,depth): 
    s=np.stack([bp(rng.standard_normal(L),0,hz,1) for _ in(0,1)],1); s/=s.std(0); return np.exp(depth*s)
def nrm(x,r): return np.clip(x*r/x.std(),-.98,.98)
save('wind_low',loop(nrm(nz(60,420)*slow(.6,.35),.12)))
lf=nz(1800,7500)*slow(1.2,.5)+nz(3000,9500)*slow(6,.55)*.7
save('wind_leaf',loop(nrm(lf,.10)))
save('air',loop(nrm(nz(150,2500)*slow(.3,.2)+nz(80,300)*.8,.05)))
