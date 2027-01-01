"""Shared by all the tools: where things are, and how to run Godot or the finished game without touching anyone's real season.

Python 3.9 or newer, nothing else to install. Works on Windows and Linux. Nothing in the tools changes the game itself.
Everything they make goes in the folder "work", which Git and Godot both ignore. It can be deleted at any time.
"""
import hashlib, json, os, re, shutil, signal, ssl, struct, subprocess, sys, time, urllib.request, zipfile
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent                      # the Godot project: the top of the source branch
WORK = ROOT / "work"
BASE = TOOLS / "base"
WIN = os.name == "nt"
WINE = None if WIN else next((w for w in ("/usr/lib/wine/wine64", shutil.which("wine64"), shutil.which("wine")) if w and os.path.exists(w)), None)

REPO = "JeremyTheEsh/Hunting-Limited"
GITHUB = os.environ.get("HL_GITHUB", f"https://github.com/{REPO}.git")
LIVE = os.environ.get("HL_LIVE", f"https://raw.githubusercontent.com/{REPO}/main/")      # the same address as HOME in scripts/updater.gd
# (HL_GITHUB and HL_LIVE are only for rehearsing a whole release against a pretend GitHub: a bare Git folder, and a web server showing its main branch)
GAME = "Hunting Limited"                                      # what the installer calls the program on a player's computer
SAVES = "Whitetail - Evening Sit"                             # the game's first name. Its saves are still kept under it, so never change it in project.godot

# The engine, exactly as Godot's own page publishes it. Checked after downloading
GODOT = "4.5.1"
ENGINE_FROM = f"https://github.com/godotengine/godot/releases/download/{GODOT}-stable/"
ENGINES = {
    "windows": (f"Godot_v{GODOT}-stable_win64.exe.zip", f"Godot_v{GODOT}-stable_win64.exe",
                "ab84df90ead5a888530faaabe744a27678ef7635068883900174fae37f7fc6178d033b551d88963c7dc2466580915a582bbc79aca97c19085900655761f56a27"),
    "linux": (f"Godot_v{GODOT}-stable_linux.x86_64.zip", f"Godot_v{GODOT}-stable_linux.x86_64",
              "5bccbed65a94b82c7c319fdb15719ee8113a6e503976cc54e16f1c61fe95f3d74e5e40b8449b5bb89ff7f424574c20af01a4f5ef08b389e4dc338b245185b0b9"),
}
# What every player already has on his computer. These two never change (HANDOFF.md says why)
BASE_PACK = BASE / "base-0.3.pck"
BASE_PROGRAM = BASE / "player-program.zip"
BASE_SUMS = {"base-0.3.pck": "a522c163771ca5abbf095fee14a9b14ce741f02f28328f988c29aa4078990026", "player-program.zip": "0715d7a954cd57a955a1083ff195f5b7fff2ce30897440595ab9df617242da74", "program": "78ccc576e8f8bffd7ef6ad6f36ebd72a41e609a1052225a55b3407c96ea84065"}


# ---------------------------------------------------------------- saying things
class Stop(Exception):
    """Something the person running this has to know about. Printed without a page of Python."""


def say(*a):
    print(*a, flush=True)


def size(n):
    return f"{n/1e6:.1f} MB" if n >= 1e5 else f"{n/1e3:.0f} KB"


# ---------------------------------------------------------------- files
def make(d):
    """A folder inside work, made if it isn't there."""
    WORK.mkdir(exist_ok=True)
    for name, text in ((".gdignore", ""), (".gitignore", "*\n")):
        if not (WORK / name).exists():
            (WORK / name).write_text(text)
    d = Path(d)
    d.mkdir(parents=True, exist_ok=True)
    return d


def wipe(d):
    """Remove a folder inside work. Refuses anything else."""
    d = Path(d).resolve()
    if WORK.resolve() not in d.parents:
        raise Stop(f"Refusing to delete {d}: it is not inside the work folder")
    whole = "\\\\?\\" + str(d) if WIN else str(d)      # lets Windows handle very long names, which the engine's own cache has
    for go in range(6):                  # Windows holds on to a file for a moment after a program closes
        if not d.exists():
            return
        shutil.rmtree(whole, ignore_errors=True)
        if d.exists():
            time.sleep(0.5 * (go + 1))
    if d.exists():
        raise Stop(f"Couldn't clear {d}. Close the game (or anything else using that folder) and try again")


