# Freesound search (CC0 / CC BY only) without needing the site's grid order: python3 fs4.py query...
import re,subprocess,sys,html
from urllib.parse import quote
import concurrent.futures as cf
from where import curl
G=lambda u:subprocess.run([curl(),'-sL','-m','60','-A','Mozilla/5.0',u],capture_output=True).stdout.decode('utf8','ignore')
def q1(q):
    t=G(f'https://freesound.org/search/?q={quote(q)}&f=license%3A%28%22Creative+Commons+0%22+OR+%22Attribution%22%29&s=Rating+%28highest+first%29'); o=[f'== {q} {len(t)}']
    for m in re.finditer(r'data-sound-id="(\d+)".*?data-title="([^"]*)"',t,re.S):
        s=t[m.start():m.start()+1500]; d=re.search(r'data-duration="([\d.]+)"',s); o.append(f'  {m[1]} {html.unescape(m[2])[:80]} {d and d[1][:6]}')
    return '\n'.join(o)
with cf.ThreadPoolExecutor(5) as e:
    for r in e.map(q1,sys.argv[1:]): print(r)
