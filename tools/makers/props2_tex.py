# Textures for props2: wear masks, webbing, weave, camo print, compass dial, sticker. Sources: ambientCG (CC0) and the leaves already in the game.
import numpy as np, cv2, math
from PIL import Image, ImageDraw, ImageFont
from where import GAME,RAW,opensans
rng=np.random.default_rng(8); T=GAME+'/tex/'; A=RAW+'/acgp/acg/'
def rd(n,k): i=cv2.imread(f'{A}{n}/{n}_1K-JPG_{k}.jpg'); assert i is not None,(n,k); return i.astype(np.float32)/255
def wr(n,i): cv2.imwrite(T+n+'.png',np.uint8(np.clip(i,0,1)*255+.5),[cv2.IMWRITE_PNG_COMPRESSION,6]); print(n,i.shape)
def pn(sz,octs,base=4,pers=.55):
    o=np.zeros((sz,sz),np.float32); a=1
    for k in range(octs):
        g=rng.random((base*2**k,)*2).astype(np.float32); g=np.pad(g,2,'wrap'); f=sz/(base*2**k); b=cv2.resize(g,None,fx=f,fy=f,interpolation=cv2.INTER_CUBIC); q=int(2*f); o+=a*b[q:q+sz,q:q+sz]; a*=pers
    return (o-o.min())/(o.max()-o.min())
