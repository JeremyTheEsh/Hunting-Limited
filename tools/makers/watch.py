# Watch face and thermometer strip for the pocket kit
import math
from PIL import Image, ImageDraw, ImageFont
from where import GAME,opensans
T=GAME+'/tex/'; R=2048; C=R/2; cr=(228,224,200,255); im=Image.new('RGBA',(R,R),(10,11,10,255)); d=ImageDraw.Draw(im)
def font(s,w=700):
    f=ImageFont.truetype(opensans(),s); f.set_variation_by_axes([w,100]); return f
def put(t,ang,r,f,col):
    b=f.getbbox(t); a=math.radians(ang); d.text((C+math.sin(a)*r-(b[0]+b[2])/2,C-math.cos(a)*r-(b[1]+b[3])/2),t,font=f,fill=col)
for i in range(60):
    a=math.radians(i*6); big=i%5==0; r0=985; L=92 if big else 46; w=24 if big else 8
    d.line((C+math.sin(a)*r0,C-math.cos(a)*r0,C+math.sin(a)*(r0-L),C-math.cos(a)*(r0-L)),fill=cr,width=w)
d.polygon([(C,C-800),(C-52,C-884),(C+52,C-884)],fill=cr)
for h in range(1,13): put(str(h),h*30,690 if h not in(10,11,12) else 680,font(236,750),cr)
for h in range(13,25): put(str(h),(h-12)*30,455,font(82,600),(168,62,38,255))
d.ellipse((C-400,C-400,C+400,C+400),outline=(70,72,64,255),width=5)
im.resize((1024,1024),Image.LANCZOS).convert('RGB').save(T+'prop_watch.png')
# thermometer: 0 to 100 F, tube down the middle. Top and bottom 8% are plate
W,H=384,1536; t=Image.new('RGB',(W,H),(196,192,176)); d=ImageDraw.Draw(t); y=lambda f:H*(.90-.78*f/100)
for f in range(0,101,2):
    L=70 if f%10==0 else 38; d.line((W/2+42,y(f),W/2+42+L,y(f)),fill=(20,20,18),width=8 if f%10==0 else 4)
    if f%20==0: s=str(f); q=font(74,750); b=q.getbbox(s); d.text((W/2-52-(b[2]-b[0]),y(f)-(b[1]+b[3])/2),s,font=q,fill=(20,20,18))
q=font(66,750); d.text((W/2+60,30),'°F',font=q,fill=(150,30,20)); d.rectangle((4,4,W-5,H-5),outline=(60,58,50),width=8)
t.save(T+'prop_thermo.png')
