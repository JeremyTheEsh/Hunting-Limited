"""Putting a version where players' games can find it.

How updates work: update.pck holds everything that differs from the base game. It is cut into pieces, each named after its own fingerprint,
and the pieces sit in the "main" branch on GitHub beside version.json, which lists them in order. A player's game reads version.json on its start
screen, fetches only the pieces it doesn't have, checks the whole, swaps it in and restarts. So posting a version is one push to main.

NOTHING HERE GOES PUBLIC UNLESS post IS RUN WITH --approved, and that is only for after Jeremy has said yes to this version.
"""
import functools, hashlib, http.server, json, os, re, shutil, struct, threading, time
from hlcore import *

SITE = WORK / "site"                     # a copy of the main branch: what players' games see
POSTED_JSON = BASE / "posted.json"
NOTES = TOOLS / "whats-new.txt"
BIG = 262144                             # a file inside the pack this big gets a piece of its own
MOST = 16 << 20                          # no piece is bigger than this


# ---------------------------------------------------------------- the main branch
def site(refresh=True):
    if not (SITE / ".git").exists():
        say("   fetching the download page's files from GitHub (about 280 MB, only the first time)")
        make(WORK)
        git("clone", "--quiet", "--depth", "1", "--branch", "main", "--single-branch", GITHUB, str(SITE), where=WORK, secs=3600)
    elif refresh:
        git("fetch", "--quiet", "--depth", "1", "origin", "main", where=SITE, secs=3600)
        git("reset", "--quiet", "--hard", "FETCH_HEAD", where=SITE)
        git("clean", "-fdq", where=SITE)
    return SITE


def site_version():
    """version.json as it is on GitHub's main branch, whatever practice has done to the folder since."""
    site(refresh=False)
    return json.loads(git("show", "HEAD:version.json", where=SITE))


def posted_pack():
    """The update players have now, put back together from its pieces. Kept in work/posted."""
    j = None
    try:
        j = site_version()
        live = posted()
        if live["sha256"] != j["sha256"]:
            site(refresh=True)
            j = site_version()
    except Stop:
        raise
    except Exception:
        if j is None:
            raise
    to = make(WORK / "posted") / f"{j['version']}.pck"
    if to.exists() and digest(to) == j["sha256"]:
        return to
    b = bytearray()
    for name, n in j["pieces"]:
        p = SITE / "pieces" / name
        b += p.read_bytes() if p.exists() else web(LIVE + "pieces/" + name, 600)
    if hashlib.sha256(b).hexdigest() != j["sha256"]:
        raise Stop("The posted version didn't go back together. Delete work/site and try again")
    to.write_bytes(b)
    return to


# ---------------------------------------------------------------- cutting it up
def cut(b):
    """Where to cut. Cuts fall on the edges of the bigger files inside, so changing one thing leaves every other piece as it was."""
    f, listing = pack_files(b)
    cuts = {0, listing, len(b)}
    for off, n, _md5, _w in f.values():
        if n >= BIG:
            cuts |= {off, off + n}
    c = sorted(x for x in cuts if x <= len(b))
    out = []
    for x, y in zip(c, c[1:]):
        if out and y - x < 64:           # the padding between two files
            out[-1][1] = y
        else:
            out.append([x, y])
    r = []
    for x, y in out:
        while y - x > MOST:
            r.append((x, x + MOST))
            x += MOST
        r.append((x, y))
    return r


def lay_out(pck, folder, v, notes):
    """Writes the pieces and the lists that go with them into a copy of the main branch."""
    b = Path(pck).read_bytes()
    folder = Path(folder)
    for d in ("pieces", "versions"):
        (folder / d).mkdir(parents=True, exist_ok=True)
    pieces, keep, new = [], set(), 0
    for x, y in cut(b):
        d = b[x:y]
        h = hashlib.sha256(d).hexdigest()
        pieces.append([h, y - x])
        keep.add(h)
        q = folder / "pieces" / h
        if not q.exists():
            q.write_bytes(d)
            new += y - x
    for q in (folder / "pieces").iterdir():
        if q.name not in keep:
            q.unlink()
    if sum(n for _, n in pieces) != len(b):
        raise Stop("The pieces don't add up")
    j = json.dumps(dict(version=v, notes=notes, size=len(b), sha256=hashlib.sha256(b).hexdigest(), pieces=pieces), separators=(",", ":"))
    for q in ("version.json", f"versions/{v}.json"):
        (folder / q).write_bytes(j.encode())
    return len(pieces), new


