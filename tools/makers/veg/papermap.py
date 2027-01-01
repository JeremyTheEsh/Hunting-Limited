import pickle,sys,math,os,numpy as np,cv2
from PIL import Image,ImageDraw,ImageFont
from skimage.measure import find_contours
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import GAME,TMP,fontfile
T=GAME+'/tex/'
def font(n,s): return ImageFont.truetype(fontfile(os.path.basename(n)),s)
def make(k):
    m=pickle.load(open(TMP+f'/{k}.pkl','rb')); N=3072; M=236; W=N-2*M; S=m['S']; half=m['half']; r=np.random.default_rng(4); up=lambda a:cv2.resize(a.astype(np.float32),(W,W),interpolation=cv2.INTER_CUBIC); px=lambda x,z:(M+(np.asarray(x)+half)/m['size']*W,M+(np.asarray(z)+half)/m['size']*W); bl=lambda a,s:cv2.GaussianBlur(a.astype(np.float32),(0,0),s)
    def pn(n,b,o,seed): 
        g=np.random.default_rng(seed); q=np.zeros((n,n),np.float32)
        for i in range(o): q+=.55**i*cv2.resize(g.random((b*2**i+2,)*2).astype(np.float32),(n,n),interpolation=cv2.INTER_CUBIC)
        return (q-q.mean())/q.std()
    op=up(bl(m['open_'],2.5)); deep=up(bl(m['deep'],1.6)); paper=np.array([238,229,205],np.float32); im=np.tile(paper,(W,W,1)); tint=lambda mask,c,k: im*(1-(mask*k)[...,None])+np.array(c,np.float32)*(mask*k)[...,None]
    wood=np.clip(1-op*2.2,0,1); wood=(wood>.5).astype(np.float32); im=tint(bl(wood,2),(196,207,160),.62); edge=np.clip(bl(wood,2)-bl(wood,14),0,1); im=tint(edge,(120,140,85),.35)
    if m['pine'] is not None: im=tint(bl(((up(bl(m['pine'],12))>.55)&(wood>.5)).astype(np.float32),3),(160,186,140),.45)
    sw=up(bl(m['SW'],5)) if m['SW'] is not None else None
    if sw is not None: im=tint(bl((sw>.45).astype(np.float32),3),(178,204,204),.55)
    pond=None
    if m['SW'] is not None:
        d=m['deep'].copy(); d[(m['SW']>.35)]=0; pond=(up(bl(d,1.2))>.10).astype(np.float32); im=tint(bl(pond,1.5),(140,182,206),.95); 
        for w in(6,13,21): b=bl(pond,1); e=cv2.erode(pond,np.ones((w*2+1,)*2)); l=cv2.morphologyEx(e,cv2.MORPH_GRADIENT,np.ones((3,3))); im=tint(bl(l,.8),(80,130,165),.55)
        l=cv2.morphologyEx(pond,cv2.MORPH_GRADIENT,np.ones((7,7))); im=tint(bl(l,1),(50,95,135),.9)
    full=np.tile(paper,(N,N,1)); full[M:M+W,M:M+W]=im; I=Image.fromarray(np.uint8(np.clip(full,0,255))); d=ImageDraw.Draw(I)
    # contours
    H=bl(m['H'],2.2); step=.5 if k!='farm' else 1.0
    for i,l in enumerate(np.arange(math.floor(H.min()/step)*step,H.max(),step)):
        for c in find_contours(H,l):
            if len(c)<26: continue
            x,y=px(c[:,1]*m['size']/(H.shape[0]-1)-half,c[:,0]*m['size']/(H.shape[0]-1)-half); major=abs(l/step)%5<.01; d.line(list(zip(x,y)),fill=(176,128,84) if major else (201,164,122),width=6 if major else 3)
    rng=r
    for x,z,R,kind in m['thick']:          # thickets: close little strokes
        cx,cy=px(x,z); q=R/m['size']*W
        for _ in range(int(q*q/60)):
            a=rng.uniform(0,6.283); t=q*math.sqrt(rng.random())*(1+.22*math.sin(3*a+x)); u,v=cx+t*math.cos(a),cy+t*math.sin(a); d.line([(u,v+9),(u-6,v-6)],fill=(86,112,58),width=3); d.line([(u,v+9),(u+6,v-7)],fill=(86,112,58),width=3); d.line([(u,v+9),(u,v-10)],fill=(86,112,58),width=3)
    if sw is not None:
        for _ in range(520):
            x,y=rng.uniform(0,W,2); 
            if sw[int(y)-1,int(x)-1]<.55: continue
            u,v=x+M,y+M; d.line([(u-22,v),(u+22,v)],fill=(74,118,140),width=4)
            for q in(-10,0,10): d.line([(u+q*.7,v-3),(u+q*1.2,v-18)],fill=(74,118,140),width=4)
    if k=='pocomoke':
        c=[(-150,-150),(-128,-92),(-140,-20),(-176,60),(-230,130),(-275,215),(-300,250)]; from scipy.interpolate import splprep,splev; t,_=splprep(np.array(c,float).T,s=0); q=np.array(splev(np.linspace(0,1,200),t)); x,y=px(q[0],q[1]); d.line(list(zip(x,y)),fill=(62,112,150),width=8,joint='curve')
    for i,p in enumerate(m['paths']):
        x,y=px(p[:,0],p[:,1]); L=np.r_[0,np.cumsum(np.hypot(np.diff(x),np.diff(y)))]; s=0
        while s<L[-1]:
            t=np.linspace(s,min(s+(44 if i<3 else 26),L[-1]),6); d.line(list(zip(np.interp(t,L,x),np.interp(t,L,y))),fill=(70,54,44),width=11 if i<3 else 8); s+=62 if i<3 else 44
    F=font('tex-gyre/texgyrebonum-regular.otf',44); FI=font('tex-gyre/texgyrebonum-italic.otf',50); FB=font('tex-gyre/texgyrebonum-bold.otf',88); FM=font('tex-gyre/texgyrecursor-regular.otf',40); FG=font('tex-gyre/texgyrebonum-bold.otf',46); INK=(58,46,38)
    def text(x,z,s,f=FI,c=INK,rot=0,halo=True):
        u,v=px(x,z); b=f.getbbox(s); w,h=b[2]+30,b[3]+30; t=Image.new('RGBA',(w,h),(0,0,0,0)); q=ImageDraw.Draw(t); q.text((15,8),s,font=f,fill=c+(255,),stroke_width=7 if halo else 0,stroke_fill=(238,231,208,200)); t=t.rotate(rot,expand=True,resample=Image.BICUBIC); I.paste(t,(int(u-t.width/2),int(v-t.height/2)),t)
    if k=='farm':
        z=np.linspace(-half,half,200); x,y=px(128+1.5*np.sin(z*.03),z); d.line(list(zip(x,y)),fill=INK,width=5)
        for a,b in list(zip(x,y))[::4]: d.line([(a-11,b-11),(a+11,b+11)],fill=INK,width=5); d.line([(a-11,b+11),(a+11,b-11)],fill=INK,width=5)
        u,v=px(170,-46); d.rectangle([u-28,v-50,u+28,v+50],fill=INK); u,v=px(171,-32); d.ellipse([u-12,v-12,u+12,v+12],fill=INK); text(188,-66,'Barn'); text(66,6,'Field'); text(196,90,'Pasture'); text(-150,-6,'Ridge',rot=80); text(-40,46,'Ditch',f=font('tex-gyre/texgyrebonum-italic.otf',38),c=(60,105,140)); pass; T1='THE FARM'; sub='and adjoining woods'
    else:
        text(-196,-158,'Pond',c=(30,75,115)); text(-372,372,'Cypress swamp',c=(40,85,110),rot=-38); text(74,-6,'Cutover'); text(306,-196,'Old field'); text(-214,-352,'Cutover'); text(256,330,'Clearing',f=font('tex-gyre/texgyrebonum-italic.otf',40)); text(110,300,'Logging road',f=font('tex-gyre/texgyrebonum-italic.otf',38),rot=0); pass; T1='POCOMOKE WOODS'; sub='Worcester County, Maryland'
    # where you park and where the ladder stand is: big, solid, and never mistaken for anything else on the sheet
    FK=font('tex-gyre/texgyrebonum-bold.otf',50); PAPER_=(244,237,216); RED=(168,50,24)
    def tag(u,v,s,side=1):
        w=FK.getlength(s); x=u+58 if side>0 else u-58-w; d.text((x,v-34),s,font=FK,fill=RED,stroke_width=11,stroke_fill=PAPER_)
    u,v=px(0,0); d.ellipse([u-50,v-50,u+50,v+50],fill=PAPER_,outline=RED,width=9); d.polygon([(u,v-31),(u+29,v+20),(u-29,v+20)],fill=RED); tag(u,v,'Ladder stand',-1)
    P=(113,33) if k=='farm' else (74,268); u,v=px(*P); d.rounded_rectangle([u-48,v-48,u+48,v+48],14,fill=RED,outline=PAPER_,width=8); f=font('tex-gyre/texgyrebonum-bold.otf',76); d.text((u-f.getlength('P')/2,v-52),'P',font=f,fill=PAPER_); tag(u,v,'Park here',-1 if k=='farm' else 1)
    # grid, 100 yards a square
    g=100*.9144/m['size']*W; n=int(W/g); o=(W-n*g)/2
    for i in range(n+1): a=M+o+i*g; d.line([(a,M),(a,M+W)],fill=(120,120,130),width=2); d.line([(M,a),(M+W,a)],fill=(120,120,130),width=2)
    for i in range(n): a=M+o+(i+.5)*g; s='ABCDEFGHIJKLMN'[i]; w=FG.getlength(s); d.text((a-w/2,M-66),s,font=FG,fill=INK); s=str(i+1); w=FG.getlength(s); d.text((M-48-w/2,a-28),s,font=FG,fill=INK); d.text((M+W+48-w/2,a-28),s,font=FG,fill=INK)
    d.rectangle([M,M,M+W,M+W],outline=INK,width=7); d.rectangle([M-84,M-84,M+W+84,M+W+84],outline=INK,width=4)
    d.text((M-80,48),T1,font=FB,fill=INK); w=font('tex-gyre/texgyrebonum-italic.otf',56).getlength(sub); d.text((N-M+80-w,74),sub,font=font('tex-gyre/texgyrebonum-italic.otf',56),fill=INK)
    y=N-108; x0=M-60; 
    for i in range(2 if k=='farm' else 4): d.rectangle([x0+i*g/1,y,x0+(i+1)*g,y+18],fill=INK if i%2==0 else (238,229,205),outline=INK,width=4)
    for i in range(3 if k=='farm' else 5): s=str(i*100); d.text((x0+i*g-F.getlength(s)/2,y+22),s,font=F,fill=INK)
    d.text((x0+(2 if k=='farm' else 4)*g+34,y-18),'yards',font=FI,fill=INK); s='Contours every %s'%('3 feet' if k=='farm' else '1½ feet'); d.text((N-M+80-FI.getlength(s),y-14),s,font=FI,fill=INK)
    cx,cy=N/2+(360 if k!='farm' else 100),N-88; d.polygon([(cx,cy-66),(cx+22,cy+34),(cx,cy+12)],fill=INK); d.polygon([(cx,cy-66),(cx-22,cy+34),(cx,cy+12)],outline=INK,fill=(238,229,205),width=5); d.text((cx-20,cy+30),'N',font=F,fill=INK)
    a=np.asarray(I).astype(np.float32)/255; a=cv2.resize(a,(2048,2048),interpolation=cv2.INTER_AREA); Q=2048; lum=.97+.022*pn(Q,6,4,1)+.012*pn(Q,300,1,2); a*=lum[...,None]; Yy,Xx=np.mgrid[0:Q,0:Q]/Q
    for c,ax in((1/3,0),(2/3,0),(1/2,1)):        # folded and carried in a pocket
        q=(Xx if ax==0 else Yy)-c; a*=(1-.10*np.exp(-(q/.0011)**2)*(1+.4*pn(Q,60,1,7))+.05*np.exp(-((q-.004)/.004)**2)-.035*np.exp(-((q+.008)/.012)**2))[...,None]; w=np.exp(-(q/.0011)**2)*np.clip(pn(Q,90,2,int(c*100))-.7,0,1)[...]*.55; a=a*(1-w[...,None])+np.array([.95,.93,.87])*w[...,None]
    e=np.minimum.reduce([Xx,1-Xx,Yy,1-Yy]); a*=(1-.16*np.exp(-e/.018))[...,None]; 
    for i in range(5): x,y,s=r.random(),r.random(),r.uniform(.02,.06); ring=np.hypot(Xx-x,Yy-y); a*=(1-.045*np.exp(-((ring-s)/.004)**2)-.02*(ring<s))[...,None]
    cv2.imwrite(T+f'paper_{k}.png',cv2.cvtColor(np.uint8(np.clip(a,0,1)*255),cv2.COLOR_RGB2BGR),[cv2.IMWRITE_PNG_COMPRESSION,7]); print(k,M/N,W/N)
for k in('farm','pocomoke'): make(k)
