extends Node3D
## Your stands and blinds: two ladder stands, a tower blind and a ground blind. You carry what isn't up and put it where you like, the way you do cameras.
## The ladder stand you find on each property when you first get there is one of your two, so a season from before this has both of its ladder stands up already.
## Each is {kind, home: true} for the one that came with the place, or {kind, x, z: middle of the stand on the ground, a: which way it faces, 0 is east, day: put up}, and a
## ladder stand also has {tx, tz: foot of its tree, r: how thick the trunk is at the top}
const Stands := preload("res://scripts/stands.gd"); const Blinds := preload("res://scripts/blinds.gd"); const Seas := preload("res://scripts/season.gd"); const Scenery_ := preload("res://scripts/scenery.gd")
const STOCK := {"ladder": 2, "tower": 1, "ground": 1}
const WORDS := {"ladder": "ladder stand", "tower": "tower blind", "ground": "ground blind"}
const NEEDS := {"ladder": "Stand close to a straight tree, on the side you want to face, and look at it.", "tower": "It goes up in front of you, facing the way you're looking. It wants level ground with no trees.", "ground": "It goes up in front of you, facing the way you're looking. It wants level ground clear of brush."}
const FOOT := {"ladder": Vector2(-0.15, 0.85), "tower": Vector2(-1.98, 0), "ground": Vector2(-1.62, 0)}      # where you stand to climb in
const PLACES := ["farm", "pocomoke"]
var g; var holding := ""; var floors: Array = []; var nodes := []
func list() -> Array: return g.season.stands
func is_blind(k: String) -> bool: return k in ["tower", "ground"]
func left(kind: String) -> int:
	var n: int = STOCK[kind]; for e in list(): if e.kind == kind: n -= 1
	for id in PLACES: if id != g.land.id: for e in (g.season.other.get(id, {}) as Dictionary).get("stands", Seas._standing()): if e.kind == kind: n -= 1
	return maxi(n, 0)
func origin(e: Dictionary) -> Vector2: return Vector2.ZERO if e.has("home") else Vector2(e.x, e.z)
func face(e: Dictionary) -> float: return 0.0 if e.has("home") else float(e.a)
func foot(e: Dictionary) -> Vector2: return origin(e) + (FOOT[e.kind] as Vector2).rotated(face(e))
func home() -> Variant:
	for e in list(): if e.has("home"): return e
	return null
## What main keeps as your perch while you are up in this one
func perch(e: Dictionary) -> Dictionary:
	var o := origin(e); var p := {"kind": e.kind, "e": e, "own": false, "face": face(e), "tree": o + Vector2(Scenery_.STAND_TREE.x, 0).rotated(face(e)), "gy": g.land.height(o.x, o.y), "foot": foot(e), "r": 0.22, "up": 5.0, "eye": 1.62, "secs": 6.0}
	match e.kind:
		"tower": p.up = Blinds.FLOOR; p.eye = 1.50; p.secs = 4.5
		"ground": p.up = 0.0; p.eye = 1.20; p.secs = 1.8
	return p
## The ladder stand on this tree, or null
func on_tree(q: Vector2):
	for e in list(): if e.has("tx") and Vector2(e.tx, e.tz).distance_to(q) < 0.1 or e.has("home") and q.distance_to(Scenery_.STAND_TREE) < 0.1: return e
	return null
## The stand whose foot you are at, or null
func near(feet: Vector2, r := 1.6):
	var best = null; var bd := r
	for e in list(): var d := feet.distance_to(foot(e)); if d < bd: bd = d; best = e
	return best
## How well it hides you. Deer are wary of a blind that wasn't there last week, so it's better once it has stood a few days
func hides(p: Dictionary) -> float: return 0.0 if not is_blind(str(p.get("kind", ""))) else lerpf(0.45, 0.80, clampf((g.season.day - int(p.e.get("day", 0))) / 3.0, 0.0, 1.0))

# ------------------------------------------------------------------ putting them up and taking them down
## The next one you are carrying, in your hands and ready to go up
func cycle() -> String:
	var k: Array = STOCK.keys().filter(func(q): return left(q) > 0)
	if k.is_empty(): holding = ""; return "All four of your stands are up. Go to the foot of one and press %s to take it down." % g.K.nm("stand")
	var i := k.find(holding) + 1; holding = "" if i >= k.size() else str(k[i])
	if holding == "": return "You put the stands away."
	return "%s, %d with you. %s" % [(WORDS[holding] as String).capitalize().replace(" Stand", " stand").replace(" Blind", " blind"), left(holding), NEEDS[holding]]
