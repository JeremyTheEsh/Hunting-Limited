import numpy as np, cv2, cairocffi as cairo, math
from where import GAME,TMP
rng=np.random.default_rng(3); T=GAME+'/tex/'
def pn(sz,octs,base=4,pers=.55,aniso=(1,1)):
    o=np.zeros((sz,sz),np.float32); a=1
    for k in range(octs):
        g=rng.random((base*2**k*aniso[1],base*2**k*aniso[0])).astype(np.float32); g=np.pad(g,2,'wrap')
        sx=sz/(g.shape[1]-4); sy=sz/(g.shape[0]-4); b=cv2.resize(g,(int(g.shape[1]*sx),int(g.shape[0]*sy)),interpolation=cv2.INTER_CUBIC)
        o+=a*b[int(2*sy):int(2*sy)+sz,int(2*sx):int(2*sx)+sz]; a*=pers
    return (o-o.min())/(o.max()-o.min())
def mix(a,b,t): return np.array(a)*(1-t[...,None])+np.array(b)*t[...,None]
def save(n,rgb): cv2.imwrite(T+n+'.png',cv2.cvtColor(np.uint8(np.clip(rgb,0,255)),cv2.COLOR_RGBA2BGRA if rgb.shape[2]==4 else cv2.COLOR_RGB2BGR))
def nrmmap(h,s):
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*s; n=np.stack([-gx,gy,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); return (n*.5+.5)*255
def leafpath(c,L,kind):
    if kind==0: # oak, lobed
        pts=[]; m=6
        for s in(1,-1):
            r=range(m*2+1) if s==1 else range(m*2,-1,-1)
            for i in r:
                u=i/(m*2); w=(.10+.20*math.sin(math.pi*min(1,u*1.05+.05))**.8)*(1.25 if i%2 else .62); pts.append((L*(u-.5),s*w*L))
        c.move_to(-L*.68,0); c.line_to(*pts[0])
        for i in range(1,len(pts)-1):
            x0,y0=pts[i]; x1,y1=pts[i+1]; c.curve_to(x0,y0,x0,y0,(x0+x1)/2,(y0+y1)/2)
        c.close_path()
    elif kind==1: # beech
        c.move_to(-L*.5,0); c.curve_to(-L*.25,-L*.34,L*.2,-L*.27,L*.5,0); c.curve_to(L*.2,L*.27,-L*.25,L*.34,-L*.5,0)
    else: # maple
        for i in range(11):
            a=math.pi*(-.92+1.84*i/10); r=L*(.55 if i%2==0 else .27)*(1.05 if i in(4,6,5) else .9); c.line_to(r*math.cos(a),r*math.sin(a))
        c.close_path()
PAL=[(122,82,46),(148,104,60),(98,64,38),(168,126,78),(134,78,40),(178,142,92),(88,62,44),(150,92,44),(112,86,62)]
def leaf(c,x,y,L,a,kind,col,sh=.35,curl=1.):
    c.save(); c.translate(x,y); c.rotate(a); c.scale(1,curl)
    if sh: 
        c.save(); c.translate(1.5,2.5); leafpath(c,L*1.04,kind); c.set_source_rgba(0,0,0,sh); c.fill(); c.restore()
    leafpath(c,L,kind); g=cairo.LinearGradient(0,-L*.3,0,L*.3); r=[v/255 for v in col]
    g.add_color_stop_rgb(0,*[min(1,v*1.18) for v in r]); g.add_color_stop_rgb(.5,*[v*.92 for v in r]); g.add_color_stop_rgb(1,*[v*.74 for v in r]); c.set_source(g); c.fill_preserve(); c.set_source_rgba(0,0,0,.28); c.set_line_width(.8); c.stroke()
    c.set_source_rgba(r[0]*1.3,r[1]*1.3,r[2]*1.2,.5); c.set_line_width(max(.8,L*.02)); c.move_to(-L*.6,0); c.line_to(L*.45,0); c.stroke(); c.restore()
def arr(s): return np.ndarray((s.get_height(),s.get_width(),4),np.uint8,s.get_data())
# leaf litter, 2.5 m tile, wraps
S=2048; s=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S); c=cairo.Context(s); c.set_source_rgb(.19,.13,.09); c.paint()
hgt=np.zeros((S,S),np.float32)
for i in range(9000):
    x,y=rng.random(2)*S; L=rng.uniform(46,104)*(.8 if i<3000 else 1); a=rng.uniform(0,6.28); k=rng.choice([0,0,0,1,1,2]); col=np.array(PAL[rng.integers(len(PAL))])*rng.uniform(.55,1.08)*(.6+.4*i/9000)
    cu=rng.uniform(.55,1.)
    for dx in(-S,0,S):
        for dy in(-S,0,S):
            if -110<x+dx<S+110 and -110<y+dy<S+110: leaf(c,x+dx,y+dy,L,a,k,col,curl=cu)
