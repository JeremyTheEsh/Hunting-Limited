# even.py : background loops play straight into both ears, so nothing in them may sit on one side or stand out as an event
import numpy as np, wave, sys
from where import GAME,TMP
from scipy.signal import stft,istft
from scipy.ndimage import median_filter,gaussian_filter1d
S=GAME+'/snd/'; O=TMP+'/sndold/'
def rd(p):
    w=wave.open(p); sr=w.getframerate(); return np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,w.getnchannels()).astype('f4')/32768,sr
def even(n,room,both):
    x,sr=rd(O+n+'.wav'); L=len(x); pad=sr*2; y=np.concatenate([x[-pad:],x,x[:pad]]); nf=1024 if sr>30000 else 512
    f,t,Z=stft(y.T,sr,nperseg=nf,noverlap=nf*3//4); P=np.abs(Z)**2; G=np.ones(P.shape,'f4'); ed=[60,250,500,1000,1800,3000,4500,7000,11000,20000]
    for a,b in zip(ed,ed[1:]):
        k=(f>=a)&(f<b)
        if not k.any(): continue
        e=10*np.log10(P[:,k].mean(1)+1e-14); slow=np.stack([gaussian_filter1d(median_filter(q,int(1.6/(t[1]-t[0]))),40) for q in e])      # what the wind itself is doing
        m=slow.mean(0) if both else None
        base=m[None]+0*slow if both else slow+(slow.mean()-slow.mean(1,keepdims=True))
        ov=e-base; g=np.where(ov>room,room+(ov-room)*.10-ov,0)+0.; 
        if both: g=g-np.where(ov<=room,(slow-m)*.9,0)
        G[:,k]=10**(gaussian_filter1d(g,1.2,axis=1)/20)[:,None]
    _,z=istft(Z*G,sr,nperseg=nf,noverlap=nf*3//4); z=z.T[pad:pad+L]; z*=np.sqrt((x**2).mean()/(z**2).mean()); z*=min(1,.98/np.abs(z).max())
    # join the ends again
    c=int(sr*.05); r=np.linspace(0,1,c)[:,None]; j=(z[0]+z[-1])/2; z[:c]+= (j-z[0])*(1-r); z[-c:]+=(j-z[-1])*r
    w=wave.open(S+n+'.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes(np.int16(z*32767).tobytes()); w.close()
for n,r,b in(('air',2,1),('wind_low',2.5,1),('wind_leaf',2.5,1),('night',2.5,1),('rain',5,1)): even(n,r,b)
