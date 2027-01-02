extends RefCounted
## Scrapes you make yourself: leaves raked back to bare dirt under a limb a buck can reach. Most are never found, and the leaves cover them
## again in a few days. Once in a while a buck takes one over and keeps it open. Nothing tells you which: you have to go and look.
## Each is {x, z: the middle, a: which way it is thrown, s: how big, fx, fz: the foot of the sapling, day: made, fresh: last pawed, by: whose it is, came: the nights he was here, seed}
const MOST := 4            # open at one time, both properties together
const LIFE := 4            # days until an untouched one is gone
const FIND := 0.0398       # the chance a buck finds it on any one night: about 15 in 100 over the four nights it lasts
var g
func list() -> Array: return g.season.mocks
func out() -> int:
	var n := list().size(); for k in g.season.other: n += (g.season.other[k].get("mocks", []) as Array).size()
	return n
## A sapling in front of you with a limb hanging over ground you could rake: [where the middle would be, foot of the tree, its radius], or why not
func spot(feet: Vector2, yaw: float):
	var f := Vector2(-sin(yaw), -cos(yaw)); var best = null; var bs := 1e9; var land: Land = g.land
	for t: Vector3 in land.saplings(feet + f * 1.3, 2.3):
		var d := Vector2(t.x, t.y) - feet; var w := absf(angle_difference(yaw, atan2(-d.x, -d.y))); if d.length() > 3.2 or d.length() < 0.5 or w > 0.8: continue
		if d.length() + w < bs: bs = d.length() + w; best = t
	if best == null: return "A buck wants a limb over his scrape. Find a young tree no thicker than your arm and stand in front of it."
	var foot := Vector2(best.x, best.y); var to := (feet - foot).normalized(); var q: Vector2 = foot + to * (float(best.z) + 0.72)
	if land.depth(q.x, q.y) > 0.01: return "It's too wet here."
	if land.openness(q.x, q.y) > 0.8: return "Not out in the open. Find a young tree in the woods."
	for s: Vector3 in g.sign_.scrapes: if Vector2(s.x, s.y).distance_to(q) < 5.0: return "There's a scrape here already."
	if land.clutter(q, 0.8) > 1: return "There's too much growing here to rake it clear."
	return [q, foot, best.z]
func make(at: Array, r: RandomNumberGenerator) -> void:
	var q: Vector2 = at[0]; var to: Vector2 = (q - (at[1] as Vector2)).normalized(); var d: int = g.season.day
	var m := {"x": snappedf(q.x, .01), "z": snappedf(q.y, .01), "a": snappedf(atan2(-to.x, -to.y), .01), "s": snappedf(r.randf_range(1.0, 1.15), .01), "fx": at[1].x, "fz": at[1].y, "day": d, "fresh": d, "by": "", "came": [], "seed": r.randi() % 1000000}
	list().append(m); g.season.save(); draw_one(m); g.sign_._at = Vector3(1e9, 0, 0)
func draw() -> void: for m in list(): draw_one(m)
func draw_one(m: Dictionary) -> void:
	var S = g.sign_; var r := RandomNumberGenerator.new(); r.seed = int(m.seed) + int(m.fresh); var kept: bool = str(m.by) != ""; var old := clampf(float(g.season.day - int(m.fresh)) / LIFE, 0.0, 1.0); var q := Vector2(m.x, m.z); var s: float = float(m.s) * (1.28 if kept else 1.0) * (1.0 - 0.30 * old)
	S.scrapes.append(Vector3(q.x, q.y, s * lerpf(0.58, 0.20, old))); S._pawed(q, float(m.a), s, old, r); S._licked(Vector2(m.fx, m.fz), q, r)
	if kept and old < 0.5:              # his own feet in the dirt are what gives him away
		for i in 2: var p := q + Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3)); S._flat("sign_prints", p.x, p.y, 0.5, 1.9, float(m.a) + r.randf_range(-0.5, 0.5) + PI * i, 0.9 - 0.5 * old)
## One night passes, on both properties
func night(r: RandomNumberGenerator) -> void:
	_night(g.season.mocks, g.season.bucks, r); for k in g.season.other: _night(g.season.other[k].get("mocks", []), g.season.other[k].get("bucks", []), r)
func _night(l: Array, bucks: Array, r: RandomNumberGenerator) -> void:
	var day: int = g.season.day
	for i in range(l.size() - 1, -1, -1):
		var m: Dictionary = l[i]; var he = null
		for b in bucks: if str(b.get("id", "")) == str(m.by) and m.by != "": he = b
		var about: Array = bucks.filter(func(b): return int(b.get("away_until", 0)) <= day)
		if str(m.by) == "":
			if not about.is_empty() and r.randf() < FIND: var w := PackedFloat32Array(); for b in about: w.append(0.4 + float(b.bold)); var b2: Dictionary = about[r.rand_weighted(w)]; m.by = str(b2.id); _came(m, day); g.note("  a buck has found a mock scrape")
		elif he != null and he in about and r.randf() < 0.62: _came(m, day)      # he comes by most nights while he is about
		if day + 1 - int(m.fresh) >= (LIFE if str(m.by) == "" else LIFE + 2): l.remove_at(i)
## He was here tonight. The nights are kept for any camera hung over it
func _came(m: Dictionary, day: int) -> void: m.fresh = day + 1; var l: Array = m.get("came", []); l.append(day); m["came"] = l
## The one this buck keeps here, or null
func of(id: String):
	for m in list(): if str(m.by) == id and id != "": return Vector2(m.x, m.z)
	return null