var _trees := {}
## What this trunk is like further up: {r, c: middle at the platform} or why it won't do
func _measure(q: Vector3):
	var key := Vector2(q.x, q.y); if _trees.has(key): return _trees[key]
	var m: Array = g._tree_mesh(q); var out = "That tree won't hold a stand."
	if not m.is_empty():
		var a := {}; for y: float in [1.0, 2.6, 5.0, 5.9, 6.75]: a[y] = Stands.trunk_at(m[0], m[1], g.land.height(q.x, q.y) + y)
		if a.values().any(func(v): return v.is_empty()): out = "That tree isn't tall enough."
		elif a.values().any(func(v): return _forked(v)): out = "There's a big limb in the way up there."
		elif a[5.0][1] < 0.095: out = "That tree is too thin up top."
		elif a[1.0][1] > 0.36 or a[5.0][1] > 0.30: out = "That tree is too big round for the straps."
		elif (a[2.6][0] as Vector3 - a[5.0][0]).slide(Vector3.UP).length() > 0.17 or (a[5.9][0] as Vector3 - a[5.0][0]).slide(Vector3.UP).length() > 0.13 or (a[1.0][0] as Vector3 - a[5.0][0]).slide(Vector3.UP).length() > 0.30: out = "That tree leans too much. Find a straighter one."
		else: out = {"r": a[5.0][1], "c": Vector2(a[5.0][0].x, a[5.0][0].z)}
	_trees[key] = out; return out
func _forked(v: Array) -> bool:
	var far := 0.0; for p: Vector2 in v[2]: far = maxf(far, p.length())
	return far > float(v[1]) * 1.45
## Whether what you're holding could go up here: what it would be, or why not in a few words
func fits(kind: String, feet: Vector2, yaw: float):
	var land: Land = g.land; var e := {}
	if kind == "ladder":
		var q = g._tree_ahead(1.3); if q == null: return NEEDS.ladder
		if Vector2(q.x, q.y).distance_to(Scenery_.STAND_TREE) < 0.01: return {"kind": "ladder", "home": true} if home() == null else "There's a stand on this tree already."
		if on_tree(Vector2(q.x, q.y)) != null: return "There's a stand on this tree already."
		for c in g.cams.list(): if Vector2(c.x, c.z).distance_to(Vector2(q.x, q.y)) < q.z + 0.15: return "There's a camera on this tree."
		var m = _measure(q); if m is String: return m
		var d: Vector2 = (feet - m.c).normalized(); var o: Vector2 = m.c + d * (0.74 + m.r - 0.193); e = {"kind": kind, "x": o.x, "z": o.y, "a": d.angle(), "tx": q.x, "tz": q.y, "r": m.r}
		for t: Vector3 in land.near_trunks(o, 2.2): var tp := Vector2(t.x, t.y); if tp.distance_to(Vector2(q.x, q.y)) > 0.05 and (tp.distance_to(o) < t.z + 0.75 or tp.distance_to(foot(e)) < t.z + 0.40): return "There's another tree in the way on this side."
	else:
		var f := Vector2(-sin(yaw), -cos(yaw)); var o := feet - (FOOT[kind] as Vector2).x * f; e = {"kind": kind, "x": o.x, "z": o.y, "a": f.angle()}; var r := 1.45 if kind == "tower" else 1.2; var hs := [0.0]; var h: float = land.height(o.x, o.y)
		for t: Vector3 in land.near_trunks(o, 2.4) + [Vector3(Scenery_.STAND_TREE.x, Scenery_.STAND_TREE.y, 0.24)]: if Vector2(t.x, t.y).distance_to(o) < t.z + r + 0.15: return "There's a tree in the way."
		for i in 8: var p := o + Vector2.from_angle(TAU * i / 8.0) * r; hs.append(land.height(p.x, p.y) - h)
		if hs.max() - hs.min() > (0.55 if kind == "tower" else 0.34): return "It's too steep here."
		if land.clutter(o, 1.15) > (3 if kind == "tower" else 0) or maxf(land.briars(o.x, o.y), land.tight(o.x, o.y)) > 0.35: return "There's too much brush here."
	var at := Vector2(e.x, e.z)
	if land.depth(at.x, at.y) > (0.15 if kind != "ground" else 0.005) or land.depth(foot(e).x, foot(e).y) > 0.3: return "It's too wet here."
	if land.info.fence and absf(at.x - g.fence(at.y)) < 2.6: return "That's too close to the fence."
	if maxf(absf(at.x), absf(at.y)) > land.walk - 3.0: return "That's too close to the property line."
	if g.bike.at.distance_to(at) < 2.8 or g.bike.at.distance_to(foot(e)) < 0.9: return "Your bike is in the way."
	if kind != "ladder" and Vector2(land.info.start[0], land.info.start[1]).distance_to(at) < 4.5: return "Not here. This is where you walk in."
	if kind != "ladder" and land.beds.any(func(b): return Vector2(b[0], b[1]).distance_to(at) < 4.0): return "There's too much brush here."
	for s in list(): if origin(s).distance_to(at) < 4.0: return "That's right on top of your other stand."
	for k in ["x", "z", "a", "tx", "tz", "r"]: if e.has(k): e[k] = snappedf(e[k], 0.001)
	e["day"] = g.season.day; return e