# ---------------------------------------------------------------- notes
ROOM = (2, 62)                           # the start screen shows this many notes and cuts each off after this many letters (_notes() in scripts/updater.gd)


def notes(v):
    """What the start screen tells players is new. tools/whats-new.txt: the version, then one note on each line. Lines that start with # are skipped."""
    lines = [q.strip() for q in NOTES.read_text(encoding="utf-8").splitlines() if q.strip() and not q.startswith("#")] if NOTES.exists() else []
    if not lines or lines[0] != v or len(lines) < 2:
        raise Stop(f"Write what's new first, in tools/whats-new.txt: {v} on the first line, then one or two short notes on lines of their own, in words a player would use")
    long = [q for q in lines[1:] if len(q) > ROOM[1]]
    if len(lines) - 1 > ROOM[0] or long:
        raise Stop(f"The start screen has room for {ROOM[0]} notes of {ROOM[1]} letters each. In tools/whats-new.txt there " + (f"are {len(lines) - 1} notes" if len(lines) - 1 > ROOM[0] else "is one that's too long") + "".join(f"\n  {len(q)} letters: {q}" for q in long))
    return lines[1:]


# ---------------------------------------------------------------- a pretend download page
class _Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


def serve(folder):
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(_Quiet, directory=str(folder)))
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s, f"http://127.0.0.1:{s.server_address[1]}/"


def take_update(old, old_v, new_v, new_sha, address, label, secs=900):
    """Plays a player's part: a copy of the game on the old version looks at `address`, updates itself and restarts."""
    from hlbuild import player_base
    d = WORK / "practice"
    wipe(d)
    player_base(d)
    shutil.copyfile(old, d / "update.pck")
    player(["--", "--saves"], f"{label}-season", box="practice", folder=d)      # clicks through the save pages and leaves a season behind
    mine = saves_of("practice")
    mine = mine and mine / "season.json"
    if not mine or not mine.exists():
        raise Stop("Couldn't make a pretend season to carry through the update")
    season = mine.read_bytes()
    r = player(["--", "--version"], f"{label}-before", box="practice", fresh=False, folder=d)
    if f"running version {old_v}" not in r.text:
        raise Stop(f"The old version didn't start properly. See {r.log}")
    r = player(["--", f"--updates-from={address}", "--updates-go"], f"{label}-update", box="practice", fresh=False, folder=d, secs=secs)
    steps = [q for q in r.text.splitlines() if q.startswith(("updater:", "installed"))]
    for q in steps:
        say("   " + q)
    for _ in range(40):                  # the game restarts itself; let that second copy finish
        time.sleep(0.5)
        if not (mine.parent / "updated.json").exists():
            break
    time.sleep(2)
    bad = troubles(r.text)
    now = digest(d / "update.pck")
    if now != new_sha:
        bad.append("the file it ended up with isn't the new version")
    r = player(["--", "--version"], f"{label}-after", box="practice", fresh=False, folder=d)
    if f"running version {new_v}" not in r.text:
        bad.append(f"after updating it doesn't say it's version {new_v}")
    kept = d / "Previous update" / "version.txt"
    if not kept.exists() or kept.read_text().strip() != old_v:
        bad.append("the version before wasn't kept, so a player couldn't go back")
    if mine.read_bytes() != season:
        bad.append("the season changed")
    if bad:
        raise Stop("The update didn't go right:\n  " + "\n  ".join(bad))
    say(f"   {old_v} became {new_v}. It restarted, the season was untouched and the old version was kept")
    try:
        wipe(d)                          # nearly a gigabyte, and made again next time
    except Stop:
        pass


def _ready():
    v = version()
    up = PLAY / "update.pck"
    if not up.exists():
        raise Stop("Build it first:  python tools/hl.py build")
    return v, up, digest(up)


