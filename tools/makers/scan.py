# Poly Haven scans (CC0) -> simplified meshes the game loads itself
import json,struct,numpy as np,cv2,subprocess,os,sys
from where import GAME,RAW,TMP,curl,gltfpack
X=RAW+'/ph/'; T=GAME+'/tex/'; D=GAME+'/data/'; W=TMP+'/scan/'; os.makedirs(W,exist_ok=True)
def get(n,key,res='1k'):
    p=f'{X}{n}/{key}.png'
    if not os.path.exists(p):
        f=json.loads(subprocess.run([curl(),'-s','https://api.polyhaven.com/files/'+n],capture_output=True).stdout)[key]; f=(f.get(res) or f['1k']); f=f.get('png') or f['jpg']; subprocess.run([curl(),'-sfL','-o',p,f['url']],check=True)
    return cv2.imread(p,-1)
CT={5120:'b',5121:'B',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def glb(p):
    b=open(p,'rb').read(); n=struct.unpack_from('<I',b,12)[0]; j=json.loads(b[20:20+n]); bn=b[28+n:]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); c=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',dt.itemsize*c)
        raw=np.frombuffer(bn,np.uint8,(a['count']-1)*st+dt.itemsize*c,o); q=np.lib.stride_tricks.as_strided(raw,(a['count'],dt.itemsize*c),(st,1)).copy(); r=q.reshape(-1).view(dt).reshape(a['count'],c)
        if a.get('normalized'): r=r.astype(np.float32)/np.iinfo(dt).max
        return r
    out={}
    for nd in j['nodes']:
        if 'mesh' not in nd: continue
        P=[];N=[];U=[];I=[];M=[];k=0
        for pr in j['meshes'][nd['mesh']]['primitives']:
            at=pr['attributes']; p=acc(at['POSITION']).astype(np.float32); s=np.array(nd.get('scale',[1,1,1]),np.float32); t=np.array(nd.get('translation',[0,0,0]),np.float32); P.append(p*s+t); N.append(acc(at['NORMAL']).astype(np.float32)); U.append(acc(at['TEXCOORD_0']).astype(np.float32)); i=acc(pr['indices']).reshape(-1).astype(np.int64)+k; I.append(i); k+=len(p)
        out[nd.get('name') or j['meshes'][nd['mesh']].get('name','m')]=(np.vstack(P),np.vstack(N),np.vstack(U),np.concatenate(I))
    return out
