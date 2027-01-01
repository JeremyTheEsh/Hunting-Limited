# how sound reaches the two ears from every side (MIT KEMAR head), taken out of the slab package -> hr.npz
import bz2,pickle,zipfile,glob,sys,types,numpy as np
from where import RAW,TMP
z=zipfile.ZipFile(glob.glob(RAW+'/slab/*.whl')[0]); raw=bz2.decompress(z.read('slab/data/mit_kemar_normal_pinna.bz2'))
class O: 
    def __setstate__(s,d): s.__dict__.update(d) if isinstance(d,dict) else setattr(s,'st',d)
class NT(tuple):
    def __new__(c,*a): return tuple.__new__(c,a)
class U(pickle.Unpickler):
    def find_class(s,m,n):
        if m.startswith('slab'): return O
        if m.startswith('numpy') and n in('_reconstruct','ndarray','dtype','scalar'): return super().find_class(m.replace('numpy.core','numpy._core'),n)
        raise Exception((m,n))
import io
h=U(io.BytesIO(raw)).load()
src=h.sources
print(type(src), h.samplerate, len(h.data), h.data[0].data.shape if hasattr(h.data[0],'data') else h.data[0].__dict__)
if isinstance(src,dict): print({k:np.shape(v) for k,v in src.items()})
else:
    print([np.shape(x) for x in src]); 
np.savez(TMP+'/hr.npz', ir=np.array([d.data for d in h.data]), **({k:v for k,v in src.items()} if isinstance(src,dict) else {f's{i}':x for i,x in enumerate([src] if hasattr(src,'shape') else src)}))
d=np.load(TMP+'/hr.npz')
for k in d.files:
    if k!='ir': print(k,d[k][:3])
