extends SceneTree
## How deer take to the calls, and what becomes of the scrapes you make: who comes to rattling and who to a doe bleat, that too much of either
## works against you, that about 15 in 100 mock scrapes are found and the rest are gone in a few days, and that a buck who keeps one goes to it.
var bad := 0; var g
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
## One deer, calm and on his feet, 70 yards off on the flat of the woods, and the hunter up a stand
func _deer(n: int, doe: bool, bold: float, age: int, rut: float) -> Buck:
	g._no_deer(); var info = null if doe else g.season._buck(age); if info != null: info.bold = bold - 0.15 * rut; info.wary = 0.05
	g._add_deer(null, {"who": "x", "doe": doe, "info": info, "kin": g.season._lady(3) if doe else info, "day": 9, "rut": rut}); var d: Buck = g.herd[0]; d.rng.seed = n * 7919 + 13; if doe: d.boldness = bold
	var at := Vector2(-64, 0).rotated(0.7 * (n % 9)); d.pos = Vector3(at.x, g.land.height(at.x, at.y), at.y); d.alarm = 0.05; d.state = Buck.TRAVEL; d.moving = true; d.timer = 9.0; d.hunter = func() -> Vector3: return Vector3(0, 7, 0)
	d.yaw = 2.0 + n; return d
func _share(call: String, doe: bool, bold: float, age: int, rut: float, n := 60) -> Array:
	var come := 0; var left := 0
	for i in n:
		var d := _deer(i, doe, bold, age, rut); d.hear(Vector3(0, 7, 0), 90.0 if call == "rattle" else 76.0, call); if d.state == Buck.CURIOUS: come += 1
		elif d.leaving: left += 1
	return [100.0 * come / n, 100.0 * left / n]
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	g = current_scene; g.season.slot = 0; g.ears.muted = true; g.season.fresh(); g.new_hunt(5); g.air.speed = 0.6
	# ---- who comes to what
	var a := _share("rattle", false, 0.85, 5, 1.0); var b := _share("rattle", false, 0.30, 2, 1.0); var c := _share("rattle", true, 0.5, 3, 0.0)
	say(a[0] > 50, "rattling in the rut: %d of 100 bold old bucks come" % a[0]); say(b[0] < 30 and b[1] > 15, "and %d of 100 timid young ones, while %d slip away" % b); say(c[0] == 0, "no doe comes to a fight (%d)" % c[0])
	var q := _share("rattle", false, 0.85, 5, 0.0); say(q[0] < a[0], "it works less well before the rut (%d)" % q[0])
	var e := _share("bleat", true, 0.5, 3, 0.0); var f := _share("bleat", false, 0.30, 3, 0.3); var h := _share("bleat", false, 0.85, 3, 0.3)
	say(e[0] > 40, "a doe bleat: %d of 100 does come" % e[0]); say(f[0] > 30 and f[0] > h[0] + 12, "%d of 100 easygoing bucks, %d of 100 aggressive ones" % [f[0], h[0]])
	# ---- one that comes gets there, and too much of it does the opposite
	var near := 0; var n_in := 0
	for i in 24:
		var d := _deer(i, false, 0.85, 5, 1.0); d.hear(Vector3(0, 7, 0), 90.0, "rattle"); if d.state != Buck.CURIOUS: continue
		n_in += 1; var best := 99.0; for k in 2400: d.step(0.05, 0.0); best = minf(best, d.to_hunter()); if d.state != Buck.CURIOUS: break
		if best < 30.0: near += 1
	say(n_in > 6 and near >= n_in * 0.6, "%d of %d bucks that came to rattling got within 33 yards in two minutes" % [near, n_in])
	var edgy := 0
	for i in 20:
		var d := _deer(i, false, 0.6, 3, 0.5); for k in 6: d.state = Buck.TRAVEL if d.state < Buck.FLEE else d.state; d.hear(Vector3(0, 7, 0), 76.0, "bleat"); d.clock += 15.0
		if d.alarm > 0.3: edgy += 1
	say(edgy >= 16, "six bleats in a minute and a half put %d of 20 bucks on edge" % edgy)
	var lying := _deer(3, false, 0.6, 3, 0.5); lying.state = Buck.BED; lying.hear(Vector3(0, 7, 0), 90.0, "rattle"); lying.hear(Vector3(0, 7, 0), 76.0, "bleat"); say(lying.state == Buck.BED, "a call doesn't jump him from his bed")
	# ---- mock scrapes
	var S = g.season; var r := RandomNumberGenerator.new(); r.seed = 11; var found := 0; var gone_by := 0; var N := 3000
	for i in N:
		S.day = 6; S.mocks = [{"x": 0.0, "z": 0.0, "a": 0.0, "s": 1.0, "fx": 1.0, "fz": 0.0, "day": 6, "fresh": 6, "by": "", "seed": 1}]; for k in 4: g.mocks.night(r); S.day += 1
		if S.mocks.is_empty(): gone_by += 1
		elif S.mocks[0].by != "": found += 1
	say(absf(100.0 * found / N - 15.0) < 2.5, "%.1f of 100 mock scrapes are found by a buck" % (100.0 * found / N)); say(found + gone_by == N, "the rest are gone after four days")
	var kept := 0; for i in 200:
		S.day = 6; S.mocks = [{"x": 0.0, "z": 0.0, "a": 0.0, "s": 1.0, "fx": 1.0, "fz": 0.0, "day": 6, "fresh": 6, "by": str(S.bucks[i % S.bucks.size()].id), "seed": 1}]; for k in 10: g.mocks.night(r); S.day += 1
		if not S.mocks.is_empty(): kept += 1
	say(kept > 180, "a buck keeps his open: %d of 200 still there ten days on" % kept)
	S.mocks[0].by = "nobody"; for k in 8: g.mocks.night(r); S.day += 1
	say(S.mocks.is_empty(), "with him dead it grows over")
	# ---- made by hand, with the key, and the buck who takes it over goes to it
	S.day = 8; var at = null
	for t: Vector3 in g.land.saplings(Vector2(-60, 0), 60.0):
		if at != null: break
		for k in 8:
			var feet := Vector2(t.x, t.y) + Vector2.from_angle(TAU * k / 8.0) * 1.6; var go = g.mocks.spot(feet, atan2(-(t.x - feet.x), -(t.y - feet.y))); var route := false
			if go is Array: for rt in g.land.routes: for p: Vector2 in rt.pts: if p.distance_to(go[0]) < 12.0: route = true
			if route: at = go; g.mode = "ground"; g.feet = feet; g.yaw = atan2(-(t.x - feet.x), -(t.y - feet.y)); break
	say(at != null, "there's a young tree by a trail to make one under"); g.playing = false; g._mock(); for i in 200: g._work(Vector2.ZERO, false, 0.05); g.gear.step(0.05, false, false)
	say(S.mocks.size() == 1, "raking the leaves back makes one"); g._mock(); say(g.chore.is_empty(), "and not a second one on top of it")
	if S.mocks.size() == 1:
		var he: Dictionary = S._buck(4); he.wary = 0.0; S.bucks[0] = he; S.mocks[0].by = he.id; var went := 0
		for i in 12:
			g._no_deer(); g._add_deer(null, {"who": "his", "info": he, "kin": he, "day": 8, "rut": 1.0, "scrape": g.mocks.of(he.id)}); var d: Buck = g.herd[0]; d.hunter = func() -> Vector3: return Vector3(400, 5, 400)
			for k in 16000: d.step(0.1, 0.0); if d._digging and d.nib_t > 0.0: went += 1; break
		say(went >= 5, "on %d of 12 evenings he stops and works it" % went)
	S.next_year(); say(S.mocks.is_empty(), "next year it's gone"); g._no_deer()
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