blob=bytearray(); meta={}
def add(name,m,sink=0.,scale=1.,turn=None):
    p,n,u,i=m; p=p.copy()
    if turn is not None: p=p@turn.T; n=n@turn.T
    lo=p.min(0); hi=p.max(0); b=p[p[:,1]<lo[1]+.12*(hi[1]-lo[1])]; c=b.mean(0) if sink==0 else (lo+hi)/2; p-=[c[0],lo[1]+sink,c[2]]; p*=scale; n=n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-9)
    i=i.reshape(-1,3)[:,[0,2,1]].reshape(-1)       # Godot winds the other way
    h=max(p[:,1].max(),.01); col=np.stack([np.clip(p[:,1]/h,0,1)**1.5,np.ones(len(p)),np.ones(len(p)),np.ones(len(p))],1); e=dict(nv=len(p),ni=len(i),r=round(float(np.hypot(p[:,0],p[:,2]).max()),2),h=round(float(h),2))
    for k,x in dict(v=p,n=n,u=u,c=col).items(): e[k]=len(blob); blob.extend(np.asarray(x).astype('<f4').tobytes())
    e['i']=len(blob); blob.extend(i.astype('<i4').tobytes()); meta[name]=e; print(name,len(p),len(i)//3,e['r'],e['h'])
def pack(n,si,tag,extra=()):
    o=f'{W}{n}_{tag}.glb'; subprocess.run([gltfpack(),'-i',f'{X}{n}/{n}.gltf','-o',o,'-noq','-kn','-km','-si',str(si),'-vpf','-vtf','-vnf',*extra],check=True,capture_output=True); return glb(o)
def tex(n,tag,sat=1.,gain=1.,tint=(1,1,1),alpha=None,sz=1024):
    d=[f for f in os.listdir(f'{X}{n}/textures') if 'diff' in f][0]; b=f'{X}{n}/textures/'; c=cv2.imread(b+d).astype(np.float32)/255; l=(c@np.array([.114,.587,.299],np.float32))[...,None]; c=np.clip((l+(c-l)*sat)*gain*np.array(tint[::-1],np.float32),0,1)
    nr=cv2.imread(b+d.replace('_diff_','_nor_gl_')).astype(np.float32)/255; arm=cv2.imread(b+d.replace('_diff_','_arm_')) if os.path.exists(b+d.replace('_diff_','_arm_')) else np.full_like(cv2.imread(b+d),225); arm=arm.astype(np.float32)/255; ao=arm[...,2:]; c*=.45+.55*ao
    if alpha:
        a=get(n,alpha); a=a if a.ndim==2 else a[...,0]; a=a.astype(np.float32)/(65535 if a.dtype==np.uint16 else 255); a=cv2.resize(a,c.shape[1::-1]); m=(a>.4).astype(np.float32); o=c
        for s in(2,6,20): w=cv2.GaussianBlur(m,(0,0),s)[...,None]; bl=cv2.GaussianBlur(c*m[...,None],(0,0),s)/np.maximum(w,1e-4); o=np.where(m[...,None]>0,c,bl) if s==2 else np.where((m[...,None]>0)|(cv2.GaussianBlur(m,(0,0),s/3)[...,None]>.02),o,bl)
        c=np.dstack([o,a])
    cv2.imwrite(f'{T}s_{tag}.png',np.uint8(np.clip(cv2.resize(c,(sz,sz),interpolation=cv2.INTER_AREA),0,1)*255+.5)); cv2.imwrite(f'{T}s_{tag}_n.png',np.uint8(cv2.resize(np.dstack([arm[...,1],nr[...,1],nr[...,2]]),(sz,sz),interpolation=cv2.INTER_AREA)*255+.5))
tex('shrub_02','brush',.55,1.05,(1.12,.92,.74),'Alpha'); tex('shrub_04','sprig',.55,1.05,(1.18,.86,.62),'Alpha'); tex('searsia_lucida','honey',.45,.85,(1.06,1.0,.80),'Alpha')
tex('dead_tree_trunk_02','log2',.8,.85); tex('dead_tree_trunk','log1',.8,.9); tex('tree_stump_01','stump',.8,.8); tex('rock_moss_set_02','rock2',.55,.72,(1,1,.98)); tex('rock_moss_set_01','rock1',.5,.72,(1,1,.97)); tex('dry_branches_medium_01','stick',.8,.75,sz=512)
for lod,q in(('n',.45),('f',.10)):
    a=pack('shrub_02',q,lod,('-sa','-sp') if lod=='f' else ()); [add(f'brush{k}_{lod}',a[x]) for k,x in enumerate(sorted(a))]
    a=pack('searsia_lucida',q*.42,lod,('-sa','-sp') if lod=='f' else ()); L=[x for x in sorted(a) if x[15] in 'efg']; [add(f'honey{k}_{lod}',a[x]) for k,x in enumerate(L)]
a=pack('shrub_04',.35,'n')
p,n,u,i=list(a.values())[0]; xs=p[:,0]; f=i.reshape(-1,3); lab=cv2.connectedComponents if 0 else None
from sklearn.cluster import KMeans
cx=p[f].mean(1); km=KMeans(4,n_init=5,random_state=1).fit(cx[:,[0]]); 
for k in range(4):
    g=f[km.labels_==k]; v,inv=np.unique(g.reshape(-1),return_inverse=True); add(f'sprig{k}_n',(p[v],n[v],u[v],inv),scale=1.5)
for n,t,s,sink in(('dead_tree_trunk_02','log2',.055,.10),('dead_tree_trunk','log1',.04,.03),('tree_stump_01','stump',.12,.16)):
    a=pack(n,s,'n'); add(f'{t}_n',list(a.values())[0],sink); a=pack(n,s*.2,'f'); add(f'{t}_f',list(a.values())[0],sink)
for n,t in(('rock_moss_set_02','rock2'),('rock_moss_set_01','rock1')):
    for lod,q in(('n',.22),('f',.04)):
        a=pack(n,q,lod); [add(f'{t}_{k}_{lod}',a[x],.12) for k,x in enumerate(sorted(a))]
a=pack('dry_branches_medium_01',.16,'n'); [add(f'stick{k}_n',a[x],.01) for k,x in enumerate(sorted(a))]
open(D+'scan.bin','wb').write(blob); json.dump(meta,open(D+'scan.json','w')); print(len(blob)/1e6,'MB')
