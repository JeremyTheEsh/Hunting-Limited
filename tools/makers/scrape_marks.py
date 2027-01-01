import numpy as np, cv2
from scipy.ndimage import gaussian_filter as G
from PIL import Image, ImageDraw, ImageFilter
from where import GAME,TMP
T=GAME+'/tex/'
def noise(n,s,sd): r=np.random.default_rng(sd); a=G(r.normal(size=(n,n)),s,mode='wrap'); return (a-a.mean())/a.std()
S=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
# ---- a scrape: leaves pawed back to damp black-brown dirt, a few hoof strokes pulled toward the deer, crumbs thrown behind
N=1024; y,x=np.mgrid[0:N,0:N]/N*2-1
r=np.hypot(x/.66,y/.80)+.10*noise(N,60,1)+.055*noise(N,18,2)+.03*noise(N,5,12)
body=S(1.0,.90,r); crumbs=S(1.45,1.0,r)*(noise(N,3.5,21)>1.55); a=np.clip(body+G(crumbs.astype(float),1.0)*.9,0,1)
h=.55*noise(N,14,5)+.30*noise(N,5,6)+.16*noise(N,2,7)            # clods
rng=np.random.default_rng(4); groove=np.zeros((N,N),np.float32)
for k in range(9):                                                # each stroke is its own shallow curved drag, two toes wide
    x0=rng.uniform(-.38,.38); y0=rng.uniform(-.60,-.05); L=rng.uniform(.45,.85); bend=rng.uniform(-.16,.16); pts=[]
    for u in np.linspace(0,1,24): pts.append(((x0+bend*u*u+rng.normal(0,.003)+1)/2*N,(y0+L*u+1)/2*N))
    for off in(-13,13):
        lay=np.zeros((N,N),np.float32); cv2.polylines(lay,[np.int32([[p[0]+off*(1-.3*i/24),p[1]] for i,p in enumerate(pts)])],False,1.,15,cv2.LINE_AA); groove=np.maximum(groove,G(lay,5)*rng.uniform(.5,1))
h=h-1.5*groove*(1+.3*noise(N,6,31)); 
soil=np.array([.285,.198,.130])                                   # srgb: dark damp earth
clod=noise(N,7,51)+.6*noise(N,3,52); tone=.92+.12*noise(N,40,8)+.20*np.clip(clod,-1.6,2.2)+.10*noise(N,2,10)-.42*groove-.25*S(.80,.95,r)*(clod<0)
pale=S(.80,1.0,r)[...,None]                                       # drier toward the rim
c=soil*np.clip(tone,.45,1.7)[...,None]; c=c*(1-pale*.55)+np.array([.36,.25,.165])*np.clip(tone,.5,1.6)[...,None]*pale*.55
root=(np.abs(noise(N,9,40))<.035)&(noise(N,30,41)>.7); c[G(root.astype(float),.8)>.35]*=1.45
cv2.imwrite(T+'sign_scrape.png',np.uint8(np.dstack([c[...,::-1].clip(0,1),a])*255))
gx=cv2.Sobel(h.astype('f4'),cv2.CV_32F,1,0)/8*3.2; gy=cv2.Sobel(h.astype('f4'),cv2.CV_32F,0,1)/8*3.2; n=np.dstack([-gx,gy,np.ones_like(gx)]); n/=np.linalg.norm(n,axis=2,keepdims=True); n[...,:2]*=.75
cv2.imwrite(T+'sign_scrape_n.png',np.uint8(np.dstack([n[...,::-1]*.5+.5,a]).clip(0,1)*255))
print('mean colour',(c*a[...,None]).sum((0,1))/a.sum())
# ---- marks inked on the map by hand: a soft paper glow under them like the printed names have, a thin wash of colour, a dark uneven pen line
K=256; Q=4
def wob(p,amp,rng,step=7):
    out=[]
    for a_,b_ in zip(p,p[1:]):
        a_=np.array(a_,float); b_=np.array(b_,float); m=max(2,int(np.hypot(*(b_-a_))/step))
        for i in range(m): out.append(a_+(b_-a_)*i/m)
    out.append(np.array(p[-1],float)); out=np.array(out); e=G(rng.normal(size=out.shape),(2.2,0))/.36; return out+np.clip(e,-2,2)*amp
def pen(im,p,w,rng,amp=.9):
    d=ImageDraw.Draw(im); q=wob(p,amp,rng); k=G(rng.normal(size=len(q)),2); k=np.clip(k/.38,-2,2)
    for i in range(len(q)-1):
        for u in np.linspace(0,1,5): c_=q[i]*(1-u)+q[i+1]*u; r_=w*(1+.16*(k[i]*(1-u)+k[i+1]*u))/2; d.ellipse([(c_[0]-r_)*Q,(c_[1]-r_)*Q,(c_[0]+r_)*Q,(c_[1]+r_)*Q],fill=255)
