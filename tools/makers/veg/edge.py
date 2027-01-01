# A real wood's edge for the farm: shrubs and saplings first, then small trees, then the tall ones behind. Only out past where
# you shoot, so nothing changes around the stand. Starts from the farm as first planted (farm_*_13), so it can be run again
import numpy as np, json, gzip, shutil, os, sys
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import GAME,HERE
from PIL import Image; from scipy.ndimage import distance_transform_edt as edt
D=GAME+'/data/'; B=HERE+'/veg/'
for f in ('farm.json','farm_p.bin'):
    if not os.path.exists(B+f+'_13'): shutil.copy(D+f,B+f+'_13')
j=json.load(open(B+'farm.json_13')); raw=gzip.decompress(open(B+'farm_p.bin_13','rb').read()); half=j['size']/2; names=j['names']; g=np.array(j['groups']).reshape(-1,5)
rec=np.frombuffer(raw,dtype=np.dtype([('x','<i2'),('z','<i2'),('s','u1'),('r','u1')])); kind=np.zeros(len(rec),int)
for k,_,_,a,c in g: kind[a:a+c]=k
sp=np.asarray(Image.open(GAME+'/tex/splat_farm.png').convert('RGB')).astype(float)/255; n=sp.shape[0]; px=j['size']/n; field=sp[...,2]>.5
inwood=edt(~field)*px; R=np.random.default_rng(77); P=np.c_[rec['x']/50.,rec['z']/50.]
rt=np.vstack([np.array(q['pts'])[:,:2] for q in j['routes']]); trees=P[[names[k].rstrip('0123456789') in('pine','oak','pole','slim','cyp','holly') for k in kind]]
from scipy.spatial import cKDTree; Tr=cKDTree(rt); Tt=cKDTree(trees); add=[]; kept=[np.array([1e9,1e9])]
def at(a,x,z): return a[min(n-1,max(0,int((z+half)/px))),min(n-1,max(0,int((x+half)/px)))]
def sow(want,lo,hi,kinds,gap,big,clump):
    global kept
    c=0; tries=0; cen=[]
    while c<want and tries<want*220:
        tries+=1
        if cen and R.random()<clump: q=cen[R.integers(len(cen))]; x,z=q+R.normal(0,3.2,2)
        else: x,z=R.uniform(-half+6,half-6,2)
        d=at(inwood,x,z)
        if not lo<=d<=hi or x*x+z*z<66**2 or Tr.query((x,z))[0]<2.4 or (z*z<18**2 and 0<x<130) : continue
        if abs(x-(128+1.5*np.sin(z*.03)))<2 or (abs(x-172)<16 and abs(z+44)<24): continue
        if Tt.query((x,z))[0]<gap or cKDTree(np.array(kept)).query((x,z))[0]<gap*.7: continue
        nm=kinds[R.integers(len(kinds))]; s=R.uniform(*big); add.append((names.index(nm),x,z,s,R.integers(256))); kept.append(np.array([x,z])); c+=1
        if R.random()<.35: cen.append(np.array([x,z]))
    print(want,c)
have=lambda *q:[k for k in q if k in names]
sow(620,.5,8,have('gum0','gum0','gum1','ypine0','ypine1','brush0','brush1','brush2','honey0','briar0'),1.0,(.75,1.35),.62)
sow(330,2,13,have('gum1','gum1','gum0','ypine2','holly0','slim1','slim1'),1.6,(.8,1.35),.45)
sow(190,5,20,have('slim0','slim1','oak2','oak1','pine3','pole1','pole0'),2.4,(.8,1.15),.25)
# seam: broom sedge and weeds over the line where the field meets the woods, away from the stand
if 1:
    a0=len(add); sow(520,.02,1.6,have('sedge0','sedge1','sedge0','sprig0','sprig2','briar0','brush0'),.55,(.75,1.35),.70)
allk=np.r_[kind,[a[0] for a in add]].astype(int); X=np.r_[P[:,0],[a[1] for a in add]]; Z=np.r_[P[:,1],[a[2] for a in add]]; S=np.r_[rec['s'],[int(round((a[3]-.2)/.01)) for a in add]]; Ro=np.r_[rec['r'],[a[4] for a in add]]
cx=np.floor((X+half)/32).astype(int); cz=np.floor((Z+half)/32).astype(int); o=np.lexsort((cz,cx,allk)); out=np.zeros(len(o),rec.dtype); out['x']=np.round(X[o]*50); out['z']=np.round(Z[o]*50); out['s']=np.clip(S[o],0,255); out['r']=Ro[o]
G=[]; key=np.c_[allk,cx,cz][o]; ch=np.r_[0,np.flatnonzero((np.diff(key,axis=0)!=0).any(1))+1,len(o)]
for a,b in zip(ch,ch[1:]): G+=[int(key[a,0]),int(key[a,1]),int(key[a,2]),int(a),int(b-a)]
j['groups']=G; json.dump(j,open(D+'farm.json','w'),separators=(',',':')); open(D+'farm_p.bin','wb').write(gzip.compress(out.tobytes(),9)); print(len(rec),'->',len(o))