def onward(up, v, old, old_v):
    """Can players on the new version ever get the one after it? If not, no update could put that right. So it takes a pretend 9.9 here, which is really the version before."""
    page = WORK / "onward"
    wipe(page)
    lay_out(old, page, "9.9", ["Pretend"])
    shutil.copyfile(SITE / "versions" / f"{v}.json", page / "versions" / f"{v}.json")      # what it already has, as it will be on the real page
    s, address = serve(page)
    try:
        take_update(up, v, old_v, digest(old), address, "practice-onward")
    finally:
        s.shutdown()
    try:
        wipe(page)
    except Stop:
        pass


def practice():
    """Everything posting does, except making it public."""
    v, up, sha = _ready()
    say("1. Getting the download page as it is now")
    site(refresh=True)
    was = site_version()
    if not newer(v, was["version"]):
        raise Stop(f"Players already have {was['version']}, and this is {v}. Raise VERSION in scripts/main.gd, build and test again")
    words = notes(v)
    old = posted_pack()
    say(f"2. Cutting {v} into pieces")
    n, new = lay_out(up, SITE, v, words)
    shutil.copyfile(ROOT / "CREDITS.txt", SITE / "CREDITS.txt")
    say(f"   {n} pieces. Someone on {was['version']} would download {size(new)}")
    say("3. Updating a pretend player's game from a pretend download page on this computer")
    s, address = serve(SITE)
    try:
        take_update(old, was["version"], v, sha, address, "practice")
    finally:
        s.shutdown()
    say(f"4. Making sure players on {v} can get the version after it")
    onward(up, v, old, was["version"])
    (WORK / "practiced.json").write_text(json.dumps({"version": v, "build": sha, "from": was["version"], "download": new}))
    say(f"PRACTICE WENT WELL. What players would see on the start screen:\n   Version {v}")
    for q in words:
        say(f"   - {q}")
    say("Nothing has been posted. Show Jeremy, and only when he says yes:  python tools/hl.py post --approved")
    return 0


def _outgoing():
    """The commits that would go out with the source: [short name, title, author's address, committer's address]"""
    code, t = git("log", "origin/source..HEAD", "--format=%h%x09%s%x09%ae%x09%ce", check=False)
    if code:
        raise Stop("This copy doesn't know what's on GitHub. Run:  git fetch origin source")
    return [q.split("\t") for q in t.splitlines() if q.strip()]


def _source_troubles():
    """What stands in the way of posting the source."""
    import hlbuild
    wrong = []
    code, left = git("status", "--porcelain", check=False)
    if code == 0 and left:
        wrong.append("there are changes that aren't committed yet:\n      " + "\n      ".join(left.splitlines()[:12]))
    if git("rev-parse", "--abbrev-ref", "HEAD") != "source":
        wrong.append("this copy isn't on the branch called source")
    if not hlbuild.identity()[1]:
        wrong.append("commits would carry a real email address, or none. Set the stand-in address that HANDOFF.md gives (section 4)")
    real = [q for q in _outgoing() if not (hlbuild.safe(q[2]) and hlbuild.safe(q[3]))]
    if real:
        wrong.append("these commits carry an address that looks real, and it would be public for good:\n      " + "\n      ".join(f"{q[0]} {q[1]} ({q[2]})" for q in real[:8])
                     + "\n    Set the stand-in address (HANDOFF.md, section 4), then redo them:  git rebase origin/source --exec \"git commit --amend --no-edit --reset-author\"")
    return wrong


