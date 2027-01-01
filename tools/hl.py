"""Everything there is to do with Hunting Limited, in one place.

    python tools/hl.py setup        get this computer ready (Godot, pictures, sounds). Run it once, or again any time
    python tools/hl.py status       which version is here, which one players have, and what isn't on GitHub yet
    python tools/hl.py build        make the finished game in work/play
    python tools/hl.py test         every check. "test quick" for the fast ones, "test saves deer" for just those
    python tools/hl.py pictures     take pictures to look at. "pictures farm deer", "pictures lineup", "pictures spots ..."
    python tools/hl.py play         start the build with a copy of your season
    python tools/hl.py practice     do everything posting does, without posting
    python tools/hl.py post         make it public. "post source" for the source and notes alone. Both only with --approved, after Jeremy has said yes
    python tools/hl.py live         check that players' games really get it
    python tools/hl.py run ...      any of the game's own test switches, for example: run --play=1 --stow
    python tools/hl.py installer    make the setup program for new players (needs NSIS)

If "python" isn't found on Windows, use "py". Nothing here changes the season on this computer. Starting the game any other way does.
"""
import os, shutil, sys
sys.dont_write_bytecode = True
for s in (sys.stdout, sys.stderr):
    if hasattr(s, "reconfigure"):
        s.reconfigure(encoding="utf-8", errors="replace")
from hlcore import *


def status():
    say(f"Version here: {version()}")
    try:
        say(f"Version players have: {posted()['version']}")
    except Exception as e:
        say(f"Version players have: couldn't look ({type(e).__name__})")
    say(f"Python {sys.version.split()[0]}   Git: {git('--version') if shutil.which('git') else 'NOT INSTALLED'}")
    try:
        say(f"Godot: {engine().name}")
    except Stop as e:
        say(f"Godot: {e}")
    say(f"Project prepared: {'yes' if (ROOT / '.godot' / 'global_script_class_cache.cfg').exists() else 'not yet, run setup'}")
    up = PLAY / "update.pck"
    say(f"Built: {digest(up)[:16] if up.exists() else 'not yet'}")
    for n, w in (("gh", "GitHub's own tool, for the list of bugs and ideas"), ("makensis", "NSIS, only for making a new installer")):
        say(f"{n}: {'here' if shutil.which(n) or (n == 'makensis' and os.path.exists(r'C:/Program Files (x86)/NSIS/makensis.exe')) else 'not installed'} ({w})")
    code, b = git("status", "--short", "--branch", check=False)
    say("Git: " + (b if code == 0 else "this folder isn't a Git copy"))
    return 0


def main():
    a = sys.argv[1:]
    what, rest = (a[0] if a else ""), a[1:]
    import hlbuild, hlpics, hlpost, hltest
    do = {"setup": hlbuild.setup, "status": status, "build": hlbuild.build, "test": lambda: hltest.main(rest), "pictures": lambda: hlpics.main(rest),
          "play": lambda: hlbuild.play(rest), "run": lambda: hlbuild.by_hand(rest), "practice": hlpost.practice, "post": lambda: hlpost.post(rest), "live": hlpost.live, "installer": hlbuild.installer}
    if what not in do:
        if what not in ("", "help", "-h", "--help"):
            say(f"There's nothing here called {what}.\n")
        say(__doc__)
        return 0 if what in ("", "help", "-h", "--help") else 2
    try:
        return do[what]()
    except Stop as e:
        say(f"STOPPED: {e}")
        return 1
    except KeyboardInterrupt:
        say("Stopped.")
        return 1


if __name__ == "__main__":
    sys.exit(main())
