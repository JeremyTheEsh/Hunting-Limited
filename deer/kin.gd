extends RefCounted
## Who each deer is. A deer is one number: it fixes his frame, his colour, his odd marks and the way his antlers want to grow, and his age
## decides how much of that shows, so the same buck can be known again next November. The number is kept in his `look`, along with the few
## things about him the game asks for by name. Looks from before this deer came along are matched to a number the first time they are read.
const Breed := preload("res://deer/breed.gd"); const Antler := preload("res://deer/antler.gd"); const Horns := preload("res://deer/horns.gd")
const NUMBERS := 99999                            # as many different deer as the web page has

static func born(r: RandomNumberGenerator, doe: bool) -> Dictionary: return numbered(r.randi_range(1, NUMBERS), doe)
## The look of deer number so and so
static func numbered(n: int, doe: bool) -> Dictionary:
	var g: Dictionary = Breed.deer(n, not doe, 4).born; var d := Breed.Dice.new(n * 977 + 13); var q := {"deer": n, "doe": doe, "tone": snappedf(clampf(g.light * 0.5, -1.1, 1.1), 0.001), "red": snappedf(clampf(g.red * 0.5, -1.1, 1.1), 0.001), "build": snappedf(clampf(g.build * 0.62, -1.4, 1.4), 0.001), "ear": 0, "patch": 0.0}
	var u := d.u(); if g.pie < 0.014: q.patch = 1.0      # part piebald: rare, but Maryland has them
	elif u < 0.02: q.patch = snappedf(d.r(0.42, 0.62), 0.01)      # a small white spot or two
	u = d.u(); if u < 0.14: q.ear = 1 if u < 0.07 else 2      # a torn ear, left or right
	if not doe: q["horn"] = {"seed": n}
	return q

## Everything the body is built from: his size, build and colours at this age
static func deer(look: Dictionary, age: int, doe: bool, young := false, button := false) -> Dictionary:
	var q := now(look, age); var n := int(q.deer); var t := Breed.deer(n, not doe, 0 if young or button else maxi(1, age), {"light": float(q.get("tone", 0.0)) * 2.0, "red": float(q.get("red", 0.0)) * 2.0, "build": float(q.get("build", 0.0)) / 0.62}); t["torn"] = int(q.get("ear", 0)); var p := float(q.get("patch", 0.0)); var P := PackedVector4Array()
	t.look.light = 1.0 + 0.105 * clampf(float(q.get("tone", 0.0)) * 2.0, -1.9, 1.9)      # in the woods the pale ones and the dark ones should be easy to tell apart
	if p > 0.0:
		var d := Breed.Dice.new(n * 31 + 5)
		for i in (46 if p > 0.65 else 2): var s := 1.0 if d.u() < 0.5 else -1.0; var at := Vector3(d.r(0.02, 0.17) * s, d.r(0.55, 0.98), d.r(-0.66, 0.10)); P.append(Vector4(at.x, at.y, at.z, d.r(0.03, 0.13) if p > 0.65 else d.r(0.10, 0.18) * p))
	t["patches"] = P; return t
## How tall he stands, against a grown buck
static func size(q: Dictionary, age: int, doe: bool, young := false, button := false) -> float: return Breed.deer(int(now(q, age).deer), not doe, 0 if young or button else maxi(1, age)).s

static var _racks := {}; static var _lock := Mutex.new()
## The antlers he carries at this age
static func rack(q: Dictionary, age: int) -> Dictionary:
	var n := int(now(q, age).deer); age = maxi(1, age); var k := n * 16 + mini(age, 15); _lock.lock()
	if not _racks.has(k): var p := Antler.plan(n, age); var d := Breed.Dice.new(n * 31 + 9); p["dark"] = clampf(d.n(0.5 + 0.03 * (age - 4), 0.2), 0.0, 1.0); _racks[k] = p
	var o: Dictionary = _racks[k]; _lock.unlock(); return o
static func measured(q: Dictionary, age: int) -> Dictionary: return Horns.measure(rack(q, age))

# ------------------------------------------------------------------ bucks from before
## The look as it is kept now. One from an older save is given a number, once, and it is written down beside the old one so it never changes
static func now(q: Dictionary, age := 3) -> Dictionary:
	if q.has("deer"): return q
	if q.has("new"): return q["new"]
	var o: Dictionary
	if q.has("horn"):
		var a := maxi(1, age); var was = load("res://scripts/kin.gd") if ResourceLoader.exists("res://scripts/kin.gd") else null; var base := int(q.horn.get("seed", 1)) if q.horn is Dictionary else 1
		if was != null and q.horn is Dictionary and q.horn.has("tines"): var m: Dictionary = was.measured(q, a); o = _match(base, a, int(m.points), float(m.gross), float(m.inch), float(m.spread))
		else: o = numbered(1 + posmod(base, NUMBERS), false)
	else: o = numbered(1 + posmod(roundi(float(q.get("s", 1.0)) * 1000.0) * 7919 + roundi(float(q.get("frame", 1.0)) * 1000.0) * 31, NUMBERS), true)
	# what you knew him by stays with him: a torn ear, white patches, a dark coat or a pale one
	for k in ["tone", "red", "build", "patch"]: if q.has(k): o[k] = float(q[k])
	if q.has("ear"): o.ear = int(q.ear)
	q["new"] = o; return o
