import numpy as np, cv2
from scipy.ndimage import gaussian_filter as G
from where import GAME,TMP
R=np.random.default_rng(5); T=GAME+'/tex/'
def noise(n,s,sd): r=np.random.default_rng(sd); a=G(r.normal(size=(n,n)),s,mode='wrap'); return (a-a.mean())/a.std()
S=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
def nrm(h,k): gx=cv2.Sobel(h.astype('f4'),cv2.CV_32F,1,0)/8*k; gy=cv2.Sobel(h.astype('f4'),cv2.CV_32F,0,1)/8*k; n=np.dstack([-gx,gy,np.ones_like(gx)]); return n/np.linalg.norm(n,axis=2,keepdims=True)
def save(n,rgb,a,h=None,k=1):
    cv2.imwrite(T+n+'.png',np.uint8(np.dstack([rgb[...,::-1].clip(0,1),a.clip(0,1)])*255))
    if h is not None: q=nrm(h,k); cv2.imwrite(T+n+'_n.png',np.uint8((np.dstack([q[...,::-1]*.5+.5,a.clip(0,1)])).clip(0,1)*255))
N=512; y,x=np.mgrid[0:N,0:N]/N*2-1
mud=cv2.resize(cv2.imread(T+'mud.png')[...,:3],(N,N))[...,::-1]/255.
# a scrape: leaves pawed away behind it, wet dark soil, hoof drags along it
r=np.hypot(x/.62,y/.80)+.10*noise(N,22,1)+.05*noise(N,6,2); a=S(1.02,.84,r)
drag=noise(N,1.0,3); drag=G(np.random.default_rng(4).normal(size=(N,N)),(26,2.0)); drag/=drag.std(); h=drag*.35+noise(N,3,5)*.35-1.2*S(1.0,.4,r)
c=mud.mean(2,keepdims=True)*np.array([3.0,2.35,1.72])*(1+.05*drag+.16*noise(N,2,6)+.30*S(.72,.95,r)*(y>0))[...,None]; save('sign_scrape',c,a,h,2.6)
# a rub: bark gone, pale wood, frayed strips at top and bottom
fib=G(np.random.default_rng(7).normal(size=(N,N)),(40,.8)); fib/=fib.std(); fine=G(np.random.default_rng(8).normal(size=(N,N)),(9,.7)); fine/=fine.std()
edge=np.abs(y)+.10*fib+.04*fine; a=S(.86,.70,edge)*S(.98,.80,np.abs(x)+.10*noise(N,14,9)); wood=np.array([.98,.76,.48])*(1+.09*fib+.08*fine)[...,None]; orange=S(.35,.8,np.abs(y)+.08*fib); wood=wood*(1-.5*orange[...,None])+np.array([.56,.33,.17])*.5*orange[...,None]*(1+.1*fine)[...,None]
save('sign_rub',wood,a,fib*.5+fine*.4,5)
# hoof prints: a walking line, hind foot nearly in the front's track
M=1024; Y,X=np.mgrid[0:M,0:M//4]/(M/2.); X-=.25; hh=np.zeros_like(X); al=np.zeros_like(X)
for i in range(4):
    cy=.25+i*.5; cx=(.085 if i%2 else -.085); an=.12*(1 if i%2 else -1)
    for ox,oy,s in((0,0,1.),(.012*(-1)**i,.055,.92)):
        u=((X-cx-ox)*np.cos(an)+(Y-cy-oy)*np.sin(an))/.60; v=(-(X-cx-ox)*np.sin(an)+(Y-cy-oy)*np.cos(an))/.60
        for sd in(-1,1):
            uu=(u-sd*(.0150+.0035*(v/.06))*s)/(.0145*s*np.sqrt(np.clip(1-((v+.0)/(.062*s))**2,1e-4,1))*(1+.35*v/.06)+1e-4); d=S(1.15,.75,np.abs(uu))*(np.abs(v)<.062*s); hh=np.minimum(hh,-d); al=np.maximum(al,d)
rim=G(al,5)*(1-al); hh=hh+rim*.9; al=np.maximum(al*.88,rim*.9); c=np.ones(X.shape+(3,))*np.array([.085,.066,.05])*(1+2.6*np.clip(rim*2.2,0,1)[...,None]); save('sign_prints',c,al*.95,G(hh,1.6),14)
# a bed: leaves pressed flat and dark in an oval
r=np.hypot(x/.62,y/.86)+.05*noise(N,18,11); a=S(1.05,.80,r)*(.55+.12*noise(N,10,12)); c=np.ones((N,N,3))*np.array([.17,.13,.095])*(1+.12*noise(N,3,13))[...,None]; save('sign_bed',c,a*.75)
import re
t=open(T+'litter.png.import',encoding='utf8').read()
for n in('sign_scrape','sign_scrape_n','sign_rub','sign_rub_n','sign_prints','sign_prints_n','sign_bed'):
    q=re.sub(r'uid="[^"]*"\n','',t); q=re.sub(r'path\.bptc=.*\n','',q); q=re.sub(r'dest_files=.*\n','',q).replace('litter.png',n+'.png'); open(T+n+'.png.import','w',encoding='utf8',newline='\n').write(q)
bg=np.ones((N,N,3))*.45
ims=[cv2.imread(T+k+'.png',-1) for k in('sign_scrape','sign_rub','sign_bed','sign_prints')]; ims[3]=ims[3][:512]; ims=[np.uint8(i[...,:3]*(i[...,3:]/255.)+115*(1-i[...,3:]/255.)) for i in ims]; cv2.imwrite(TMP+'/sign.jpg',np.hstack(ims))
