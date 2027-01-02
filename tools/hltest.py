"""The checks. Every one runs with a pretend user folder, so the season on this computer is never touched."""
import json, re, socket, subprocess, time
from hlcore import *

SKIP_DIRS = {".git", ".godot", "work", ".claude"}
# The kinds of files this project has. Anything else is refused until someone has looked at it: a photo, a video or a recording is the likeliest way
# for something personal to slip in. If a new kind really belongs here, add its ending.
WORDS = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".cfg", ".godot", ".md", ".py", ".txt", ".json", ".json_13", ".nsi", ".import", ".uid", ".c", ".h"}
OTHER = {".png", ".wav", ".bin", ".bin_13", ".woff2", ".pck", ".zip", ".ico", ".bmp"}
PLAIN_NAMES = {".gitignore", ".gitattributes", ".gdignore"}


# ---------------------------------------------------------------- checks done here, without Godot
def _tracked():
    """Every file that is, or would be, on GitHub."""
    code, t = git("ls-files", "--cached", "--others", "--exclude-standard", "-z", check=False)
    if code == 0:
        return [ROOT / q for q in t.split("\0") if q and (ROOT / q).is_file()]
    return [p for p in ROOT.rglob("*") if p.is_file() and not SKIP_DIRS & set(p.relative_to(ROOT).parts)]


PRIVATE = [
    (re.compile(rb"(?:[A-Za-z]:|/mnt/[a-z]|(?<![\w.])/[a-z])[\\/]+Users[\\/]+(?!Public|<|YOU|name\b)[^\\/\s\"'<>]+", re.I), "a Windows user folder"),
    (re.compile(rb"(?<![\w./])/(?:home|Users)/(?!<)[a-z][\w.-]+", re.I), "somebody's home folder"),
    (re.compile(rb"[\w.+-]+@(?!users\.noreply\.github\.com|np\.)[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,}\b(?<!\.png)(?<!\.gd)", re.I), "an email address"),
    (re.compile(rb"(?:ghp|gho|github_pat|sk-ant|AKIA)[_A-Za-z0-9-]{16,}"), "a password or key"),
]
PHONE = re.compile(rb"(?<![\d.,/-])(?:\+?1[ .-])?\(?\d{3}\)?[ .-]\d{3}[ .-]\d{4}(?![\d.,/-])")


def check_files(quick):
    """Nothing personal, nothing damaged, nothing too big for GitHub."""
    bad, n = [], 0
    for p in _tracked():
        rel = p.relative_to(ROOT).as_posix()
        end = p.suffix.lower()
        sz = p.stat().st_size
        n += 1
        if sz > 95e6:
            bad.append(f"{rel} is {size(sz)}. GitHub refuses anything over 100 MB")
        if re.search(r"(^|/)(hunt_log.*\.txt|season(_\d+)?\.json|settings\.cfg)$", rel):
            bad.append(f"{rel} looks like somebody's own hunting record. It must not go on GitHub")
        if end in OTHER:
            continue
        if end not in WORDS and p.name not in PLAIN_NAMES:
            bad.append(f"{rel} is a kind of file this project doesn't have. Is it personal? If it really belongs here, add its ending to the list in tools/hltest.py")
        b = p.read_bytes()
        if b"\r\n" in b and end in WORDS:
            bad.append(f"{rel} has Windows line endings. Save it with plain \\n ones, or the next update makes players download it again for nothing")
        if sz > 3e6 or rel == "tools/hltest.py" or end in (".json", ".json_13") and "gd/" not in rel:      # long lists of numbers
            continue
        looks = PRIVATE + ([(PHONE, "a phone number")] if end in (".md", ".txt", ".gd", ".py", ".nsi", "") else [])
        for look, what in looks:
            for m in list(look.finditer(b))[:3]:
                bad.append(f"{rel} has {what} in it: {m.group(0).decode('utf-8', 'replace')}")
    if (ROOT / "CREDITS.txt").read_bytes() != (ROOT / "data/credits.txt").read_bytes():
        bad.append("CREDITS.txt and data/credits.txt (the game's Credits page) don't say the same. Copy the newer one over the other")
    for name, p in (("base-0.3.pck", BASE_PACK), ("player-program.zip", BASE_PROGRAM)):
        if not p.exists() or digest(p) != BASE_SUMS[name]:
            bad.append(f"tools/base/{name} is missing or changed. Players have the original, so get it back from Git: git checkout -- tools/base")
    return bad, f"{n} files looked at"


