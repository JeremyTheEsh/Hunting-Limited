"""Pictures of the game, for looking at. They need a graphics card and open a window for a few seconds each."""
import time
from hlcore import *

# name: (what it shows, switches). Views are name:x,z,yaw,pitch,light  where light 0 is full day, 0.3 good evening light, 1 dusk, 1.6 dark.
# A sixth number puts you up in the stand. Names starting w_<seed>_<age>_<b|d|f|t>_<head> put a deer in front of you, turned by the sixth number.
# Never start a name of your own with a single letter and an underscore: most of those mean something special (see "spots" in scripts/main.gd).
SETS = {
    "menu": ("the start screen", ["--only=menu", "--frames=3"]),
    "farm": ("the farm by day and at dusk", ["--only=spots", "--map=farm", "--frames=4", "--v=stand:0,0,-1.57,-0.10,0.3,1/field:40,40,0.8,-0.06,0.3/woods:-73,-22,3.38,-0.06,0.3/dusk:-73,-22,3.38,-0.06,1.0"]),
    "pocomoke": ("Pocomoke woods", ["--only=spots", "--map=pocomoke", "--frames=4", "--v=road:74,268,0.1,-0.05,0.3/clearing:60,11,5.11,-0.05,0.3/pines:-18,-59,6.0,-0.05,0.3"]),
    "deer": ("a buck and a doe in the woods", ["--only=spots", "--map=farm", "--frames=4", "--dist=7", "--v=w_20_4_b_up:-73,-22,3.38,-0.06,0.3,1.6/w_31_3_d_graze:-29,-71,3.89,-0.06,0.3,1.2"]),
    "night": ("by headlamp", ["--only=spots", "--map=farm", "--frames=4", "--v=lampwhite:-73,-22,3.38,-0.10,1.6/lampred:-73,-22,3.38,-0.10,1.6"]),
    "things": ("what you can carry and put up", ["--only=spots", "--map=farm", "--frames=4", "--v=z_tack_near:-73,-22,3.38,-0.06,0.3/z_tack_white:-73,-22,3.38,-0.06,1.6/z_tack_red:-73,-22,3.38,-0.06,1.6/z_rattle_use:-73,-22,3.38,-0.1,0.3/z_bleat_low:-73,-22,3.38,-0.1,0.3/z_mock_new:-73,-22,3.38,-0.5,0.3/z_ladder_front:-60,-22,0.7,0.25,0.3/z_tower_front:-60,-22,0.5,0.15,0.3/z_tower_in:-60,-22,0,-0.1,0.3/z_ground_front:-60,-22,0.5,-0.05,0.3/z_ground_in:-60,-22,0,-0.1,0.3/z_bike_side:113,33,0,-0.35,0.3/z_bike_ride:-73,-22,3.38,-0.15,0.3"]),
    "pages": ("the pages behind the buttons", ["--only=spots", "--map=farm", "--frames=3", "--v=u_menu:0,0,-1.57,-0.1,0.3/u_plan:0,0,-1.57,-0.1,0.3/u_settings:0,0,-1.57,-0.1,0.3/u_photos:0,0,-1.57,-0.1,0.3/u_trophy:0,0,-1.57,-0.1,0.3"]),
}
LINEUP = "20:4:b:up:0:0:60:side,14:2:b:walk:0:0.9:60:side,31:3:d:graze:0:0:60:side,8:0:f:up:0:0:60:side"
USUAL = ["menu", "farm", "pocomoke", "deer", "things", "pages"]


def _take(name, args, out, lineup=False):
    before = {p: p.stat().st_mtime for p in out.glob("*.png")}
    if lineup:
        r = godot(["-s", TOOLS / "gd" / "lineup.gd", "--", f"--out={out.as_posix()}"] + args, f"pictures-{name}", box="pictures", secs=2400, window=True, sized="960x640")
    else:
        r = godot(["--", f"--shot={out.as_posix()}"] + args, f"pictures-{name}", box="pictures", secs=3000, window=True)
    new = [p for p in sorted(out.glob("*.png")) if before.get(p) != p.stat().st_mtime]
    bad = troubles(r.text)
    if r.late:
        bad.append("ran out of time")
    elif r.code:
        bad.append(f"it stopped before it was done (code {r.code}). If nothing else explains it, the computer may have run out of memory")
    if not new:
        bad.append("no pictures came out")
    bad += [f"{p.name} looks blank" for p in new if p.stat().st_size < 12000]
    say(f"  {'ok  ' if not bad else 'BAD '} {name}: {len(new)} pictures in {r.secs:.0f} s")
    for q in new:
        say(f"         {q.relative_to(ROOT).as_posix()}")
    for b in bad[:8]:
        say(f"         {b}")
    return not bad


def main(args):
    out = make(WORK / "pictures" / time.strftime("%m%d-%H%M%S"))
    if args and args[0] == "spots":      # anything you like: pictures spots --map=farm --v="name:x,z,yaw,pitch,light"
        good = _take("spots", ["--only=spots", "--frames=4"] + args[1:], out)
    elif args and args[0] == "lineup":   # deer on plain ground: pictures lineup --deer=seed:age:kind:head:turn:speed:steps:view,...
        good = _take("lineup", args[1:] or [f"--deer={LINEUP}"], out, True)
    else:
        for a in args:
            if a not in SETS:
                raise Stop(f"There's no set of pictures called {a}. There are: {', '.join(SETS)}, lineup, spots")
        good = all([_take(n, list(SETS[n][1]), out) for n in (args or USUAL)])
    say("Look at every picture before showing them to anyone." if good else "Something went wrong. What it printed is in work/logs")
    return 0 if good else 1