def post(args):
    """Makes the version public: main first, because that is what players' games look at, then the source."""
    import hlbuild, hltest
    if "source" in args:
        return post_source(args)
    v, up, sha = _ready()
    t = json.loads((WORK / "tested.json").read_text()) if (WORK / "tested.json").exists() else {}
    p = json.loads((WORK / "practiced.json").read_text()) if (WORK / "practiced.json").exists() else {}
    words = notes(v)
    wrong = []
    if t.get("build") != sha or not t.get("passed"):
        wrong.append("the full set of checks hasn't passed on this exact build (python tools/hl.py test)")
    try:
        laid = json.loads((SITE / "version.json").read_text(encoding="utf-8"))
    except OSError:
        laid = {}
    if p.get("build") != sha or p.get("version") != v:
        wrong.append("the practice update hasn't been done with this exact build (python tools/hl.py practice)")
    elif (laid.get("version"), laid.get("sha256"), laid.get("notes")) != (v, sha, words):
        wrong.append("what practice laid out isn't this version with these notes any more. Run it again (python tools/hl.py practice)")
    wrong += _source_troubles()
    if wrong:
        raise Stop("Not ready to post:\n  - " + "\n  - ".join(wrong))
    if "--approved" not in args:
        raise Stop(f"Ready, but not posted. Jeremy has to say yes to version {v} first. Then:  python tools/hl.py post --approved")
    say(f"1. Posting {v} to the download page (branch main)")
    for k in ("user.name", "user.email"):      # the same stand-in name and address as the source
        git("config", "--local", k, git("config", k), where=SITE)
    git("add", "-A", where=SITE)
    if git("status", "--porcelain", where=SITE):      # nothing to commit if an earlier try got this far
        git("commit", "--quiet", "-m", f"{GAME} {v}", where=SITE)
    git("push", "--quiet", "origin", "HEAD:main", where=SITE, secs=3600)
    say("2. Posting the source (branch source)")
    POSTED_JSON.write_bytes((json.dumps({"version": v, "pictures": hlbuild.prints()}, indent=0, sort_keys=True) + "\n").encode())
    git("add", "tools/base/posted.json")
    if git("status", "--porcelain"):
        git("commit", "--quiet", "-m", f"Source for {v}: {words[0]}")
    git("push", "--quiet", "origin", "HEAD:source", secs=3600)
    say("POSTED. GitHub takes a few minutes to show it. Check it for real with:  python tools/hl.py live")
    say("(If this ever stops halfway, run the same thing again. It carries on from there.)")
    return 0


def post_source(args):
    """Only the source and the notes, for the end of a session. Players notice nothing."""
    import hltest
    out = _outgoing()
    if not out:
        say("GitHub already has everything in this copy.")
        return 0
    wrong = _source_troubles() + hltest.check_files(False)[0]
    if wrong:
        raise Stop("Not ready to post the source:\n  - " + "\n  - ".join(wrong[:12]) + (f"\n  and {len(wrong) - 12} more like these" if len(wrong) > 12 else ""))
    files = git("diff", "--stat", "origin/source..HEAD").splitlines()
    say("These would go on the source branch, for anyone to read:")
    for q in out:
        say(f"   {q[0]} {q[1]}")
    for q in files[-40:]:
        say("   " + q.strip())
    if "--approved" not in args:
        raise Stop("Ready, but not posted. Show Jeremy this list, and when he says yes:  python tools/hl.py post source --approved")
    git("push", "--quiet", "origin", "HEAD:source", secs=3600)
    say("POSTED the source. Players' games don't look at this, so nothing changes for them.")
    return 0


def live():
    """Waits until GitHub hands out the new version, then updates a pretend player's game from the real page."""
    v, up, sha = _ready()
    p = json.loads((WORK / "practiced.json").read_text()) if (WORK / "practiced.json").exists() else {}
    say(f"Waiting for GitHub to hand out {v} ...")
    for _ in range(60):
        try:
            j = posted()
        except Exception:
            j = {}
        if j.get("version") == v:
            break
        time.sleep(15)
    else:
        raise Stop("After 15 minutes players' games would still see " + str(j.get("version", "nothing")) + ". Look at the main branch on GitHub")
    if j["sha256"] != sha:
        raise Stop("What's on GitHub isn't this build")
    old_v = p.get("from")
    old = WORK / "posted" / f"{old_v}.pck"
    if not old.exists():
        say(f"{v} is live. There's no older version here to update from, so that part was skipped")
        return 0
    take_update(old, old_v, v, sha, LIVE, "live", 1800)
    say(f"LIVE: players on {old_v} now get {v}")
    return 0