# ---------------------------------------------------------------- checks the game does itself
# name, what it shows, switches after the --, seconds allowed, words that have to be in what it prints
GAME_CHECKS = [
    ("saves", "every button on the save pages, and walking speeds", "--saves", 120, ["made the first save", "deleted:", "both: 0.4"]),
    ("days", "mornings, evenings, tags, a new season, an old save", "--days", 120, ["closed true", "next season", "saved and read back", "L after 5.2 s in red"]),
    ("cameras", "four trail cameras, none hung, the same four on both properties", "--fourcams", 180, ["ok    taken down, it is back in the pack"]),
    ("trails", "deer trails are laid soundly on the farm", "--trails={out}", 240, ["beds"]),
    ("gear", "what your hands may and may not do", "--play=1 --gear", 120, ["ok    bow back on the hook"]),
    ("ladder", "nothing stays in your hands on the ladder", "--play=1 --stow", 120, ["bow, got there stand"]),
    ("climber", "carrying, climbing with and packing up the climber", "--play=1 --walk --climber --cfg-stand=1", 120, ["sitting, bow in hand true", "on foot, climber packed true"]),
    ("chase", "bucks run does past you and both get away clean", "--play=1 --chase=4", 240, [" 4  "]),
]
SCRIPT_CHECKS = [
    ("scripts", "every script, scene and shader file loads", "scripts", 120, ["ok     "]),
    ("deer", "the deer: family, every gait, bedding, hits, falling", "deer", 180, ["ALL GOOD"]),
    ("calls", "who comes to rattling and a doe bleat, and what becomes of mock scrapes", "calls", 240, ["ALL GOOD"]),
    ("stands", "the four stands and blinds go up, in, out, down and into the save", "stands", 240, ["ALL GOOD"]),
    ("bike", "the e-bike rides soundly, and deer let it roll by but not stop", "bike", 240, ["ALL GOOD"]),
    ("tacks", "reflector tacks go in, out and into the save, and a stand is quiet", "tacks", 240, ["ALL GOOD"]),
    ("signs", "sign stays put, and the trail cameras only show what they could have seen", "signs", 240, ["ALL GOOD"]),
    ("antlers", "antlers are the right size and big ones stay rare", "antlers", 240, ["a 170 is a legend"]),
]
HUNTS = [("hunt-farm", "a whole evening on the farm, walked in and hunted by the computer", "--play=1 --walk --season --seed=84 --max=45"),
         ("hunt-pocomoke", "a whole evening in Pocomoke woods", "--play=1 --season --seed=7 --max=45 --map=pocomoke")]


def judge(r, must):
    bad = troubles(r.text)
    if r.late:
        bad.append(f"ran out of time after {r.secs:.0f} s")
    elif r.code not in (0, None) and not bad:
        bad.append(f"ended badly (code {r.code})")
    if not bad:
        bad += [f"never printed '{m}'" for m in must if m not in r.text]
    return bad


def check_game(name, flags, secs, must):
    out = make(WORK / "logs" / "trails")
    r = godot(["--fixed-fps", "60", "--"] + [q.replace("{out}", out.as_posix()) for q in flags.split()], name, box="test", fresh=True, secs=secs)
    return judge(r, must), f"{r.secs:.0f} s"


# What 1.7.2 does. Nothing else judges how deer behave, so these stand guard over the numbers Jeremy has settled on.
NORMAL = [
    (r"boldness 0\.6: (\d+) of 40 ran", 0, 4, "calm deer that run from your scent and nothing else, out of 40", "0"),
    (r"hit in the spine: .*median (\d+),", 0, 1, "yards a deer goes when it's hit in the spine", "0"),
    (r"hit in the heart: .*median (\d+),", 15, 45, "yards a heart-shot deer goes", "29"),
    (r"hit in the both lungs: .*median (\d+),", 55, 120, "yards a deer goes with both lungs hit", "84"),
    (r"30 degrees, light: stiff after ([\d.]+) min", 2, 8, "minutes before light clothes leave you stiff at 30 degrees", "4"),
]


def check_rules(quick):
    bad, note = check_game("rules", "--rules", 300, ["ok    two keys do the same thing", "arrows through the neck"])
    text = (WORK / "logs" / "rules.txt").read_text(encoding="utf-8", errors="replace")
    for look, lo, hi, what, usual in NORMAL:
        m = re.search(look, text)
        if not m:
            bad.append(f"couldn't find the number for: {what}")
        elif not lo <= float(m.group(1)) <= hi:
            bad.append(f"{m.group(1)} {what}. It's usually about {usual}. If that was meant, change NORMAL in tools/hltest.py")
    return bad, note


OLD_SAVE = TOOLS / "gd" / "save-from-1.6.json"      # played by version 1.6 itself, with the deer the game had then. It is nobody's own season


def check_oldsave(quick):
    _, saves = sandbox("test")
    shutil.copyfile(OLD_SAVE, make(saves) / "season.json")
    was = json.loads(OLD_SAVE.read_text(encoding="utf-8"))
    r = godot(["--fixed-fps", "60", "--", "--opensave"], "oldsave", box="test", secs=90)
    bad = judge(r, [f"hunts {was['hunts']} "])
    twice = re.split(r"(?m)^(?=day )", r.text)[1:]
    if not bad and (len(twice) != 2 or twice[0].split("\n\n")[0].split("ERROR")[0].strip().splitlines()[:len(was["bucks"]) + 1] != twice[1].split("ERROR")[0].strip().splitlines()[:len(was["bucks"]) + 1]):
        bad.append("the save isn't the same after being saved and opened again")
    if not bad and sum(1 for q in twice[0].splitlines() if "  age " in q) != len(was["bucks"]):
        bad.append(f"it had {len(was['bucks'])} bucks and doesn't any more")
    return bad, f"{r.secs:.0f} s"