def shape(im,p): ImageDraw.Draw(im).polygon([(a_*Q,b_*Q) for a_,b_ in p],fill=255)
def ell(cx,cy,rx,ry,t0=0,t1=2*np.pi,n=40): return [(cx+rx*np.cos(t),cy+ry*np.sin(t)) for t in np.linspace(t0,t1,n)]
def build(name,ink,wash,draw,seed,washa=.80):
    rng=np.random.default_rng(seed); L=Image.new('L',(K*Q,K*Q)); F=Image.new('L',(K*Q,K*Q)); draw(L,F,rng); L=np.asarray(L.resize((K,K),Image.LANCZOS))/255.; F=np.asarray(F.resize((K,K),Image.LANCZOS))/255.
    grain=1+.10*noise(K,1.1,seed+1); blot=1+.13*noise(K,14,seed+2); line=np.clip(L*np.clip(grain,.75,1.1),0,1)*.95; F=np.roll(F,(2,3),(0,1))*washa*np.clip(blot*(1+.05*noise(K,1.5,seed+3)),.5,1.2); F=np.clip(F,0,1)
    glow=np.clip(G(np.maximum(L,F),7)*2.1,0,1)*.72; paper=np.array([.93,.895,.80]); a=glow; rgb=np.ones((K,K,3))*paper
    def over(col,al):
        nonlocal rgb,a
        na=al+a*(1-al); rgb=(np.array(col)*al[...,None]+rgb*(a*(1-al))[...,None])/np.maximum(na,1e-4)[...,None]; a=na
    over(wash,F); over(ink,line); cv2.imwrite(T+name+'.png',np.uint8(np.dstack([rgb[...,::-1],a]).clip(0,1)*255))
def camera(L,F,r):          # a trail camera strapped to a trunk
    for x_ in(84,172): pen(L,[(x_,24),(x_+(-3 if x_<128 else 4),232)],7,r,1.6)
    for q in([(103,30),(100,56)],[(146,26),(149,50)],[(112,206),(110,230)],[(150,200),(148,226)],[(128,212),(129,232)]): pen(L,q,4.5,r)
    b=[(68,70),(76,62),(180,62),(188,70),(188,184),(180,192),(76,192),(68,184),(68,70)]; shape(F,b); pen(L,b,9.5,r)
    pen(L,ell(128,140,30,30,n=60),9,r,.35); ImageDraw.Draw(L).ellipse([(128-13)*Q,(140-13)*Q,(128+13)*Q,(140+13)*Q],fill=255)
    for i in range(5): ImageDraw.Draw(L).ellipse([(92+i*18-5)*Q,(86-5)*Q,(92+i*18+5)*Q,(86+5)*Q],fill=255)
def stand(L,F,r):           # a ladder stand against its tree
    shape(F,[(120,96),(206,96),(206,112),(120,112)]); shape(F,[(150,64),(200,64),(200,98),(150,98)])
    for x_ in(204,226): pen(L,[(x_,20),(x_+2,236)],7.5,r,1.7)
    pen(L,[(112,104),(206,104)],13,r); pen(L,[(124,100),(124,62),(200,60)],8,r)
    pen(L,[(120,110),(52,236)],9,r); pen(L,[(160,110),(98,236)],9,r)
    for u in(.16,.36,.56,.76,.93): pen(L,[(120-68*u,110+126*u),(160-62*u,110+126*u)],7.5,r)
    pen(L,[(160,150),(204,158)],6,r)
def hoof(L,F,r):            # a deer track: two pointed toes, a little apart at the tips, dewclaws behind
    from scipy.interpolate import splprep,splev
    for s in(-1,1):
        o=[(128+s*8,196),(128+s*9,140),(128+s*15,80),(128+s*27,22),(128+s*45,66),(128+s*57,122),(128+s*54,172),(128+s*34,200),(128+s*8,196)]
        up=np.array(splev(np.linspace(0,1,40),splprep(np.array(o[:4],float).T,s=0)[0])).T; dn=np.array(splev(np.linspace(0,1,60),splprep(np.array(o[3:],float).T,s=0)[0])).T; q=[tuple(v) for v in np.r_[up,dn]]
        shape(F,q); shape(L,[(128+s*31+(x_-(128+s*31))*.80,120+(y_-120)*.84) for x_,y_ in q]); pen(L,q,6,r,.5); shape(L,ell(128+s*34,228,9,13))
def cross(L,F,r):
    pen(L,[(54,50),(120,126),(204,210)],21,r,2.2); pen(L,[(204,44),(134,122),(48,208)],21,r,2.2); pen(L,[(62,50),(126,122),(196,196)],8,r,3); pen(L,[(198,54),(126,132),(60,206)],8,r,3)
def eraser(L,F,r):
    b=[(50,150),(140,54),(206,108),(118,206),(50,150)]; shape(F,b); pen(L,b,8.5,r); pen(L,[(96,102),(162,156)],7,r)
    for q in([(150,214),(166,210)],[(180,222),(192,216)],[(196,196),(206,200)]): pen(L,q,6,r)
build('mark_cam',(.13,.17,.25),(.40,.50,.60),camera,1); build('mark_stand',(.16,.19,.12),(.52,.40,.24),stand,2); build('mark_sign',(.25,.14,.07),(.55,.33,.17),hoof,3,.85); build('mark_x',(.53,.13,.09),(.5,.1,.1),cross,4); build('mark_rub',(.20,.17,.15),(.80,.50,.46),eraser,5)
o=Image.new('RGB',(1300,600)); pap=Image.open(T+'paper_pocomoke.png').convert('RGB').crop((900,900,1500,1500)); 
for i,n_ in enumerate(['cam','stand','sign','x','rub']):
    m=Image.open(T+f'mark_{n_}.png'); big=pap.crop((0,0,250,250)); big.paste(m.resize((230,230)),(10,10),m.resize((230,230))); o.paste(big,(i*258,0)); s=m.resize((56,56),Image.LANCZOS); pap.paste(s,(60+100*i,300),s)
o.paste(pap.crop((0,200,600,520)),(0,265)); sc=Image.open(T+'sign_scrape.png'); g=Image.open(T+'litter.png').convert('RGB').resize((320,320)); g.paste(sc.resize((320,320)),(0,0),sc.resize((320,320))); o.paste(g,(640,265)); o.paste(Image.open(T+'sign_scrape_n.png').convert('RGB').resize((320,320)),(970,265)); o.save(TMP+'/marks.png')