def nrm(h,k): # height -> packed normal, wrapping. returns x,y in 0..1 (GL)
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*k; gy=(np.roll(h,1,0)-np.roll(h,-1,0))*k; n=np.dstack([-gx,-gy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=-1,keepdims=True); return n*.5+.5
def bgr(r,g,b): return np.dstack([b,g,r])
# r: scratches  g: chips and rust islands  b: grime / gloss variation
s=np.maximum(rd('Scratches003','Color')[...,0],rd('Scratches005','Color')[...,0]); s=np.clip(cv2.GaussianBlur(s,(0,0),.7)*2.0,0,1)
c=rd('PaintedMetal006','Roughness')[...,0]; c=np.clip((c-.45)*3,0,1)*.5+.5*pn(1024,6,6); g=rd('Rust003','Roughness')[...,0]; g=np.clip((g-.55)*2.0,0,1)*.45+.55*pn(1024,5,3)
wr('prop_wear',bgr(s,c,g))
# powder-coat / rubber grain (normal xy) and rust height in b
n=rd('Rubber004','NormalGL'); wr('prop_grain',cv2.resize(bgr(n[...,2],n[...,1],rd('Rust004','Color')[...,2]*2),(512,512),interpolation=cv2.INTER_AREA))
# canvas weave: normal xy + thread shade
f=rd('Fabric061','NormalGL'); l=rd('Fabric061','Color').mean(-1); l=l/cv2.GaussianBlur(l,(0,0),40,borderType=cv2.BORDER_REFLECT)*.55; wr('prop_weave',bgr(f[...,2],f[...,1],l))
# webbing: u across (0..1), v along; two-ply herringbone with bound edges. xy normal, b = shade
W,H=256,256; y,x=np.mgrid[0:H,0:W].astype(np.float32); u=x/W; per=16.; rib=9; cx=u*rib; k=np.floor(cx); fx=cx-k; ph=np.where(k%2==0,fx,1-fx); d=((y/per+ph*.9)%1.0); thr=np.sin(np.pi*d)**.7; col=np.sin(np.pi*fx)**.5; h=.75*thr*(.55+.45*col)+.35*col
e=np.minimum(u,1-u)/.055; ed=np.clip(1-e,0,1); h=np.where(e<1,(.7+.5*np.sin(np.pi*((y/8)%1)))*np.sqrt(np.clip(1-(1-2*e)**2,0,1)),h); n=nrm(cv2.GaussianBlur(np.vstack([h]*3),(0,0),.8)[H:2*H],2.6); wr('prop_web',bgr(n[...,0],n[...,1],np.clip(h/1.1,0,1)*.75+.25))
# ---- camo print: real leaves, twigs and bark laid over each other, flattened to a cloth print
S=1024; lv=cv2.imread(T+'leaves.png',-1).astype(np.float32)/255; bk=cv2.resize(cv2.imread(T+'bark.png').astype(np.float32)/255,(S,S)); bk=bk/bk.mean()
def tone(i,sat,g): l=i.mean(-1,keepdims=True); return np.clip(l+(i-l)*sat,0,1)*g
c=np.clip(bk*np.array([.135,.165,.185],np.float32),0,.5); c=c*(.75+.5*pn(S,3,3)[...,None])
def lay(im,al,cx,cy,L,a,gain,tint,op,blur=0):
    h,w=al.shape; k=L/w; R=int(L*.75)+8; M=np.array([[math.cos(a)*k,-math.sin(a)*k,0],[math.sin(a)*k,math.cos(a)*k,0]],np.float32); M[:,2]=R-M[:,:2]@np.array([w/2,h/2]); q=cv2.warpAffine(np.dstack([im,al]),M,(2*R,2*R),flags=cv2.INTER_AREA if k<1 else cv2.INTER_LINEAR)
    if blur: q=cv2.GaussianBlur(q,(0,0),blur)
    ix=np.arange(int(cx)-R,int(cx)+R)%S; iy=np.arange(int(cy)-R,int(cy)+R)%S; z=np.ix_(iy,ix); m=q[...,3]*op; sh=cv2.GaussianBlur(np.roll(m,(7,5),(0,1)),(0,0),5)*.65; c[z]=c[z]*(1-sh[...,None]); c[z]=c[z]*(1-m[...,None])+q[...,:3]*gain*np.array(tint,np.float32)*m[...,None]
def twig(depth,g):
    x,y=rng.uniform(0,S,2); a=rng.uniform(-.5,.5)+math.pi/2*rng.choice([1,1,1,0]); w=rng.uniform(9,30)*depth; n=60; 
    for i in range(n):
        x2=x+math.cos(a)*14; y2=y+math.sin(a)*14; a+=rng.normal(0,.10); w*=.985
        for ox in(-S,0,S):
            for oy in(-S,0,S):
                p,q=(int((x+ox)*16),int((y+oy)*16)),(int((x2+ox)*16),int((y2+oy)*16))
                if -400<x+ox<S+400 and -400<y+oy<S+400: cv2.line(tw_a,p,q,1.,max(1,int(w)),cv2.LINE_AA,4); cv2.line(tw_s,(p[0]-int(w*4),p[1]-int(w*4)),(q[0]-int(w*4),q[1]-int(w*4)),1.,max(1,int(w*.45)),cv2.LINE_AA,4)
        x,y=x2,y2
for layer in range(5):
    d=layer/4
    for i in range(3):
        tw_a=np.zeros((S,S),np.float32); tw_s=np.zeros((S,S),np.float32); twig(.6+.5*d,1); tw_s=cv2.GaussianBlur(tw_s,(0,0),3)*tw_a; sh=cv2.GaussianBlur(np.roll(tw_a,(8,8),(0,1)),(0,0),6)*.6; b=bk*np.array([.15,.18,.20],np.float32)*(.7+1.1*tw_s[...,None])*(.7+.6*d); c=c*(1-sh[...,None]); c=c*(1-tw_a[...,None])+b*tw_a[...,None]
    for i in range(26):
        j=rng.integers(16); t=lv[(j//4)*256:(j//4)*256+256,(j%4)*256:(j%4)*256+256]; green=rng.random()<.22
        lay(tone(t[...,:3],.55,1),t[...,3],*rng.uniform(0,S,2),rng.uniform(150,290),rng.uniform(0,6.28),(.42+.38*d)*rng.uniform(.75,1.15),(.62,1.05,.80) if green else (.92,1.0,1.02),.97,1.2*(1-d))
c=tone(c,.92,1.0); c=np.clip(c/c.mean()*.175,0,1); q=np.round(c*22)/22; c=.55*c+.45*cv2.GaussianBlur(q,(0,0),.8)       # printed in a limited number of inks
wr('prop_camo',c)
# ---- compass card, 1024: black with cream print, red north. r,g,b,a
R=2048; im=Image.new('RGBA',(R,R),(9,10,10,255)); d=ImageDraw.Draw(im); C=R/2; cr=(226,222,196,255); red=(214,34,22,255)
F=lambda s,b=True: ImageFont.truetype(opensans(),s)
def font(s,w=700):
    f=F(s)
    try: f.set_variation_by_axes([w,100]) 
    except Exception as e: print(e)
    return f
def rtext(t,ang,r,f,col):      # text standing on the radius, top outward
    b=f.getbbox(t); w,h=b[2]-b[0]+20,b[3]-b[1]+20; g=Image.new('RGBA',(w,h),col[:3]+(0,)); ImageDraw.Draw(g).text((10-b[0],10-b[1]),t,font=f,fill=col); g=g.rotate(-ang,expand=True,resample=Image.BICUBIC); a=math.radians(ang); x=C+math.sin(a)*r-g.width/2; y=C-math.cos(a)*r-g.height/2; im.alpha_composite(g,(int(x),int(y)))
def arc(r,w,col): d.ellipse((C-r,C-r,C+r,C+r),outline=col,width=w)
arc(1008,8,cr); arc(604,4,(120,118,104,255))
for i in range(0,360,2):
    a=math.radians(i); L=70 if i%10==0 else (46 if i%10==0 or i%5==0 else 30); w=10 if i%10==0 else 5; r0=990; d.line((C+math.sin(a)*r0,C-math.cos(a)*r0,C+math.sin(a)*(r0-L),C-math.cos(a)*(r0-L)),fill=red if i in(0,) else cr,width=w)
for i in range(0,360,30): rtext(str(i),i,848,font(92,650),red if i==0 else cr)
for t,a in(('E',90),('S',180),('W',270)): rtext(t,a,440,font(290,800),cr)
for t,a in(('NE',45),('SE',135),('SW',225),('NW',315)): rtext(t,a,470,font(120,700),cr)
rtext('N',0,392,font(300,800),red)
d.polygon([(C,C-742),(C-92,C-566),(C+92,C-566)],fill=red)
for a in(90,180,270): 
    q=math.radians(a); s,k=math.sin(q),-math.cos(q); d.polygon([(C+s*742,C+k*742),(C+s*640-k*34,C+k*640+s*34),(C+s*640+k*34,C+k*640-s*34)],fill=cr)
for k in range(3): arc(210-k*34,5,(70,72,66,255))
for a in range(0,360,45): q=math.radians(a); d.line((C+math.sin(q)*95,C-math.cos(q)*95,C+math.sin(q)*(205 if a%90 else 250),C-math.cos(q)*(205 if a%90 else 250)),fill=(150,148,130,255),width=8)
im=im.resize((1024,1024),Image.LANCZOS); im.convert('RGB').save(T+'prop_dial.png'); print('prop_dial')
# ---- sticker: generic safety label, plus bezel ruler strip kept in the same sheet
im=Image.new('RGB',(1024,512),(214,205,180)); d=ImageDraw.Draw(im); d.rounded_rectangle((8,8,1015,503),26,fill=(226,218,196),outline=(20,20,18),width=8); d.rectangle((12,30,1011,150),fill=(222,112,18)); d.polygon([(60,136),(112,44),(164,136)],fill=(16,16,16)); d.polygon([(82,126),(112,72),(142,126)],fill=(222,112,18)); d.text((112,100),'!',font=font(46,800),fill=(16,16,16),anchor='mm'); d.text((200,90),'WARNING',font=font(108,800),fill=(16,16,16),anchor='lm')
for i,t in enumerate(['ALWAYS WEAR A FALL-ARREST HARNESS','STAY TIED IN FROM GROUND TO GROUND','INSPECT STRAPS BEFORE EVERY USE','USE A HAUL LINE FOR BOW AND PACK','MAX. LOAD 500 LB   TMA TESTED']): d.text((46,196+i*60),t,font=font(39,700),fill=(24,24,22),anchor='lm')
i=np.asarray(im)[...,::-1].astype(np.float32)/255; w=cv2.resize(pn(1024,6,6),(1024,512)); s2=cv2.resize(s,(1024,512)); i=i*(.62+.45*w)[...,None]*(1-.5*s2)[...,None]; wr('prop_label',cv2.resize(i,(512,256),interpolation=cv2.INTER_AREA))
