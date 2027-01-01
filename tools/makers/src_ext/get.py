import json,sys,os,subprocess,concurrent.futures as cf
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import RAW,curl
# get.py <kind> <res> names... ; textures: diff,nor_gl,rough/arm ; models: gltf
def fetch(u,p):
    if os.path.exists(p) and os.path.getsize(p)>0: return
    os.makedirs(os.path.dirname(p),exist_ok=True); r=subprocess.run([curl(),'-sfL','--retry','3','-m','300','-o',p,u]); 
    if r.returncode: print('FAIL',u)
kind,res=sys.argv[1:3]; jobs=[]
for n in sys.argv[3:]:
    f=json.loads(subprocess.run([curl(),'-s','https://api.polyhaven.com/files/'+n],capture_output=True).stdout)
    if kind=='tex':
        for m in ('Diffuse','nor_gl','Rough','Displacement','AO'):
            if m in f: 
                r=f[m].get(res) or f[m]['1k']; jobs.append((r['jpg']['url'],RAW+f'/ph/{n}/{m}.jpg'))
    elif kind=='diff': jobs.append((f['Diffuse']['1k']['jpg']['url'],RAW+f'/prev/{n}.jpg'))
    else:
        g=f['gltf'][res]['gltf']; jobs.append((g['url'],RAW+f'/ph/{n}/{n}.gltf'))
        for k,v in g['include'].items(): jobs.append((v['url'],RAW+f'/ph/{n}/{k}'))
with cf.ThreadPoolExecutor(5) as e: list(e.map(lambda a:fetch(*a),jobs))