func put(e: Dictionary) -> void: list().append(e); holding = ""; g.season.save(); show_all()
func take(e: Dictionary) -> void: list().erase(e); g.season.save(); show_all()

# ------------------------------------------------------------------ drawing them, and what runs into them
func show_all() -> void:
	for n in nodes: n.queue_free()
	nodes.clear(); floors.clear(); _trees.clear(); g.land.blocks = []
	for e in list():
		var o := origin(e); var n: Node3D
		match e.kind:
			"tower": n = Blinds.tower(); g.land.blocks.append(Vector3(o.x, o.y, 1.30))
			"ground": n = Blinds.ground(); g.land.blocks.append(Vector3(o.x, o.y, 1.12)); floors.append(Vector3(o.x, o.y, 1.55))
			_: n = Stands.ladder_stand(float(e.get("r", 0.193)))
		n.position = Vector3(o.x, g.land.height(o.x, o.y), o.y); n.rotation.y = -face(e); add_child(n); nodes.append(n)
	if g.sign_: g.sign_._at = Vector3(1e9, 0, 0)
## The back wall is out of your way while you go in and out
func door(e, open: bool) -> void:
	for i in mini(nodes.size(), list().size()): var d = nodes[i].get_node_or_null("door"); if d: d.visible = not (open and e != null and is_same(list()[i], e))
## Where something flying from a to b runs into the wall, floor or roof of a blind, or null. It goes through the windows
func stops(a: Vector3, b: Vector3):
	var best = null; var bt := 2.0
	for e in list():
		if not is_blind(e.kind): continue
		var o := origin(e); if Vector2(a.x, a.z).distance_to(o) > 2.5 + a.distance_to(b) and Vector2(b.x, b.z).distance_to(o) > 2.5: continue
		var x := Transform3D(Basis(Vector3.UP, -face(e)), Vector3(o.x, g.land.height(o.x, o.y), o.y)).affine_inverse(); var p := x * a; var q := x * b; var w: Dictionary = Blinds.TOWER if e.kind == "tower" else Blinds.GROUND; var H := Blinds.HALF
		for s: float in [1.0, -1.0]:
			if (p.x - s * H) * (q.x - s * H) < 0.0:
				var t := (s * H - p.x) / (q.x - p.x); var c := p.lerp(q, t); var hole: bool = absf(c.z) < w.u and c.y > w.lo and c.y < w.hi and (s > 0 or w.back)
				if absf(c.z) <= H and c.y > w.base and c.y < w.top and not hole and t < bt: bt = t
			if (p.z - s * H) * (q.z - s * H) < 0.0:
				var t := (s * H - p.z) / (q.z - p.z); var c := p.lerp(q, t); var hole: bool = absf(c.x) < w.u and c.y > w.lo and c.y < w.hi
				if absf(c.x) <= H and c.y > w.base and c.y < w.top and not hole and t < bt: bt = t
		for y: float in [w.base, w.top]:
			if y > 0.0 and (p.y - y) * (q.y - y) < 0.0: var t := (y - p.y) / (q.y - p.y); var c := p.lerp(q, t); if absf(c.x) <= H and absf(c.z) <= H and t < bt: bt = t
	return null if bt > 1.0 else a.lerp(b, bt)
