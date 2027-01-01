"""Getting this computer ready, building the game, playing a build, and making the installer."""
import json, os, re, shutil, struct, sys, zipfile
from hlcore import *

POSTED = BASE / "posted.json"            # fingerprints of every picture as it was when the last version went out


# ---------------------------------------------------------------- getting ready
def setup():
    """Everything a fresh copy needs before it can be built or tested. Safe to run again."""
    if sys.version_info < (3, 9):
        raise Stop("This needs Python 3.9 or newer")
    make(WORK)
    free = shutil.disk_usage(ROOT).free
    if free < 5e9:
        say(f"  Careful: only {free / 1e9:.1f} GB free on this drive. Building and posting need about 5 GB")
    say("1. Godot, the engine")
    if os.environ.get("HL_GODOT"):
        say(f"   using {os.environ['HL_GODOT']}")
    else:
        zipped, name, want = ENGINES["windows" if WIN else "linux"]
        d = make(WORK / "godot")
        if not (d / name).exists():
            z = download(ENGINE_FROM + zipped, WORK / "downloads" / zipped, want, "sha512")
            with zipfile.ZipFile(z) as f:
                f.extractall(d)
            if not WIN:
                (d / name).chmod(0o755)
        say(f"   {name} is here")
    say("2. The program players already have")
    player_base(PLAY)
    say("   unpacked")
    say("3. Who your commits are from")
    mail, good = identity()
    say(f"   {mail or 'nobody yet'}" + ("" if good else ". Before the first commit, set the stand-in address that HANDOFF.md gives (section 4), because commits are public"))
    say("4. Preparing the pictures and sounds (the first time takes a few minutes)")
    import_()
    say("READY. Next:  python tools/hl.py build   then   python tools/hl.py test")
    return 0


def player_base(folder):
    """The two files that came with the installer and never change."""
    folder = make(folder)
    for name, p in (("base-0.3.pck", BASE_PACK), ("player-program.zip", BASE_PROGRAM)):
        if not p.exists() or digest(p) != BASE_SUMS[name]:
            raise Stop(f"tools/base/{name} is missing or damaged. Get it back with:  git checkout -- tools/base")
    exe = folder / f"{GAME}.exe"
    if not exe.exists() or digest(exe) != BASE_SUMS["program"]:
        with zipfile.ZipFile(BASE_PROGRAM) as z:
            exe.write_bytes(z.read(f"{GAME}.exe"))
    pck = folder / f"{GAME}.pck"
    if not pck.exists() or pck.stat().st_size != BASE_PACK.stat().st_size:
        shutil.copyfile(BASE_PACK, pck)
    return folder


def safe(mail):
    """Is this an address that can be public?"""
    return mail.endswith("@users.noreply.github.com") or mail.startswith("noreply@")


def identity():
    """Every commit carries a name and an email address that anyone can read. Returns the address, and whether it's safe to publish."""
    code, mail = git("config", "user.email", check=False)
    mail = mail if code == 0 else ""
    return mail, safe(mail)


def import_():
    r = godot(["--import"], "import", secs=5400)
    bad = [q for q in troubles(r.text)]
    if r.late or bad or not (ROOT / ".godot" / "global_script_class_cache.cfg").exists():
        raise Stop("Godot couldn't prepare the project:\n  " + "\n  ".join(bad[:8] or [f"see {r.log}"]))
    say(f"   done in {r.secs:.0f} s")


# ---------------------------------------------------------------- building
def prints():
    """A fingerprint for every picture and its import settings: {name inside the pack: fingerprint}"""
    out = {}
    for p in sorted(ROOT.glob("tex/*.import")) + sorted(ROOT.glob("fonts/*.import")):
        src = p.with_suffix("")
        m = re.search(r'^path(?:\.\w+)?="res://([^"]+)"', p.read_text(encoding="utf-8"), re.M)
        if m and src.exists():
            out[m.group(1)] = digest(src, "md5") + digest(p, "md5")
    return out


def settle(new, old):
    """Makes a new pack differ from the last posted one only where the game differs, so players download nothing they already have.

    Left alone it would differ for two other reasons. Godot packs the same picture a hair differently each time: a few dots in a hundred
    thousand, far too small to see. And Windows and Linux put the files in a different order. So every picture that hasn't been touched since
    the last version keeps the exact bytes players have, and the files are laid in the order they were in before, with new ones at the end."""
    was = json.loads(POSTED.read_text())["pictures"] if POSTED.exists() else {}
    now = prints()
    b = Path(new).read_bytes()
    o = Path(old).read_bytes()
    a, listed = pack_files(b)
    c, _ = pack_files(o)
    base, = struct.unpack_from("<Q", b, 24)
    out = bytearray(b[:base])
    listing = bytearray(b[listed:])
    kept = saved = 0
    for name in sorted(a, key=lambda n: (0, c[n][0]) if n in c else (1, a[n][0])):
        at, n, md5, where = a[name]
        data = b[at:at + n]
        if name in c and c[name][2] != md5 and c[name][1] == n and now.get(name) and now.get(name) == was.get(name):
            data = o[c[name][0]:c[name][0] + n]
            md5 = c[name][2]
            kept += 1
            saved += n
        struct.pack_into("<Q", listing, where - 16 - listed, len(out) - base)
        listing[where - listed:where - listed + 16] = bytes.fromhex(md5)
        out += data
        out += bytes(-(len(out) - base) % 16)
    struct.pack_into("<Q", out, 32, len(out))
    if len(out) != listed:               # the same files take the same room in any order, so anything else means Godot packs differently now
        raise Stop("the pack isn't laid out the way this expects")
    Path(new).write_bytes(out + listing)
    return kept, saved


