# sounds.py writes its bank unpacked. This keeps that one (bank_raw, which sounds3.py to sounds5.py measure loudness against) and packs it
import json,struct,subprocess
from where import GAME,TMP,packer
S=GAME+'/snd/'; import os,shutil
if not os.path.exists(TMP+'/bank_raw.bin'): shutil.move(S+'bank.bin',TMP+'/bank_raw.bin'); shutil.copy(S+'bank.json',TMP+'/bank_raw.json')
b=open(TMP+'/bank_raw.bin','rb').read(); j=json.load(open(TMP+'/bank_raw.json')); inp=bytearray(); cnt=[]
for k,m in j['sounds'].items():
    c=m['nv']*m['naz']*len(m['els']); cnt.append((k,c)); sz=m['n']*4
    for i in range(c): o=m['off']+i*sz; inp+=struct.pack('<i',m['n'])+b[o:o+sz]
out=subprocess.run([packer()],input=bytes(inp),stdout=subprocess.PIPE,check=True).stdout; p=0; res=bytearray()
for k,c in cnt:
    m=j['sounds'][k]; m['off']=len(res)
    for i in range(c): n,=struct.unpack_from('<i',out,p); res+=out[p+4:p+4+n]; p+=4+n; m['sz']=n
open(S+'bank.bin','wb').write(res); json.dump(j,open(S+'bank.json','w')); print(len(res)/1e6)
