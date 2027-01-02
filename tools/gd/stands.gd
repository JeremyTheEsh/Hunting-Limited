extends SceneTree
## Your stands and blinds: how many you own, where they will go up, getting in and out, that an arrow goes out through a window and not a wall, that deer walk round a blind, and that it's all still there after saving
var bad := 0; var g
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
func _run(secs: float) -> void: for i in int(secs / 0.05): g._hands(0.05)
## Somewhere this will go up, looking from the middle outwards
func _find(kind: String, from: Vector2) -> Variant:
	for k in 2500:
		g.feet = from + Vector2.from_angle(k * 2.4) * (1.0 + k * 0.05); g.yaw = k * 0.7
		if kind == "ladder":
			var l: Array = g.land.near_trunks(g.feet, 3.0); if l.is_empty(): continue
			var q: Vector3 = l[0]; g.feet = Vector2(q.x, q.y) + Vector2.from_angle(k * 1.3) * (q.z + 0.6); g.yaw = atan2(g.feet.x - q.x, g.feet.y - q.y)
		var e = g.sets.fits(kind, g.feet, g.yaw); if e is Dictionary: return e
	return null
func _up(kind: String) -> Variant:
	for i in 5: if g.sets.holding != kind: g._stands()
	var n: int = g.season.stands.size(); g._act(); _run(26.0); return g.season.stands[-1] if g.season.stands.size() == n + 1 else null
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	g = current_scene; var S = g.season; S.slot = 7; g.ears.muted = true; S.fresh(); g.new_hunt(5); g.test = {"walk": ""}; g._no_deer(); g.mode = "ground"; var sets = g.sets
	say(S.stands.size() == 1 and sets.left("ladder") == 0 and sets.left("tower") == 1 and sets.left("ground") == 1, "a new or old season has its two ladder stands up already, and both blinds with you")
	for place in ["farm", "pocomoke"]:
		if g.land.id != place: g.travel(place); g.new_hunt(5); g._no_deer(); g.mode = "ground"
		print("--- ", place); var r := RandomNumberGenerator.new(); r.seed = 4; var fit := 0; var tried := 0; var why := {}; var blind := {"tower": 0, "ground": 0}
		for i in 220:
			var p: Vector2 = Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * float(g.land.walk - 20.0); if place == "farm" and p.x > 100.0: continue
			for k in blind: if sets.fits(k, p, r.randf() * TAU) is Dictionary: blind[k] += 1
			var l: Array = g.land.near_trunks(p, 5.0); if l.is_empty(): continue
			var q: Vector3 = l[0]; if q.z < 0.11: continue
			g.feet = Vector2(q.x, q.y) + Vector2.from_angle(r.randf() * TAU) * (q.z + 0.6); g.yaw = atan2(g.feet.x - q.x, g.feet.y - q.y); var e = sets.fits("ladder", g.feet, g.yaw); tried += 1
			if e is Dictionary: fit += 1
			else: why[e] = why.get(e, 0) + 1
		print("       ", why); say(fit > tried * 0.12, "a ladder stand goes on %d of %d trees thick enough to look at" % [fit, tried]); say(blind.tower > 15 and blind.ground > 15, "a tower blind fits at %d and a ground blind at %d of 220 places" % [blind.tower, blind.ground])
		# the ladder stand that came with the place: down, somewhere else, in and out
		g.feet = g.LADDER; g.yaw = 0.0; g._stands(); _run(1.0); g._auto_mv = Vector2(0, -1); _run(0.1); g._auto_mv = Vector2.ZERO; say(S.stands.size() >= 1 and sets.home() != null and g.chore.is_empty(), "walking off gives up taking it down")
		g.feet = g.LADDER; g._stands(); _run(22.0); say(sets.home() == null and sets.left("ladder") == 1, "the stand that came with the place comes down"); say(g.perch.get("gone", false) and g._reach().is_empty(), "and there's nothing there to climb")
		for kind in ["ladder", "tower", "ground"]:
			if sets.left(kind) == 0: continue
			var at = _find(kind, Vector2(-40, 20)); say(at != null, "there's a place for the %s" % sets.WORDS[kind]); if at == null: continue
			var e = _up(kind); say(e != null, "it goes up"); if e == null: print("   ", g._reach(), g.chore, sets.holding, g.feet); continue
			g.feet = sets.foot(e); var h0: float = g.land.height(g.feet.x, g.feet.y); g.gear.has_bow = true; g._act(); var hi := 0.0; var jump := 0.0; var was: Vector3 = g._eye()
			for i in 260: g._hands(0.05); hi = maxf(hi, g._eye().y - h0); jump = maxf(jump, was.distance_to(g._eye())); was = g._eye()
			var tall: float = was.y - h0; var w: Array = {"ladder": [6.0, 7.3], "tower": [4.0, 5.1], "ground": [0.9, 1.6]}[kind]
			say(g.mode == "stand" and tall > w[0] and tall < w[1], "you can get into it, eye %.1f m up" % tall); say(jump < 0.35, "smoothly (%.2f m at most in a twentieth of a second)" % jump); say(g.gear.has_bow == (kind == "ground"), "bow %s" % ("still in your hand" if kind == "ground" else "on the hook"))
			g._auto_mv = Vector2(1, 1); _run(3.0); g._auto_mv = Vector2.ZERO; say(Vector2(g._eye().x, g._eye().z).distance_to(sets.origin(e)) < 0.75, "you stay on it when you step about")
			if sets.is_blind(kind):
				var out := 0; var eye: Vector3 = g._eye() - Vector3(0, 0.10, 0); var f: float = sets.face(e); g.lean = Vector2.ZERO
				for a in range(-30, 31, 5): for p in range(-14, 3, 4): var d := Vector3(cos(f + deg_to_rad(a)) * cos(deg_to_rad(p)), sin(deg_to_rad(p)), sin(f + deg_to_rad(a)) * cos(deg_to_rad(p))); if sets.stops(eye, eye + d * 40.0) == null: out += 1
				say(out == 13 * 5, "%d of 65 arrows loosed out of the front window go out" % out); var up := Vector3(cos(f), 1.6, sin(f)); var low := Vector3(cos(f), -0.7, sin(f)); say(sets.stops(eye, eye + up * 5.0) != null and sets.stops(eye, eye + low * 5.0) != null, "up or down at the wall, they don't")
				var back := Vector3(-cos(f), 0, -sin(f)); say((sets.stops(eye, eye + back * 9.0) == null) == (kind == "tower"), "the back %s a window" % ("has" if kind == "tower" else "hasn't")); var fresh: float = sets.hides(sets.perch(e)); S.day += 4; say(sets.hides(sets.perch(e)) > fresh + 0.2 and fresh > 0.3, "it hides you better after a few days"); S.day -= 4
			g._act(); _run(12.0); say(g.mode == "ground" and g.feet.distance_to(sets.foot(e)) < 0.1, "and out again (%s, %.2f m from its foot, climb %.2f)" % [g.mode, g.feet.distance_to(sets.foot(e)), g.climb])
			if sets.is_blind(kind):
				var o: Vector2 = sets.origin(e); g._auto_mv = Vector2(0, 1); g.yaw = atan2(-(o.x - g.feet.x), -(o.y - g.feet.y)); _run(3.0); g._auto_mv = Vector2.ZERO; say(g.feet.distance_to(o) > 1.2, "you can't walk through it")
				g._add_deer(null, {"who": "x", "info": S._buck(3), "kin": S._buck(3), "day": 9, "rut": 0.0}); var b: Buck = g.herd[0]; var near := 99.0; b.hunter = func() -> Vector3: return Vector3(900, 5, 900)
				for k in 8:
					var s: Vector2 = o + Vector2.from_angle(TAU * k / 8.0 + 0.03) * 14.0; b.pos = Vector3(s.x, g.land.height(s.x, s.y), s.y); b.state = Buck.TRAVEL; b.moving = true; b.yaw = atan2(-(o.x - s.x), -(o.y - s.y)); b.alarm = 0.0
					for i in 500: b.detour = o * 2.0 - s; b.timer = 9.0; b.nib_t = 0.0; b.want_speed = 1.2; b.step(0.05, 0.0); near = minf(near, Vector2(b.pos.x, b.pos.z).distance_to(o))
				say(near > 0.95, "a deer walking straight at it goes round (%.1f m at the nearest)" % near); g._no_deer()
		say(S.stands.size() == (3 if place == "farm" else 1), "%d up here now" % S.stands.size())
		var kept := JSON.stringify(S.stands); S.save(); S.stands = []; S.load_(); S.use(place); g._open_season(); say(JSON.stringify(S.stands) == JSON.stringify(JSON.parse_string(kept)) and sets.nodes.size() == S.stands.size(), "all still there after saving and opening again")
	# where they may not go, one thing to a tree, and deer who want to be where a blind is
	g.travel("farm"); g.new_hunt(5); g._no_deer(); g.mode = "ground"; var st := Vector2(g.land.info.start[0], g.land.info.start[1]); var over_ := 0
	for k in ["tower", "ground"]: for i in 64: for at in [st, g.bike.at, Vector2(g.land.beds[i % g.land.beds.size()][0], g.land.beds[i % g.land.beds.size()][1])]: if sets.fits(k, at + Vector2.from_angle(i * 0.7) * (1.0 + i % 3), i * 1.3) is Dictionary: over_ += int((at + Vector2.from_angle(i * 0.7) * (1.0 + i % 3) - sets.FOOT[k].x * Vector2(-sin(i * 1.3), -cos(i * 1.3))).distance_to(at) < 2.6)
	say(over_ == 0, "no blind goes up over your bike, where you walk in, or on a deer's bed")
	for s in S.stands: if s.has("tx"):
		var q := Vector2(s.tx, s.tz); var two := 0; for i in 16: g.feet = q + Vector2.from_angle(TAU * i / 16) * 0.95; g.yaw = atan2(g.feet.x - q.x, g.feet.y - q.y); var c = g._climbable(); two += int(c != null and Vector2(c.x, c.y).distance_to(q) < 0.1); var n: int = S.cams.size(); g.cams.hang(g.feet, g.yaw); if S.cams.size() > n and Vector2(S.cams[-1].x, S.cams[-1].z).distance_to(q) < 0.6: two += 1
		say(two == 0, "no climber or camera on the tree a ladder stand is on"); S.cams = []
	for b3: Vector3 in g.land.blocks.slice(0, 2):
		var stuck := 0
		for i in 12:
			g._no_deer(); g._add_deer(null, {"who": "x", "info": S._buck(3), "kin": S._buck(3), "day": 9, "rut": 0.0}); var d: Buck = g.herd[0]; d.rng.seed = i * 977 + 5; d.hunter = func() -> Vector3: return Vector3(900, 5, 900); var p := Vector2(b3.x, b3.y) + Vector2.from_angle(i * 0.52) * 8.0; d.pos = Vector3(p.x, g.land.height(p.x, p.y), p.y)
			d.state = Buck.FEED if i % 2 else Buck.CURIOUS; d.goal = Vector2(b3.x, b3.y); d.moving = true; d.timer = 9.0; d.fed = 9999.0; var got := false
			for k in 1600: d.step(0.05, 0.0); if not d.moving and d.speed < 0.05 or d.state == Buck.TRAVEL: got = true; break
			stuck += int(not got)
		say(stuck == 0, "deer who set out for a spot inside it stop beside it (%d of 12 kept circling)" % stuck)
	g._no_deer(); var new_ := {"kind": "tower", "x": 3.0, "z": 3.0, "a": 0.0, "day": 20}; var keep: Array = S.stands; S.stands = [new_]; S.day = 20; var first: float = sets.hides({"kind": "tower", "e": new_}); S.next_year(); say(first < 0.5 and sets.hides({"kind": "tower", "e": new_}) > 0.79, "by the next season deer are used to a blind"); S.stands = keep
	S.stands = []; var was_: Dictionary = S._sound({"stands": null, "tacks": {}, "signs": []}, "signs"); say(was_ == {} and S._sound({"stands": null}, "stands").size() == 1 and S._sound({"tacks": {}}, "tacks") == [], "a damaged save starts those over instead of stopping halfway"); S.stands = keep
	# back where it came from
	g.travel("farm"); g.new_hunt(5); g._no_deer(); g.mode = "ground"; say(S.stands.size() == 3, "the farm's are where you left them"); var lad = S.stands.filter(func(q): return q.kind == "ladder")[0]; g.feet = sets.foot(lad); g._stands(); _run(22.0)
	g.feet = Scenery.STAND_TREE + Vector2(0.9, 0.0); g.yaw = PI / 2; var e2 = _up("ladder"); say(e2 != null and sets.home() != null, "and a stand goes back on the old tree"); g.feet = g.LADDER; say(not g._reach().is_empty() and g._reach()[0] == "climb", "and can be climbed")
	g._stands(); g.chore = {}; say(sets.cycle().begins_with("All four"), "with all four up there's nothing left to get out")
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