## A buck from a save made before every deer was his own: find him antlers with the points he was known for
static func like(was: String, age: int, sd: int, inch := 0.0) -> Dictionary:
	var want: Array = {"spike": [2, 14.0, 5.0], "fork": [4, 40.0, 0.0], "six": [6, 64.0, 0.0], "eight": [8, 104.0, 0.0], "ten": [10, 126.0, 0.0], "wide": [10, 142.0, 0.0]}.get(was, [8, 110.0, 0.0])
	return _match(sd * 7 + 101, maxi(1, age), want[0], want[1], inch if was == "spike" and inch > 0 else float(want[2]), 18.5 if was == "wide" else 0.0)
# The number whose antlers come closest to these at this age. The same start always gives the same number
static func _match(base: int, age: int, points: int, gross: float, inch: float, spread: float) -> Dictionary:
	var d := Breed.Dice.new(base * 5 + age); var near := []; var spike := points <= 2
	for i in 420:      # first a quick look at a good many, from the plan alone
		var n := 1 + int(d.u() * NUMBERS); var g := _guess(Antler.plan(n, age)); near.append([absf(g.x - points) * 12.0 + absf(g.y - gross) * 0.5 + (absf(g.z - inch) * 6.0 if spike else 0.0), n])
	near.sort_custom(func(a, b): return a[0] < b[0]); var best := 1e9; var who := 1
	for q in near.slice(0, 14):      # then the tape on the best of them
		var m := Horns.measure(Antler.plan(q[1], age)); var e := absf(int(m.points) - points) * 14.0 + absf(float(m.gross) - gross) * 0.5 + (absf(float(m.inch) - inch) * 6.0 if spike else 0.0) + (absf(float(m.spread) - spread) * 0.8 if spread > 0.0 else 0.0)
		if e < best: best = e; who = q[1]
	return numbered(who, false)
# points, gross inches and beam, near enough, without growing him
static func _guess(p: Dictionary) -> Vector3:
	var pts := 0; var sum := 0.0; var long_ := 0.0; var wide := 0.0
	for S: Dictionary in p.sides:
		var k: float = (0.9 + 0.1 * S.sc) * S.mass; var L := 0.0; for i in S.beam.size() - 1: L += S.beam[i].distance_to(S.beam[i + 1])
		if S.cut > 0.0: L *= S.cut
		L *= 1.012 / 2.54; pts += 1; sum += L + TAU / 2.54 * k * (1.3 * 4 if S.spike else 1.62 + 1.55 + 1.42 + 1.2); long_ = maxf(long_, L); var far := 0.0; for v in S.beam: far = maxf(far, v.x)
		wide += (far + 4.0 - 1.5 * k) / 2.54
		for t in S.tines: var ln: float = (t.len * (t.cut if t.cut > 0.0 else 1.0) - 1.55 * k) / 2.54; if ln >= 1.0: pts += 1; sum += ln
	return Vector3(pts, sum + minf(wide, long_), long_)

# ------------------------------------------------------------------ in words
## What you'd remember about him besides his antlers
static func marks(q: Dictionary, age := 3) -> Array:
	q = now(q, age); var o := []; var p := float(q.get("patch", 0.0))
	if p > 0.65: o.append("white patches")
	elif p > 0.0: o.append("a white spot")
	if int(q.get("ear", 0)) > 0: o.append("a torn %s ear" % ["left", "right"][int(q.ear) - 1])
	var t := float(q.get("tone", 0.0)); if t < -0.45: o.append("a dark coat")
	elif t > 0.5: o.append("a pale coat")
	elif float(q.get("red", 0.0)) > 0.55: o.append("a reddish coat")
	elif float(q.get("red", 0.0)) < -0.6: o.append("a gray coat")
	if float(q.get("build", 0.0)) > 0.62: o.append("a heavy body")
	elif float(q.get("build", 0.0)) < -0.62: o.append("a lanky body")
	return o
static func tell(q: Dictionary, age := -1) -> String:
	var o: Array = marks(q, age if age > 0 else 3); if q.has("horn") and age > 0: o = (Horns.words(rack(q, age)) as Array).slice(0, 2) + o
	if o.is_empty(): return "Nothing odd about him" if q.has("horn") else "Nothing odd about her"
	var s := ", ".join(o.slice(0, 4)); return s.left(1).to_upper() + s.substr(1)
