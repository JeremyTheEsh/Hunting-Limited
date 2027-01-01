"""Where everything is. Every script here asks this file, so none of them cares which computer or folder it runs in.

GAME  the game, the folder with project.godot (two folders up)   change it with the environment variable HL_GAME
RAW   the free downloads the scripts read (work/raw)             HL_RAW
TMP   what one script leaves for the next (work/tmp)             HL_TMP
HERE  this folder

To try something without touching the finished game, point HL_GAME at a copy of its tex, data, snd and shaders folders."""
import functools,os,shutil,subprocess,sys
WIN=os.name=='nt'
if WIN: sys.stdout.reconfigure(encoding='utf-8',errors='replace')      # names of recordings can hold any letter
def _p(p): return os.path.abspath(os.path.expanduser(p)).replace('\\','/') if WIN else os.path.abspath(os.path.expanduser(p))
HERE=_p(os.path.dirname(os.path.abspath(__file__))); _work=_p(HERE+'/../../work')
GAME=_p(os.environ.get('HL_GAME') or HERE+'/../..'); RAW=_p(os.environ.get('HL_RAW') or _work+'/raw'); TMP=_p(os.environ.get('HL_TMP') or _work+'/tmp')
os.makedirs(TMP,exist_ok=True)
if os.path.isdir(_work): open(_work+'/.gdignore','a').close()      # keeps Godot from importing the downloads into the game

def tool(name,how):
    """an outside program, wherever this computer keeps it (.exe and .cmd are found too)"""
    return shutil.which(name) or sys.exit(f'This needs the program "{name}", which is not on this computer (or not on the PATH). {how}')
def curl(): return tool('curl','Windows 10 and later have it built in.')
def gltfpack(): return tool('gltfpack','Install Node.js, then run: npm install -g gltfpack@1.3.0')

def _built(src,name,flags,tail=()):
    """a small helper written in C: used if it is there, otherwise built into TMP if there is a C compiler"""
    for d in (TMP,os.path.dirname(HERE+'/'+src)):
        if os.path.isfile(d+'/'+name): return d+'/'+name
    cc=shutil.which('cc') or shutil.which('gcc') or shutil.which('clang'); cmd=[cc or 'gcc',*flags,'-o',TMP+'/'+name,HERE+'/'+src,*tail]
    if not cc: sys.exit(f'{name} has to be built first, and there is no C compiler on this computer. Install gcc (on Windows: w64devkit or MSYS2) and run this again, or build it by hand:\n  '+' '.join(f'"{c}"' if ' ' in c else c for c in cmd))
    print('building',name); subprocess.run(cmd,check=True); return TMP+'/'+name
def packer(): return _built('enc.c','enc.exe' if WIN else 'enc',['-O3','-w'])                   # packs sounds (QOA) for bank.bin and woods.bin
def rast():                                                                                     # draws plants for veg/
    return _built('veg/rast.c','rast.dll',['-O3','-ffast-math','-shared']) if WIN else _built('veg/rast.c','rast.so',['-O3','-march=native','-ffast-math','-shared','-fPIC'],['-lm'])

@functools.lru_cache(None)
def fontfile(*names):
    """a font by file name: in RAW/fonts, or where the system keeps its fonts"""
    for d in [RAW+'/fonts']+([os.environ.get('WINDIR','C:/Windows')+'/Fonts',os.environ.get('LOCALAPPDATA','')+'/Microsoft/Windows/Fonts'] if WIN else ['/usr/share/fonts','/usr/share/texmf/fonts','/usr/share/texlive/texmf-dist/fonts','/usr/local/share/fonts','/Library/Fonts',os.path.expanduser('~/.fonts'),os.path.expanduser('~/Library/Fonts')]):
        for a,_,fs in os.walk(d):
            for n in names:
                if n in fs: return os.path.join(a,n)
    sys.exit(f'The font {names[0]} is missing. Put the file in {RAW}/fonts (README.md says where to get it).')
def opensans(): return fontfile('OpenSans[wdth,wght].ttf','OpenSans-VariableFont_wdth,wght.ttf')