def build():
    """Makes work/play: the game exactly as a player would have it, with this version in it."""
    import hlpost
    v = version()
    say(f"Building Hunting Limited {v}")
    say("1. Preparing anything that changed")
    import_()
    say("2. Packing everything that differs from the base game")
    player_base(PLAY)
    out = WORK / "update.pck"
    if out.exists():
        out.unlink()
    r = godot(["--export-patch", "Windows", out, "--patches", BASE_PACK], "export", secs=1800)
    bad = troubles(r.text)
    if not out.exists() or bad:
        raise Stop("Godot couldn't pack the game:\n  " + "\n  ".join(bad[:8] or [f"see {r.log}"]))
    say("3. Keeping everything that hasn't changed exactly as players have it")
    try:
        old = hlpost.posted_pack()
        kept, saved = settle(out, old)
        say(f"   {kept} pictures kept, which saves everyone a {size(saved)} download")
    except Exception as e:
        say(f"   Skipped ({str(e).splitlines()[0] if str(e) else type(e).__name__}). The build still works, but don't post this one: run build again when you're online")
    shutil.copyfile(out, PLAY / "update.pck")
    say("4. Starting it in the real Windows program")
    if not WIN and not WINE:
        say("   Skipped: this isn't Windows")
    else:
        r = player(["--", "--version"], "build-version")
        if f"running version {v}" not in r.text:
            raise Stop(f"The finished game didn't start properly. See {r.log}\n  " + "\n  ".join(troubles(r.text)[:6]))
        say(f"   it says it's version {v}")
    say(f"BUILT: work/play, update {size(out.stat().st_size)}, fingerprint {digest(out)[:16]}")
    try:
        p = hlpost.site_version()
        if p["version"] == v:
            same = digest(out) == p["sha256"]
            say("This is, byte for byte, the version players have now." if same else f"Version {v} is already posted and this build is different from it. If you changed the game on purpose, raise VERSION in scripts/main.gd before posting")
    except Exception:
        pass
    return 0


def _start(exe, env=None):
    """Opens the game and lets go of it, so it stays open after this is done."""
    subprocess.Popen([str(exe)], cwd=str(PLAY), env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     creationflags=subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP)


def by_hand(args):
    """Any of the game's own test switches, without going near the season on this computer."""
    window = "--window" in args
    args = [q for q in args if q not in ("--window", "--")]
    if not args:
        raise Stop("Say what to run, for example:  python tools/hl.py run --play=1 --stow      (add --window for anything that has to be drawn)")
    r = godot((["--"] if window else ["--fixed-fps", "60", "--"]) + args, "run", box="byhand", fresh=True, secs=3600, window=window)
    lines, skip = [], False              # the engine's own grumbling as it closes is left out
    for q in r.text.splitlines():
        skip = bool(HARMLESS.search(q)) or skip and q.strip().startswith(("at:", "GDScript backtrace", "["))
        if q.strip() and not skip:
            lines.append(q)
    for q in lines[-60:]:
        say(q[:400])
    say(f"({r.secs:.0f} s, code {r.code}. All of it is in {r.log.relative_to(ROOT).as_posix()})")
    return 0


def play(args):
    """Starts the build for someone to try. It uses a copy of the season on this computer, so nothing that happens counts."""
    if not (PLAY / "update.pck").exists():
        raise Stop("Nothing is built yet. Run:  python tools/hl.py build")
    exe = PLAY / f"{GAME}.exe"
    if not WIN:
        raise Stop("This one is for the Windows computer")
    if "--my-season" in args:
        say("Starting the build with your real season. What happens in it counts.")
        _start(exe)
        return 0
    env, saves = sandbox("try", fresh=False)
    mine = Path(os.environ.get("APPDATA", "")) / "Godot" / "app_userdata" / SAVES
    if "--keep" in args and saves.exists():
        say("Carrying on from the last try. Nothing here touches your real season.")
    else:
        make(saves)
        for p in [q for q in saves.iterdir() if q.is_file()]:
            p.unlink()
        for p in ([q for q in mine.iterdir() if q.is_file()] if mine.exists() else []):
            shutil.copyfile(p, saves / p.name)
        say("Starting the build with a copy of your season. Nothing you do in it touches the real one." if mine.exists() else "Starting the build. There's no season on this computer to copy, so it has one of its own.")
    _start(exe, env)
    return 0


# ---------------------------------------------------------------- the installer
def installer():
    """One file new players download. It installs the program, the base pack and the newest update together."""
    v = version()
    nsis = shutil.which("makensis") or next((p for p in (r"C:\Program Files (x86)\NSIS\makensis.exe", r"C:\Program Files\NSIS\makensis.exe") if os.path.exists(p)), None)
    if not nsis:
        raise Stop("This needs NSIS, a free installer maker:  winget install NSIS.NSIS")
    if not (PLAY / "update.pck").exists():
        raise Stop("Build the game first:  python tools/hl.py build")
    out = WORK / "Hunting-Limited-Setup.exe"
    env = dict(os.environ)
    r = run([nsis, "-V2", f"-DVER={v}", f"-DPROGRAM={PLAY / (GAME + '.exe')}", f"-DBASE={PLAY / (GAME + '.pck')}", f"-DUPDATE={PLAY / 'update.pck'}", f"-DOUT={out}", f"-DCREDITS={ROOT / 'CREDITS.txt'}", "setup.nsi"], "installer", env, 3600, cwd=TOOLS / "installer")
    if r.code or not out.exists():
        raise Stop("The installer didn't come out right:\n" + r.text[-1500:])
    say(f"MADE: work/{out.name}, {size(out.stat().st_size)}. Try it before offering it to anyone: it goes in %LOCALAPPDATA%\\Programs\\Hunting Limited and leaves seasons alone")
    return 0