lit=arr(s)[...,2::-1].astype(np.float32); lum=cv2.GaussianBlur(lit.mean(-1),(0,0),2,borderType=cv2.BORDER_WRAP if False else cv2.BORDER_REFLECT)
lit=lit*(.8+.4*pn(S,3,3))[...,None]; save('litter',lit); save('litter_n',nrmmap(lum,.035))
# grass ground
n=pn(1024,7,8,.72); n2=pn(1024,4,4); g=mix((52,58,26),(118,120,58),n)*(.75+.4*n2[...,None]); g=g*(1-.35*(pn(1024,5,32,.7)[...,None]>.70)); save('turf',g); save('turf_n',nrmmap(cv2.GaussianBlur(n,(0,0),1),7))
# bark: long vertical furrows
for name,a,b in(('bark',(52,45,39),(142,130,115)),('bark2',(92,88,82),(158,154,146))):
    f=pn(1024,5,6,.6,(4,1)); w=pn(1024,4,5); r=np.abs(np.sin((np.linspace(0,1,1024)[None]*np.pi*(14 if name=='bark' else 4))+w*7+f*2.2)); r=np.clip(r**.6*.75+f*.45-.1,0,1).astype(np.float32)
    # wrap horizontally by cross-fade
    t=np.clip((np.arange(1024)-896)/128,0,1)[None]; r=r*(1-t)+np.roll(r,-0,1)[:,::-1]*0+np.roll(r,896,1)*t if False else r
    col=mix(a,b,r); m=pn(1024,5,5); col=mix((0,0,0),(1,1,1),np.ones_like(r))*col*(.8+.35*m[...,None]); mo=np.clip((pn(1024,5,3)-.62)*4,0,1)*(.55 if name=='bark' else .35); col=col*(1-mo[...,None])+np.array((96,106,70))*mo[...,None]*(.5+.6*r[...,None])
    save(name,col); save(name+'_n',nrmmap(r,5 if name=='bark' else 2.5))
# cards with alpha
def card(n,W,H,fn):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,W,H); c=cairo.Context(s); fn(c,W,H); a=arr(s).astype(np.float32); al=a[...,3:]; rgb=np.where(al>0,a[...,2::-1]*255/np.maximum(al,1),0)
    m=(al[...,0]>8).astype(np.uint8); bl=rgb.copy(); 
    k=cv2.GaussianBlur(rgb*m[...,None],(0,0),12)/np.maximum(cv2.GaussianBlur(m.astype(np.float32),(0,0),12),1e-3)[...,None]; rgb=np.where(m[...,None]>0,rgb,k); save(n,np.concatenate([rgb,al],-1))
def spray(c,W,H,cols,num,Lr,kinds):
    def tw(x,y,a,l,w,d):
        x2=x+l*math.cos(a); y2=y+l*math.sin(a); c.set_source_rgb(.23,.18,.14); c.set_line_width(w); c.set_line_cap(1); c.move_to(x,y); c.line_to(x2,y2); c.stroke(); ends.append((x2,y2,a)); 
        if d: 
            for s in(-1,1): tw(x2,y2,a+s*rng.uniform(.25,.7),l*rng.uniform(.6,.85),w*.62,d-1)
    ends=[]; tw(W*.5,H*.98,-math.pi/2,H*.27,7,4)
    for i in range(num):
        x,y,a=ends[rng.integers(3,len(ends))]; col=np.array(cols[rng.integers(len(cols))])*rng.uniform(.7,1.12); L=rng.uniform(*Lr); leaf(c,min(max(x,60),W-60),max(y,60),L,a+rng.uniform(-1.2,1.2),rng.choice(kinds),col,.2,rng.uniform(.5,1))
card('oakleaf',512,512,lambda c,W,H:spray(c,W,H,[(134,84,44),(152,100,54),(110,68,38),(140,72,36)],46,(58,92),[0]))
card('beechleaf',512,512,lambda c,W,H:spray(c,W,H,[(196,156,104),(180,134,80),(206,172,122)],60,(44,70),[1]))
card('twigs',512,512,lambda c,W,H:spray(c,W,H,[(120,80,50)],5,(40,60),[0,1]))
def blades(cols,num,hmin,hmax,w,seed=0,fan=1.0,heads=0):
    def f(c,W,H):
        for i in range(num):
            u=rng.normal(0,.16); x=(.5+u*.8)*W; h=rng.uniform(hmin,hmax)*H*(1-.9*abs(u)); b=(u*1.5*fan+rng.normal(0,.10))*W*h/H; col=np.array(cols[rng.integers(len(cols))])*rng.uniform(.65,1.12)/255; ww=rng.uniform(.6,1.2)*w
            tx=min(max(x+b,6),W-6); c.move_to(x-ww,H); c.curve_to(x-ww*.7,H-h*.5,x+b*.35,H-h*.82,tx,H-h); c.curve_to(x+b*.40+ww*.5,H-h*.78,x+ww*.9,H-h*.5,x+ww,H); g=cairo.LinearGradient(0,H,0,H-h); g.add_color_stop_rgb(0,*(col*.40)); g.add_color_stop_rgb(.4,*(col*.85)); g.add_color_stop_rgb(1,*np.minimum(col*1.12,1)); c.set_source(g); c.fill()
            if heads and rng.random()<heads:
                c.set_source_rgb(*np.minimum(col*rng.uniform(.75,1.15),1))
                for k in range(16):
                    t=k/16; c.arc(tx+rng.normal(0,3.0)*(1-t*.5)-b*.10*(1-t)*.4,H-h+t*34-4,rng.uniform(1.2,2.8),0,6.3); c.fill()
    return f