def check_script(name, file, secs, must):
    r = godot(["-s", TOOLS / "gd" / f"{file}.gd"], name, box="test", fresh=True, secs=secs)
    return judge(r, must), f"{r.secs:.0f} s"


def check_closing(quick):
    """What used to freeze the game, crash it or fill its memory. The pretend update page takes the call, and then nobody answers."""
    page = socket.create_server(("127.0.0.1", 0))
    try:
        r = godot(["-s", TOOLS / "gd" / "closing.gd"], "closing", box="test", fresh=True, secs=90, extra_env={"HL_PAGE": f"http://127.0.0.1:{page.getsockname()[1]}/"})
    finally:
        page.close()
    return judge(r, ["ALL GOOD"]), f"{r.secs:.0f} s"


def check_flash(quick):
    out = make(WORK / "pictures")
    r = godot(["-s", TOOLS / "gd" / "flash.gd", "--", f"--out={out.as_posix()}"], "flash", box="pictures", secs=900, window=True, sized="640x360")
    on = re.search(r"drawing on: (.*)", r.text)
    worst = re.search(r"the brightest dot was ([\w. ]+),", r.text)
    return judge(r, ["he is really being drawn"]), f"{r.secs:.0f} s on {on.group(1) if on else '?'}, brightest dot {worst.group(1) if worst else '?'}"


def check_built(quick):
    """The finished game in the real Windows program, not the one in the editor."""
    v = version()
    r = player(["--", "--version"], "built-version", secs=120)
    if f"running version {v}" not in r.text:
        got = re.search(r"running version (\S+)", r.text)
        return [f"the finished copy says {got.group(1) if got else 'nothing at all'}, the source says {v}. Run the build again"] + troubles(r.text), ""
    r = player(["--fixed-fps", "60", "--", "--play=1", "--gear"], "built-gear", secs=300)
    bad = judge(r, ["ok    bow back on the hook"])
    return bad, f"version {v}, {r.secs:.0f} s"


def everything():
    """All the checks in order: (name, what it shows, how to run it, group)"""
    a = [("files", "nothing personal, damaged or too big for GitHub", check_files, "quick")]
    for n, w, f, s, m in SCRIPT_CHECKS:
        a.append((n, w, lambda q, n=n, f=f, s=s, m=m: check_script(n, f, s, m), "quick"))
    a.append(("rules", "keys, tags, scoring, cold, scent, and how far a hit deer goes", check_rules, "quick"))
    a.append(("oldsave", "a save made by version 1.6 still opens, with nobody missing", check_oldsave, "quick"))
    for n, w, f, s, m in GAME_CHECKS:
        a.append((n, w, lambda q, n=n, f=f, s=s, m=m: check_game(n, f, s, m), "quick"))
    a.append(("closing", "a dead update page, a half-taken picture or a chase can't freeze or crash it", check_closing, "quick"))
    for n, w, f in HUNTS:
        a.append((n, w, lambda q, n=n, f=f: check_game(n, f, 1500, ["t="]), "long"))
    a.append(("flash", "no dot on a deer is bright enough to set off the white flash (opens a window)", check_flash, "window"))
    a.append(("built", "the finished game runs in the real Windows program (needs a build)", check_built, "built"))
    return a


def main(which):
    """which: nothing for all of them, 'quick', or names"""
    todo = everything()
    names = [t[0] for t in todo]
    whole = not which
    for w in which:
        if w not in names and w != "quick":
            raise Stop(f"There's no check called {w}. They are: {', '.join(names)}. Or quick, for all the fast ones")
    if which:
        todo = [t for t in todo if t[0] in which or "quick" in which and t[3] == "quick"]
    say(f"Hunting Limited {version()}: {len(todo)} checks")
    failed = []
    t0 = time.time()
    for name, what, go, _ in todo:
        try:
            bad, note = go(False)
        except Stop as e:
            bad, note = [str(e)], ""
        say(f"  {'PASS' if not bad else 'FAIL'}  {name:<14} {what}{'  (' + note + ')' if note else ''}")
        for b in bad[:8]:
            say(f"          {b}")
        if bad:
            failed.append(name)
        if bad and name == "scripts":
            say("          The game can't run like this, so the rest was skipped")
            break
    say(f"{'ALL PASSED' if not failed else 'FAILED: ' + ', '.join(failed)}   ({(time.time() - t0) / 60:.1f} minutes. What each one printed is in work/logs)")
    up = PLAY / "update.pck"
    if whole:                            # post looks at this, so a version can't go out untested
        make(WORK)
        (WORK / "tested.json").write_text(json.dumps({"version": version(), "build": digest(up) if up.exists() else "", "passed": not failed, "failed": failed, "when": time.strftime("%Y-%m-%d %H:%M")}))
    return 1 if failed else 0
