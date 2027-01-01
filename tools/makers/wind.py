# The wind in the leaves as the game has it now: half a minute of a real autumn wood (Freesound 209339) with its gusts held back and both ears
# kept equally loud. Run it last: sounds3.py, even.py, even2.py and rustle.py all write older versions of the same file
import numpy as np, soundfile as sf, wave
from scipy.signal import butter,sosfiltfilt,resample_poly
from scipy.ndimage import gaussian_filter1d
from where import GAME,RAW
SR=44100; N=lambda t:int(t*SR); H=441
def rd(i): x,sr=sf.read(f'{RAW}/snd/fs/{i}.ogg',always_2d=True); g=np.gcd(sr,SR); return resample_poly(x,SR//g,sr//g,axis=0) if sr!=SR else x
def loop(x,f=3.): m=N(f); w=np.linspace(0,1,m)[:,None]; y=x[:-m].copy(); y[:m]=y[:m]*np.sqrt(w)+x[-m:]*np.sqrt(1-w); return np.vstack([y,y[:8]])      # ears.gd stops 8 samples short
def env(p,w): n=len(p)//H; e=p[:n*H].reshape(n,H,-1).mean(1); e=gaussian_filter1d(e,w/2.5*SR/H,axis=0); t=(np.arange(n)+.5)*H; return np.sqrt(np.stack([np.interp(np.arange(len(p)),t,e[:,c]) for c in range(e.shape[1])],1)+1e-12)
def calm(x,k,w=1.5): e=env((x**2).mean(1)[:,None],w); return x*(np.median(e)/e)**k
def ears(x,w=.8): e=env(x**2,w); return x*(np.sqrt(e[:,:1]*e[:,1:])/e)
x=rd('209339')[N(42):N(42+34)]; x=sosfiltfilt(butter(3,170/(SR/2),'high',output='sos'),x,axis=0); y=loop(ears(calm(x,.3))); y=(y*.05/y.std()).astype('f4'); y=y*.1/y.std()
w=wave.open(GAME+'/snd/wind_leaf.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(np.int16(np.clip(y,-.98,.98)*32767).tobytes()); w.close(); print('wind_leaf %.1fs peak %.2f'%(len(y)/SR,np.abs(y).max()))