def digest(p, kind="sha256"):
    h = hashlib.new(kind)
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def web(url, secs=30):
    """The bytes at an address. Falls back on curl, which Windows has, if Python can't make the connection."""
    try:
        q = urllib.request.Request(url, headers={"User-Agent": "hunting-limited-tools", "Cache-Control": "no-cache"})
        with urllib.request.urlopen(q, timeout=secs) as r:
            return r.read()
    except (ssl.SSLError, urllib.error.URLError) as e:
        if isinstance(e, urllib.error.HTTPError) or not shutil.which("curl"):
            raise
        r = subprocess.run(["curl", "-fsSL", "--max-time", str(secs), url], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if r.returncode:
            raise
        return r.stdout


def download(url, to, want, kind="sha256", secs=1800):
    to = Path(to)
    if to.exists() and digest(to, kind) == want:
        return to
    make(to.parent)
    say(f"  downloading {to.name} ...")
    b = web(url, secs)
    if hashlib.new(kind, b).hexdigest() != want:
        raise Stop(f"{to.name} didn't come through whole (its checksum is wrong). Nothing was kept. Try again")
    part = to.with_name(to.name + ".part")
    part.write_bytes(b)
    part.replace(to)
    return to


def pack_files(b):
    """What is inside a Godot 4.5 .pck: {name: [where it starts, how long, md5, where its line in the list keeps the md5]}"""
    magic, ver, _a, _b, _c, _flags, base, at = struct.unpack_from("<4sIIIIIQQ", b, 0)
    if magic != b"GDPC" or ver != 3:
        raise Stop("That isn't a Godot 4.5 pack file")
    n, = struct.unpack_from("<I", b, at)
    p = at + 4
    out = {}
    for _ in range(n):
        ln, = struct.unpack_from("<I", b, p)
        p += 4
        name = bytes(b[p:p + ln]).rstrip(b"\0").decode("utf-8")
        p += ln
        off, sz = struct.unpack_from("<QQ", b, p)
        out[name] = [base + off, sz, bytes(b[p + 16:p + 32]).hex(), p + 16]
        p += 36
    return out, at


# ---------------------------------------------------------------- the version
def version():
    m = re.search(r'^const VERSION := "([0-9.]+)"', (ROOT / "scripts/main.gd").read_text(encoding="utf-8"), re.M)
    if not m:
        raise Stop("Can't find VERSION near the top of scripts/main.gd")
    return m.group(1)


def newer(a, b):
    x, y = ([int(q) for q in v.split(".")] for v in (a, b))
    n = max(len(x), len(y))
    return x + [0] * (n - len(x)) > y + [0] * (n - len(y))


def posted(secs=20):
    """version.json as players get it right now."""
    return json.loads(web(LIVE + "version.json?" + str(int(time.time())), secs))


# ---------------------------------------------------------------- running things
def engine():
    if os.environ.get("HL_GODOT"):
        return Path(os.environ["HL_GODOT"])
    p = WORK / "godot" / ENGINES["windows" if WIN else "linux"][1]
    if not p.exists():
        raise Stop("Godot isn't here yet. Run:  python tools/hl.py setup")
    return p


def sandbox(name, fresh=True):
    """A pretend user folder, so nothing run from here ever reads or changes the season on this computer.
    Gives back the environment to run with and the folder the game will keep its saves in."""
    d = WORK / "box" / name
    if fresh:
        wipe(d)
    make(d)
    env = dict(os.environ)
    if WIN:
        env["APPDATA"] = str(d)          # Godot looks here for user:// on Windows
        return env, d / "Godot" / "app_userdata" / SAVES
    for k in ("DATA", "CONFIG", "CACHE"):
        env[f"XDG_{k}_HOME"] = str(make(d / k.lower()))
    return env, d / "data" / "godot" / "app_userdata" / SAVES


class Ran:
    def __init__(self, code, text, secs, late, log):
        self.code, self.text, self.secs, self.late, self.log = code, text, secs, late, log


def _end(p):
    """Stop a program and anything it started."""
    if WIN:
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    try:
        p.wait(15)
    except subprocess.TimeoutExpired:
        p.kill()


def run(cmd, log, env=None, secs=120, cwd=None):
    """Run a program to the end or to its time limit. Everything it prints goes in work/logs/<log>.txt"""
    path = make(WORK / "logs") / (re.sub(r"[^A-Za-z0-9_.-]+", "-", log) + ".txt")
    t0 = time.time()
    late = False
    with open(path, "wb") as f:
        try:
            p = subprocess.Popen([str(c) for c in cmd], cwd=str(cwd or ROOT), env=env, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, start_new_session=not WIN)
        except OSError as e:
            raise Stop(f"Couldn't start {cmd[0]}: {e}")
        try:
            p.wait(secs)
        except subprocess.TimeoutExpired:
            late = True
            _end(p)
        except KeyboardInterrupt:
            _end(p)
            raise
    text = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", path.read_text(encoding="utf-8", errors="replace")).replace("\r\n", "\n")
    return Ran(p.returncode, text, time.time() - t0, late, path)


def windowed(cmd, env):
    """Pictures need a graphics card and a window. A Linux machine without a screen gets a pretend one."""
    if WIN or env.get("DISPLAY"):
        return cmd
    if not shutil.which("xvfb-run"):
        raise Stop("There's no screen here to draw on. On Linux install xvfb and Mesa's lavapipe driver, or do this on the Windows computer")
    env.setdefault("GALLIUM_OVERRIDE_CPU_CAPS", "avx")
    return ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24"] + cmd


def godot(args, log, box="godot", fresh=False, secs=120, window=False, sized="1280x720", extra_env=None):
    """Godot on this project, with the pretend user folder. Silent and without a window unless asked."""
    env, _ = sandbox(box, fresh)
    env.update(extra_env or {})
    cmd = [engine(), "--audio-driver", "Dummy", "--path", ROOT]
    cmd += ["--windowed", "--resolution", sized] if window else ["--headless"]
    cmd += list(args)
    return run(windowed(cmd, env) if window else cmd, log, env, secs)


PLAY = WORK / "play"                     # a copy of the game as a player has it


def player(args, log, box="player", fresh=True, secs=120, folder=None, window=False, sized="1280x720"):
    """The finished Windows game, run the way a player's computer runs it, with the pretend user folder."""
    folder = Path(folder or PLAY)
    exe = folder / f"{GAME}.exe"
    if not exe.exists():
        raise Stop("There's no finished copy to run yet. Run:  python tools/hl.py build")
    env, saves = sandbox(box, fresh)
    cmd = [exe, "--audio-driver", "Dummy"] + (["--windowed", "--resolution", sized] if window else ["--headless"]) + list(args)
    if not WIN:
        if not WINE:
            raise Stop("The finished game is a Windows program. On Linux this needs Wine")
        keep = {k: env[k] for k in ("DISPLAY", "XAUTHORITY", "LANG") if k in env}
        prefix = make(WORK / "box" / f"wine-{box}")
        env = dict(keep, HOME=str(prefix), PATH="/usr/local/bin:/usr/bin:/bin", WINEPREFIX=str(prefix), WINEDEBUG="-all", WINEDLLOVERRIDES="mscoree,mshtml=")
        cmd = [WINE] + cmd
        if fresh:
            for d in prefix.glob(f"drive_c/users/*/AppData/Roaming/Godot/app_userdata/{SAVES}"):
                wipe(d)
    return run(windowed(cmd, env) if window else cmd, log, env, secs, cwd=folder)


def saves_of(box):
    """Where the finished game keeps its saves when it runs in this box."""
    if WIN:
        return WORK / "box" / box / "Godot" / "app_userdata" / SAVES
    return next((WORK / "box" / f"wine-{box}").glob(f"drive_c/users/*/AppData/Roaming/Godot/app_userdata/{SAVES}"), None)


# ---------------------------------------------------------------- reading what came out
HARMLESS = re.compile(r"leaked|still in use at exit|PagedAllocator|ObjectDB instances|RID allocations|Pages in use", re.I)


def troubles(text):
    """Lines that mean something is broken: script mistakes, shader mistakes, the game's own WRONG lines."""
    out = []
    lines = text.split("\n")
    for i, s in enumerate(lines):
        bad = "SCRIPT ERROR" in s or "Parse Error" in s or "WRONG" in s or "SHADER ERROR" in s or "STOPPED EARLY" in s or s.startswith(("ERROR:", "FAIL", "handle_crash", "CrashHandlerException"))
        if not bad or HARMLESS.search(s):
            continue
        where = next((q.strip() for q in lines[i + 1:i + 3] if q.strip().startswith("at:")), "")
        q = (s.strip() + ("  " + where if where else ""))[:400]
        if q not in out:
            out.append(q)
    return out


def git(*a, where=None, check=True, secs=900):
    exe = shutil.which("git")
    if not exe:
        raise Stop("Git isn't installed. Get Git for Windows from git-scm.com, then close and reopen the Claude app")
    try:
        r = subprocess.run([exe, *a], cwd=str(where or ROOT), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, timeout=secs)
    except subprocess.TimeoutExpired:
        raise Stop(f"git {' '.join(a[:2])} was still going after {secs // 60} minutes and was stopped")
    text = r.stdout.decode("utf-8", "replace").rstrip()
    if check and r.returncode:
        raise Stop(f"git {' '.join(a[:2])} didn't work:\n{text[-1500:]}")
    return text if check else (r.returncode, text)
