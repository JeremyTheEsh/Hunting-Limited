# Posted signs: three states of weather side by side. The wording is the usual kind, nobody's in particular
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from where import GAME,opensans
S=768; rng=np.random.default_rng(4); out=Image.new('RGBA',(S*3,S))
def f(s,w=800,wd=80):
    q=ImageFont.truetype(opensans(),s); q.set_variation_by_axes([w,wd]) ; return q
def noise(n,k): a=rng.random((k,k)).astype(np.float32); return cv2.resize(a,(n,n),interpolation=cv2.INTER_CUBIC)
for v in range(3):
    im=Image.new('RGB',(S,S),[(236,196,24),(222,196,92),(214,192,120)][v]); d=ImageDraw.Draw(im); ink=[(18,16,14),(46,42,36),(78,72,60)][v]
    def line(t,y,s,w=800,wd=80):
        q=f(s,w,wd); b=q.getbbox(t); d.text(((S-(b[2]-b[0]))/2-b[0],y-b[1]),t,font=q,fill=ink)
    d.rectangle((22,22,S-23,S-23),outline=ink,width=7)
    line('POSTED',58,186,800,86); line('PRIVATE PROPERTY',232,72); 
    for i,t in enumerate(['HUNTING, FISHING, TRAPPING OR','TRESPASSING FOR ANY PURPOSE','IS STRICTLY FORBIDDEN']): line(t,334+i*52,41,700,84)
    line('VIOLATORS WILL BE PROSECUTED',506,40,800,84)
    for y,t in((612,'NAME'),(676,'ADDRESS')): d.text((60,y-28),t,font=f(26,700),fill=ink); d.line((190,y,S-60,y),fill=ink,width=3)
    a=np.asarray(im).astype(np.float32); n=noise(S,7)*.5+noise(S,40)*.3+noise(S,190)*.2
    a*=(.86+.26*n)[...,None]                                     # sun and rain
    streak=cv2.GaussianBlur(np.repeat(rng.random((1,S)).astype(np.float32),S,0),(0,0),5); a*=(1-[.05,.16,.26][v]*np.clip((streak-.5)*6,0,1)*np.linspace(.2,1,S)[:,None])[...,None]
    if v: a=a*(1-.18*v)+np.array([188,182,160])*.18*v; m=np.clip((noise(S,26)-.80+.05*v)*9,0,1)[...,None]; a=a*(1-m*.55)+np.array([92,98,62])*m*.55      # algae
    al=np.full((S,S),255,np.float32)
    if v==2: yy,xx=np.mgrid[0:S,0:S]; edge=(xx+(S-yy))-(1180+90*(noise(S,30)-.5)); al[(edge>0)]=0; a[(edge>-14)&(edge<=0)]*=1.12         # a torn corner
    im=Image.fromarray(np.uint8(np.clip(a,0,255))); d=ImageDraw.Draw(im)
    for x,y in((40,40),(S-40,40),(40,S-40),(S-40,S-40)): d.ellipse((x-9,y-9,x+9,y+9),fill=(70,62,54)); d.ellipse((x-5,y-6,x+2,y+1),fill=(150,146,138)); d.line((x,y+8,x+rng.integers(-3,4),y+40),fill=(120,72,34),width=4)
    im.putalpha(Image.fromarray(np.uint8(al))); out.paste(im,(v*S,0))
out.save(GAME+'/tex/posted.png')
