# even2.py : even.py matched the ears on average. This matches them moment by moment, band by band, so no swell of rustle ever sits in one ear
import numpy as np, wave
from where import GAME,TMP
from scipy.signal import stft,istft
from scipy.ndimage import gaussian_filter1d
S=GAME+'/snd/'
def go(n,ms):
    w=wave.open(S+n+'.wav'); sr=w.getframerate(); x=np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,2).astype('f4')/32768; w.close(); L=len(x); pad=sr*2; y=np.concatenate([x[-pad:],x,x[:pad]]); nf=1024 if sr>30000 else 512; hop=nf//4
    f,t,Z=stft(y.T,sr,nperseg=nf,noverlap=nf-hop); P=np.abs(Z)**2; G=np.ones(P.shape,'f4'); sg=ms/1000/(hop/sr)
    for a,b in zip(E:=[60,300,600,1200,2400,3500,5500,8000,12000,23000],E[1:]):
        k=(f>=a)&(f<b)
        if not k.any(): continue
        e=gaussian_filter1d(P[:,k].mean(1),sg,axis=1)+1e-14; m=np.sqrt(e[0]*e[1]); G[:,k]=np.clip(np.sqrt(m[None]/e),.3,3)[:,None]
    _,z=istft(Z*G,sr,nperseg=nf,noverlap=nf-hop); z=z.T[pad:pad+L]; z*=np.sqrt((x**2).mean()/(z**2).mean()); c=int(sr*.05); r=np.linspace(0,1,c)[:,None]; j=(z[0]+z[-1])/2; z[:c]+=(j-z[0])*(1-r); z[-c:]+=(j-z[-1])*r
    z*=min(1,.98/np.abs(z).max()); w=wave.open(S+n+'.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes(np.int16(z*32767).tobytes()); w.close()
import os,shutil
os.makedirs(TMP+'/snd_15',exist_ok=True)
for n,ms in(('wind_leaf',70),('wind_low',70),('air',70),('rain',45),('night',70)):
    if not os.path.exists(TMP+f'/snd_15/{n}.wav'): shutil.copy(S+n+'.wav',TMP+'/snd_15/')
    shutil.copy(TMP+f'/snd_15/{n}.wav',S+n+'.wav')
    for _ in range(2): go(n,ms)
