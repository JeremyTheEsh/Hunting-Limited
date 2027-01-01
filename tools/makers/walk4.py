# Recorded footsteps on a sandy path, cut into single steps. Used by sounds4.py; run alone it draws a sheet of what it picked.
import numpy as np, soundfile as sf, os, sys
from scipy.signal import butter,sosfiltfilt,stft,istft,find_peaks
from scipy.ndimage import uniform_filter
from where import RAW,TMP
SR=44100; WAV=RAW+'/snd/walk_recording.wav'; N=lambda t:int(t*SR)
SKIP=[(0,2.2),(40.5,43.2),(125,126.3),(187.5,190),(192.5,194),(229,232)]      # the recorder being handled, a tone, things that are not walking
def bp(x,a,b): return sosfiltfilt(butter(2,[a/(SR/2),b/(SR/2)],'band',output='sos'),x)
def rms(x,w): c=np.cumsum(np.concatenate([[0.],x**2])); i=np.arange(len(x)); a=np.clip(i-w//2,0,len(x)); b=np.clip(i-w//2+w,0,len(x)); return np.sqrt(np.maximum(c[b]-c[a],0)/w)
def clean(x):
    """gentle: highpass, then turn down what is there all the time by at most 14 dB, with the gain smoothed so it never warbles"""
    x=sosfiltfilt(butter(3,135/(SR/2),'high',output='sos'),x); nf=1024; f,t,Z=stft(x,SR,nperseg=nf,noverlap=nf*3//4); P=uniform_filter(np.abs(Z)**2,(5,3)); h=int(4*SR/(nf//4)); G=np.zeros_like(P)
    for a in range(0,P.shape[1],h//4):
        w=P[:,max(0,a-h):a+h]; n=np.percentile(w,18,axis=1)[:,None]*1.5; s=slice(a,a+h//4); G[:,s]=np.clip(1-1.5*n/np.maximum(P[:,s],1e-16),.04,1)**.5
    G=uniform_filter(G,(5,3)); y=istft(Z*G,SR,nperseg=nf,noverlap=nf*3//4)[1]; return np.pad(y,(0,max(0,len(x)-len(y))))[:len(x)]
def declick(x):
    """grit and twigs spit now and then; keep the spit, take the needle off it"""
    a=rms(x,N(.0025)); b=rms(x,N(.05)); return x*np.minimum(1,2.1*b/np.maximum(a,1e-7))
def walk(want=22,info=False):
    if not os.path.exists(WAV): sys.exit(f'The footstep recording is private and is not published ({WAV} is missing). Nothing is lost: the finished steps are already in snd/bank.bin. The parts of sounds4.py called own and loops work without it.')
    raw,_=sf.read(WAV); x=declick(clean(raw)); h=N(.005); e=20*np.log10(rms(bp(x,700,7000),N(.03))[::h]+1e-7); p,_=find_peaks(e,distance=int(.42/.005),prominence=7); c=[]
    lo=20*np.log10(rms(bp(raw,30,130),N(.05))[::h]+1e-7); hi=20*np.log10(rms(bp(x,7000,15000),N(.05))[::h]+1e-7); mid=20*np.log10(rms(bp(x,300,4500),N(.05))[::h]+1e-7)
    for k in p:
        T=k*.005
        if any(a<T<b for a,b in SKIP) or k<60 or k>len(e)-120: continue
        s=k      # heel lands: walk back to where this step begins
        while k-s<.17/.005 and e[s]>e[k]-21: s-=1
        t=k
        while t-s<.46/.005 and (e[t:t+7].max()>e[k]-19): t+=1
        if (t-s)*.005<.15: continue
        y=x[s*h-N(.012):min(t*h+N(.05),s*h+N(.42))]; b=bp(y,700,7000); crest=20*np.log10(np.abs(b).max()/rms(b,N(.06)).max()); env=rms(b,N(.02)); fill=(env>env.max()*.12).mean()
        edge=e[k]-max(e[max(s-2,0)],e[t+2]); thump=lo[k-8:k+8].max()-e[k]; swish=hi[k]-mid[k]
        pos=np.argmax(env)/len(env); score=min(edge,22)*1.0-max(0,crest-13)*1.6-max(0,thump-8)*.6-max(0,swish+9)*1.2-max(0,pos-.5)*40+min(e[k]+46,14)*.9+fill*4
        c.append((score,T,y,dict(edge=edge,crest=crest,thump=thump,swish=swish,lev=e[k],n=len(y)/SR)))
    c.sort(key=lambda q:-q[0]); got=c[:want]; o=[]
    for s,T,y,i in got:
        y=y.copy(); m=min(N(.09),len(y)//3); y[:N(.008)]*=np.linspace(0,1,N(.008))**2; y[-m:]*=np.cos(np.linspace(0,np.pi/2,m))**2; o.append(y)
    print(f'  walk: {len(p)} steps heard, {len(c)} usable, kept {len(o)}, {np.mean([len(q) for q in o])/SR:.2f}s'); return (o,got) if info else o
if __name__=='__main__':
    import cv2
    from scipy.signal import spectrogram
    o,g=walk(30,True); rows=[]
    for j in range(0,30,10):
        r=[]
        for (s,T,y,i),v in zip(g[j:j+10],o[j:j+10]):
            v=np.pad(v,(0,max(0,N(.5)-len(v))))[:N(.5)]; q,t,S=spectrogram(v,SR,nperseg=512,noverlap=400); d=10*np.log10(S[q<12000]+1e-14); d=np.clip((d-d.max()+55)/55,0,1); im=cv2.applyColorMap(cv2.resize(np.uint8(d[::-1]*255),(176,200)),cv2.COLORMAP_INFERNO); w=np.zeros((60,176,3),np.uint8); u=(v/np.abs(v).max()*28+30)[np.linspace(0,len(v)-1,1760).astype(int)].astype(int)
            for a in range(1760): w[u[a],a//10]=(200,220,200)
            cv2.putText(im,f'{T:.1f}s {s:.0f}',(3,14),0,.45,(255,255,255),1); r.append(np.pad(np.vstack([im,w]),((0,6),(0,4),(0,0))))
            print(f'{T:6.2f} {s:5.1f}',{k:round(float(a),1) for k,a in i.items()})
        rows.append(np.hstack(r))
    cv2.imwrite(TMP+'/walk.png',np.vstack(rows))
