# fs.py s words...   looks for sounds (CC0 and CC BY only)      fs.py g numbers...   fetches them into snd/fs/<number>.ogg
import re,subprocess,sys,html,os
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import RAW,curl
F=RAW+'/snd/fs/'; os.makedirs(F,exist_ok=True)
def get(u): return subprocess.run([curl(),'-sL','-m','60','-A','Mozilla/5.0',u],capture_output=True).stdout.decode('utf8','ignore')
if sys.argv[1]=='s':
    from urllib.parse import quote
    for q in sys.argv[2:]:
        t=get(f'https://freesound.org/search/?q={quote(q)}&f=license%3A%28%22Creative+Commons+0%22+OR+%22Attribution%22%29&s=Rating+%28highest+first%29'); print('==',q,len(t))
        for m in re.finditer(r'data-sound-id="(\d+)".*?data-title="([^"]*)"',t,re.S):
            seg=t[m.start():m.start()+1500]; d=re.search(r'data-duration="([\d.]+)"',seg); o=re.search(r'data-ogg="([^"]*)"',seg); print(m[1],html.unescape(m[2])[:70],d and d[1][:6],o and o[1].split('/')[-1])
else:
    for i in sys.argv[2:]:
        t=get(f'https://freesound.org/s/{i}/'); o=re.search(r'data-ogg="([^"]*)"',t) or re.search(r'(https://cdn\.freesound\.org/previews/[^"\']*-hq\.ogg)',t); l=re.search(r'creativecommons\.org/(licenses|publicdomain)/([a-z0-9-]+)',t); ti=re.search(r'<title>(.*?)</title>',t,re.S); 
        if not o: print(i,'no preview',len(t)); continue
        u=o[1].replace('-lq.','-hq.'); subprocess.run([curl(),'-sfL','-o',F+f'{i}.ogg',u]); print(i,l and l[2],html.unescape(ti[1]).strip()[:90],os.path.getsize(F+f'{i}.ogg') if os.path.exists(F+f'{i}.ogg') else 'x')
