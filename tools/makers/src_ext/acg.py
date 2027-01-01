import sys,os,subprocess,zipfile,concurrent.futures as cf
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import RAW,curl
# acg.py <res> ids...  -> acg2/<id>/*.jpg for 2K (tex2.py reads those), acgp/acg/<id>/*.jpg for 1K (props2_tex.py)
res=sys.argv[1]; A=RAW+('/acg2' if res=='2K' else '/acgp/acg'); os.makedirs(A,exist_ok=True)
def one(n):
    d=f'{A}/{n}'; z=f'{A}/{n}.zip'
    if not os.path.isdir(d):
        r=subprocess.run([curl(),'-sfL','--retry','3','-m','400','-o',z,f'https://ambientcg.com/get?file={n}_{res}-JPG.zip'])
        try:
            f=zipfile.ZipFile(z); os.makedirs(d)
            for i in f.namelist():
                b=os.path.basename(i)
                if b.lower().endswith(('.jpg','.png')) and 'NormalDX' not in b: open(f'{d}/{b}','wb').write(f.read(i))
            os.remove(z)
        except Exception as e: print('FAIL',n,r.returncode,e)
with cf.ThreadPoolExecutor(4) as e: list(e.map(one,sys.argv[2:]))