card('grass',512,256,blades([(96,114,46),(118,126,58),(142,134,74),(82,102,40),(104,118,50)],150,.25,.95,2.6,fan=1.5))
card('tall',384,512,blades([(166,142,92),(146,118,74),(186,162,112),(120,98,62),(132,112,58)],64,.30,.97,2.0,fan=1.25,heads=.45))
def cedar(c,W,H):
    for i in range(3200):
        u=rng.random(); y=H*(.98-.95*u); sp=W*.44*(1-u)**.7*rng.uniform(-1,1); x=W/2+sp; col=np.array((44,62,34))*rng.uniform(.5,1.35)/255; c.set_source_rgb(*np.minimum(col,1)); c.set_line_width(rng.uniform(2,4.5)); a=-math.pi/2+sp/W*2.4+rng.normal(0,.5); L=rng.uniform(14,34); c.move_to(x,y); c.line_to(x+L*math.cos(a),y+L*math.sin(a)); c.stroke()
card('cedar',512,512,cedar)
s1=[cv2.resize(cv2.imread(T+n+'.png'),(380,380)) for n in('litter','turf','bark','bark2')]; s2=[]
for n in('oakleaf','beechleaf','grass','cedar'):
    a=cv2.resize(cv2.imread(T+n+'.png',-1),(380,380)).astype(float); s2.append(np.uint8(a[...,:3]*a[...,3:]/255+200*(1-a[...,3:]/255)))
cv2.imwrite(TMP+'/t.png',np.vstack([np.hstack(s1),np.hstack(s2)]))
card('leaf1',256,256,lambda c,W,H:leaf(c,128,128,170,.5,0,(150,100,58),0,.85))
card('briar',512,512,lambda c,W,H:spray(c,W,H,[(104,72,44),(126,86,50),(92,58,42),(118,62,44),(84,84,46),(96,92,52),(140,104,64)],120,(34,58),[1,1,2]))
card('golden',256,512,blades([(112,88,58),(96,74,50),(130,104,70)],16,.55,.98,2.4,fan=1.1,heads=1.0))

def treeline(c,W,H):
    for layer in range(3):
        for i in range(260):
            x=rng.uniform(0,W); h=H*rng.uniform(.50,.93)*(1-.10*(2-layer)); k=rng.random(); v=np.array((92,82,74))*rng.uniform(.6,1.05)/255*(1.25-.25*layer)
            if k<.07: v=np.array((40,52,38))*rng.uniform(.7,1.1)/255
            for dx in(-W,0,W):
                X=x+dx
                if X<-90 or X>W+90: continue
                c.set_source_rgb(*v); c.set_line_width(rng.uniform(1.6,3.2)); c.move_to(X,H); c.line_to(X+rng.normal(0,3),H-h*.9); c.stroke()
                if k<.07:
                    for j in range(60): t=j/60; w=h*.17*(1-t)+2; yy=H-h*(.08+.9*t); c.set_line_width(2.2); c.move_to(X-w*rng.random(),yy+4); c.line_to(X,yy-4); c.line_to(X+w*rng.random(),yy+4); c.stroke()
                else:
                    lf=np.array((150,96,56))*rng.uniform(.55,1.0)/255 if rng.random()<.35 else None
                    for j in range(26):
                        t=rng.uniform(.35,1); yy=H-h*(.35+.55*t); a=-math.pi/2+rng.normal(0,.75); L=h*.24*(1.2-t); c.set_line_width(rng.uniform(.5,1.2)); c.set_source_rgba(*v,.9); c.move_to(X,yy+L*.4); x2,y2=X+L*math.cos(a),yy+L*math.sin(a); c.line_to(x2,y2); c.stroke()
                        if lf is not None: c.set_source_rgba(*lf,.55); [(c.arc(x2+rng.normal(0,6),y2+rng.normal(0,6),rng.uniform(1.5,4),0,6.3),c.fill()) for _ in range(4)]
    c.set_source_rgb(.23,.19,.16); c.rectangle(0,H*.93,W,H*.07); c.fill()
rng=np.random.default_rng(91); card('treeline',2048,512,treeline)
