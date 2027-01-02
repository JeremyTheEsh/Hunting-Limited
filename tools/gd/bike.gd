extends SceneTree
## The e-bike: on and off, where it will and won't go, looking at a camera from the saddle, and what deer make of it: most let it roll by, and those near leave if it stops
var bad := 0; var g
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
func _run(secs: float) -> void: for i in int(secs / 0.05): g._hands(0.05)
func _deer(i: int, doe: bool, off: float, wary := 0.1) -> Buck:
	g._no_deer(); var S = g.season; var info = null if doe else S._buck(3); if info != null: info.wary = wary
	g._add_deer(null, {"who": "x", "doe": doe, "info": info, "kin": S._lady(3) if doe else info, "day": 9, "rut": 0.0}); var d: Buck = g.herd[0]; d.rng.seed = i * 7919 + 3; var p := Vector2(0, off).rotated(i * 0.7); var at := Vector2(-60, 20) + p
	d.pos = Vector3(at.x, g.land.height(at.x, at.y), at.y); d.alarm = 0.05; d.state = Buck.FEED if i % 2 else Buck.TRAVEL; d.moving = true; d.timer = 90.0; d.light = 1.0; d.upright = 1.0; return d
## Ride past at this distance, then maybe stop. Shares that left: [while it rolled by, after]
func _pass(doe: bool, off: float, stop: bool, n := 32) -> Array:
	var early := 0; var late := 0
	for i in n:
		var d := _deer(i, doe, off); var c := Vector2(-60, 20); var along := Vector2.from_angle(i * 0.7); var h := [Vector3.ZERO]; var gone := false
		d.hunter = func() -> Vector3: return h[0]
		for k in 360:
			var s := -55.0 + k * 0.1 * 4.4; if stop: s = minf(s, 0.0)
			if stop and s >= 0.0 and k * 0.1 > 55.0 / 4.4 + 12.0: break
			var p := c + along * s; h[0] = Vector3(p.x, g.land.height(p.x, p.y) + 1.6, p.y); d.rider = true; d.step(0.1, 0.25); if d.leaving or d.state >= Buck.FLEE: gone = true
			if s > 55.0: break
		if gone: early += 1; continue
		d.rider = false
		for k in (160 if stop else 40): d.step(0.1, 0.0); if d.leaving or d.state >= Buck.FLEE: gone = true
		if gone: late += 1
	return [100.0 * early / n, 100.0 * late / n]
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	g = current_scene; var S = g.season; S.slot = 7; g.ears.muted = true; S.fresh(); g.test = {"walk": ""}; var b = g.bike
	for place in ["farm", "pocomoke"]:
		if g.land.id != place: g.travel(place)
		g.new_hunt(5); g._no_deer(); print("--- ", place); say(g.mode == "ground" and g.feet.distance_to(b.at) < 3.6 and not b.on, "it's parked beside you, %.1f m away" % g.feet.distance_to(b.at)); say(g.land.room(b.at, 0.6), "clear of the trees")
		g.feet = b.at + Vector2(0.9, 0); g.gear.has_bow = true; say(not g._reach().is_empty() and g._reach()[0] == "ride", "you can get on"); g._act(); _run(5.0); say(g.mode == "ride" and not g.gear.has_bow, "you're on, bow on your back"); g.gear.ask("bow"); _run(0.5); say(not g.gear.busy() and not g.gear.has_bow, "your hands stay on the bars")
		# a minute of riding about: never through a tree, never over the fence or in the water
		var r := RandomNumberGenerator.new(); r.seed = 8; var worst := 9.0; var far := 0.0; var fast := 0.0; var deep := 0.0; var hop := 0.0; var was: Vector3 = g._eye(); var side0: float = signf(b.at.x - g.fence(b.at.y)) if g.land.info.fence else 0.0; var crossed := false
		g._auto_mv = Vector2(0, 1); if g.land.info.fence: g.yaw = PI / 2 if side0 < 0 else -PI / 2
		for i in 4800:
			if i % 90 == 0 and i > 0: g.yaw += r.randf_range(-1.6, 1.6)
			if b.speed < 0.2 and i % 90 > 50: g.yaw += 0.06
			var p0: Vector2 = b.at; g._hands(0.025); far += p0.distance_to(b.at); fast = maxf(fast, b.speed); deep = maxf(deep, g.land.depth(b.at.x, b.at.y)); hop = maxf(hop, was.distance_to(g._eye())); was = g._eye()
			for t: Vector3 in g.land.near_trunks(b.at, 1.0): worst = minf(worst, Vector2(t.x, t.y).distance_to(b.at) - t.z)
			if g.land.info.fence and signf(b.at.x - g.fence(b.at.y)) != side0: crossed = true
		say(far > 120.0 and fast > 3.5 and fast < 7.0, "two minutes of riding goes %.0f m, %.1f m a second at the quickest" % [far, fast]); say(worst > 0.0, "never through a trunk (%.2f m to spare)" % worst); say(not crossed and deep < 0.55, "never over the fence or into deep water (%.2f m)" % deep); say(hop < 0.35, "smoothly (%.2f m at most in a fortieth of a second)" % hop)
		g._auto_mv = Vector2(0, -1); _run(1.5); g._auto_mv = Vector2.ZERO; _run(1.5); say(absf(b.speed) < 0.9 and g._reach()[0] == "unride", "it stops"); var at: Vector2 = b.at; var w = b.side(); say(w != null, "there's room to get off"); g._act(); _run(2.0); say(g.mode == "ground" and g.feet.distance_to(at) < 1.7 and not b.on, "and you're off beside it")
		g.feet = Vector2(60, 60); g.new_hunt(6); g._no_deer(); say(g.mode == "ground" and not b.on and g.feet.distance_to(b.at) < 3.6, "next hunt it's back where you start")
	# a camera from the saddle
	g.travel("farm"); g.new_hunt(5); g._no_deer(); g.mode = "ride"; b.at = Vector2(-60, 20); b.get_on(); g.feet = b.at; S.cams = [{"x": -58.0, "z": 20.0, "y": 0.0, "yaw": 0.0, "name": "one", "photos": []}]; say(g._reach()[0] == "cam", "you can check a camera from the saddle"); b.seen_cam = S.cams[0]; say(g._reach()[0] == "unride", "then get off if you like"); b.speed = 4.0; say(g._reach().is_empty(), "not while you're rolling"); b.speed = 0.0; S.cams = []
	b.still = 0.0; g._auto_mv = Vector2.ZERO; _run(8.0); var early: bool = b.rolling(); _run(6.0); say(early and not b.rolling(), "you have about twelve seconds stopped before you're a hunter again")
	# creeping up in little hops isn't riding by
	b.at = Vector2(-60, 20); b.get_on(); var stays := true
	for i in 6: g._auto_mv = Vector2(0, 1); _run(0.9); g._auto_mv = Vector2(0, -1); _run(1.0); g._auto_mv = Vector2.ZERO; _run(9.0); stays = stays and b.rolling()
	say(not stays, "tapping the throttle now and then doesn't keep them calm"); g._auto_mv = Vector2(0, 1); g.yaw = b.way; for i in 240: g._hands(0.05); if b.ran > 4.0: break
	say(b.rolling(), "really riding on does"); g._auto_mv = Vector2.ZERO
	# a second press in the middle of a job does nothing, and the noise stops with you
	g.new_hunt(5); g._no_deer(); g.packed = true; var k0 := 0
	for tr: Vector3 in g.land.near_trunks(g.feet, 60.0): if tr.z > 0.12 and tr.z < 0.3 and k0 == 0: k0 = 1; g.feet = Vector2(tr.x + tr.z + 0.6, tr.y); g.yaw = PI / 2; b.at = g.feet + Vector2(0.3, 0.3)
	g._act(); g._act(); _run(0.4); g._act(); _run(3.0); say(g.mode == "ride" and g.packed and g.pieces.is_empty(), "pressing twice with a climber on your back: on the bike, climber still with you"); g.packed = false; b.speed = 0.0
	g.ears.muted = false; for i in 60: g.ears.bike(4.4, 1.0, 0.05)
	var loud: float = g.ears.loops["bike_roll"].volume_db if g.ears.loops.has("bike_roll") else 0.0; g.playing = true; g.paused = true; for i in 90: g._process(0.05)
	say(loud > -30.0 and g.ears.loops["bike_roll"].volume_db < -60.0, "and it goes quiet when you stop to read a menu (%.0f, then %.0f dB)" % [loud, g.ears.loops["bike_roll"].volume_db]); g.ears.muted = true; g.playing = false; g.paused = false
	# ride up, hop off, get the bow out and draw: does he stand for it?
	for q: Array in [[13.0, 3], [18.0, 4], [25.0, 5]]:
		var shot := 0
		for i in 24:
			var d := _deer(i, i % 2 == 0, q[0]); d.state = Buck.FEED; d.goal = Vector2(d.pos.x, d.pos.z); d.moving = false; d._browse = true; d.timer = 30.0; d.hunter = func() -> Vector3: return Vector3(-60, g.land.height(-60, 20) + 1.6, 20)
			for k in 60: d.rider = true; d.step(0.1, 0.25)
			if d.leaving or d.state >= Buck.FLEE: continue
			d.rider = false; for k in 65: d.step(0.1, 0.6 if k < 45 else 0.15)          # 1.3 s to get off, 2.2 for the bow, one to draw it, and two to aim
			if not (d.leaving or d.state >= Buck.FLEE): shot += 1
		say(shot <= q[1], "ride up to %d yards, hop off and draw: %d of 24 still stand there" % [roundi(q[0] / 0.9144), shot])
	# what the deer make of it
	for q: Array in [["does", true], ["bucks", false]]:
		var near := _pass(q[1], 25.0, false); var wide := _pass(q[1], 60.0, false); var halt := _pass(q[1], 35.0, true); var past := _pass(q[1], 130.0, true)
		say(near[0] < 35, "%d of 100 %s 27 yards off move away as you ride by" % [near[0], q[0]]); say(wide[0] < 20, "%d of 100 at 65 yards" % wide[0]); say(halt[0] + halt[1] > 90, "stop 38 yards off and %d of 100 leave" % (halt[0] + halt[1])); say(past[0] + past[1] < 10, "stop 140 yards off and %d of 100 do" % (past[0] + past[1]))
	var lie := _deer(2, false, 30.0); lie.state = Buck.BED; lie.rider = true; lie.hunter = func() -> Vector3: return Vector3(-60, 5, 20)
	for k in 60: lie.step(0.1, 0.2)
	say(lie.state == Buck.BED, "a bedded buck lies still as you go by")
	g._no_deer(); print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
