# Rustles that stood out in the wind loop make good deer steps. Find them in the recording they came from, and take them out of the wind
import numpy as np, soundfile as sf, wave
from where import GAME,RAW,TMP
from scipy.signal import butter,sosfiltfilt,fftconvolve,resample_poly
SR=44100; N=lambda t:int(t*SR); hp=lambda x,f:sosfiltfilt(butter(2,f/(SR/2),'high',output='sos'),x,axis=0)
w=wave.open(TMP+'/snd_15/wind_leaf.wav'); X=np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,2)/32768; w.close()
s,sr=sf.read(RAW+'/snd/fs/750284.ogg',always_2d=True); g=np.gcd(sr,SR); s=resample_poly(s,SR//g,sr//g,axis=0) if sr!=SR else s; print('source',s.shape,sr,[round(float(np.sqrt((s[:,c]**2).mean())),4) for c in range(s.shape[1])])
S=hp(s[:,0],5000); E=np.sqrt(np.convolve(S**2,np.ones(N(.2)),'same')+1e-9); T=[1.1,2.02,2.5,3.1,3.9,5.2,5.83,7.1,7.5,8.2,11.55,12.93,13.9,14.2,15.2,17.1,19.05,19.5,20.3,20.6,22.1,24.7]; L=hp(X[:,0],5000); hits=[]
for t in T:
    q=L[N(t-.1):N(t+.1)]; c=np.abs(fftconvolve(S,q[::-1],'same'))/E; i=int(np.argmax(c)); z=(c[i]-c.mean())/c.std(); hits.append((t,round(i/SR,2),round(float(z),1)))
print(hits)
def cuts():
    out=[]; used=[]; x=hp(s[:,0],700)
    for t,at,z in hits:
        if z<14 or any(abs(at-u)<.22 for u in used): continue
        used.append(at); e=np.sqrt(np.convolve(x[N(at-.35):N(at+.35)]**2,np.ones(N(.03))/N(.03),'same')); c=at-.35+(np.argmax(e[N(.12):N(.58)])+N(.12))/SR; d=[.34,.42,.38,.46][len(out)%4]; q=x[max(0,N(c-d*.42)):N(c+d*.58)].copy(); u=np.linspace(0,1,len(q)); q*=np.sin(np.pi*u**.75)**1.3; out.append(q)
    return out
if __name__=='__main__':
    n=len(X)-8; R=X[:n,1]; Y=np.stack([np.roll(R,n//2),R],1); Y=np.vstack([Y,Y[:8]]); k=N(.05)
    j=n//2; # where the rolled half meets its own end the loop was already seamless
    w=wave.open(GAME+'/snd/wind_leaf.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(np.int16(np.clip(Y*np.sqrt((X**2).mean()/(Y**2).mean()),-.98,.98)*32767).tobytes()); w.close(); print('cuts',[round(len(q)/SR,2) for q in cuts()])
