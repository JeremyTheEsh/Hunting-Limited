extends SceneTree
## Sign stays where it is until it has worn away, whoever dies or moves in. And the trail cameras: both properties, day and night, never ahead of the clock,
## nobody who was hidden, and a dead deer only if he was still walking
var bad := 0; var g
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
func _lie() -> Dictionary:                      # everything on the ground now, by kind
	var o := {"scrape": [], "rub": [], "bed": []}
	for q in g.sign_.scrapes: o.scrape.append(Vector2(q.x, q.y))
	for c in g.sign_.get_children(): if c is Decal and not c.is_queued_for_deletion(): for k in ["rub", "bed"]: if (c.texture_albedo.resource_path as String).contains("sign_" + k): o[k].append(Vector2(c.position.x, c.position.z))
	return o
func _lay(day: int) -> Dictionary:
	for c in g.sign_.get_children(): g.sign_.remove_child(c); c.free()
	g.season.day = day; g.sign_.lay(g.land, day, g.season.bucks); return _lie()
func _kept(a: Dictionary, b: Dictionary) -> Dictionary:
	var o := {}; for k in a: o[k] = a[k].filter(func(p): return b[k].any(func(q): return q.distance_to(p) < 0.05)).size()
	return o
func _hang(n: int) -> void:                     # a camera beside a trail, looking at it with a clear view
	var R := RandomNumberGenerator.new(); R.seed = 4; var go := 0
	while g.season.cams.size() < n and go < 4000:
		go += 1; var rt: PackedVector2Array = g.land.routes[R.randi() % g.land.routes.size()].pts; var i := R.randi_range(6, rt.size() - 7); var d := (rt[i + 1] - rt[i - 1]).normalized(); var p := rt[i] + Vector2(-d.y, d.x) * 5.0; var f := rt[i] - p
		var c := {"id": g.season.cams.size() + 1, "name": "x", "x": p.x, "z": p.y, "yaw": atan2(-f.x, -f.y), "photos": [], "set": 0, "upto": 0}; if g.cams.shows(c, rt[i].x, rt[i].y, g.cams._along(rt, i)) and g.land.room(p, 0.3): g.season.cams.append(c)
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	g = current_scene; var S = g.season; var C = g.cams; S.slot = 0; g.ears.muted = true; g.test = {"walk": ""}; var T := preload("res://scripts/trails.gd")
	for place in ["farm", "pocomoke"]:
		if g.land.id != place: g.travel(place)
		print("--- ", place); var all := {"scrape": 0, "rub": 0, "bed": 0}; var still := all.duplicate(); var moved := 0; var shot := 0
		for s in 3 if place == "farm" else 1:
			S.fresh(); S.place = place; S._stock(); T.lay(g.land, S.trails, 1); var was := _lay(0)
			for day in range(1, 20):
				if day % 5 == 0: S.bucks.remove_at(0); shot += 1      # one is shot
				if day % 7 == 0: S.bucks.append(S._buck(2))            # and one moves in
				var now := _lay(day); var k := _kept(was, now); for q in all: all[q] += was[q].size(); still[q] += k[q]
				was = now
			var before := _lay(20); S.bucks = S.bucks.slice(1); var after := _lay(20); var k2 := _kept(before, after); for q in k2: moved += before[q].size() - k2[q]
			var j = JSON.parse_string(JSON.stringify(S.signs)); S.signs = j; S.bucks = []; var k3 := _kept(before, _lay(20)); for q in k3: moved += before[q].size() - k3[q]
		for q in [["scrape", 82], ["rub", 82], ["bed", 72]]: say(100.0 * still[q[0]] / all[q[0]] >= q[1], "%d of 100 %ss are still there the next day, with %d bucks shot meanwhile" % [roundi(100.0 * still[q[0]] / all[q[0]]), q[0], shot])
		say(moved == 0, "nothing moves when a buck is shot, or after saving and opening again")
	# ------------------------------------------------ cameras
	print("--- trail cameras"); var R := RandomNumberGenerator.new(); R.seed = 11; S.fresh(); S.place = g.land.id; S._stock(); g.cfg.stand = 0; g.travel("farm"); g.travel("pocomoke"); _hang(4); say(S.cams.size() == 4, "four hung in Pocomoke")
	S.day = 0; g.travel("farm"); for i in 12: g._next_day()
	g.travel("pocomoke"); g.cfg.go = 900; g.test = {"walk": "", "cfg-go": ""}; var t0 := Time.get_ticks_usec(); C.catch_up(12 * 1440 + 900, R); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var n := 0; var days := {}
	for c in S.cams: n += c.photos.size(); for p in c.photos: days[int(p.day)] = true
	say(n > 7 and days.size() >= 5, "twelve days hunting the farm, and the Pocomoke cameras took %d pictures on %d of them" % [n, days.size()]); say(ms < 1500, "catching up takes %.0f ms" % ms)
	var midday := 0; var late := 0; var dup := 0; var out_ := 0
	for i in 150:
		for c in S.cams: c.photos = []; c.upto = (i % 25 + 1) * 1440 + 560
		C.catch_up((i % 25 + 1) * 1440 + 920, R); for c in S.cams: for p in c.photos: midday += 1; if C.when(p) <= (i % 25 + 1) * 1440 + 560 or C.when(p) > (i % 25 + 1) * 1440 + 920: out_ += 1
	say(midday >= 15 and midday < 300 and out_ == 0, "between a morning and an evening hunt: %d pictures from four cameras in 150 days, all from those hours" % midday)
	for i in 30:
		for c in S.cams: c.photos = []; c.upto = i * 1440 + 1080
		S.day = i + 1; g.go_at = 330.0; g.t = 0; g.clock_shift = 0; C.catch_up(S.day * 1440 + 330, R); for c in S.cams: for p in C.on_card(c) + c.photos: if C.when(p) > S.day * 1440 + 330: late += 1
		var had: int = S.cams[0].photos.size(); C.catch_up(S.day * 1440 + 330, R); dup += S.cams[0].photos.size() - had
	say(late == 0, "at 5:30 in the morning nothing on any card is from later"); say(dup == 0, "looking twice doesn't make more")
	var c0: Dictionary = S.cams[0]; c0.photos = [{"day": 9, "min": 500, "who": "doe", "x": 0.0, "z": 0.0, "yaw": 0.0, "head": "up", "new": true}]; S.day = 9; say(C.on_card(c0).is_empty(), "an old save's picture from 8:20 isn't there yet at 5:30"); g.go_at = 520.0; say(C.on_card(c0).size() == 1, "and is at 8:40")
	# a save from before 1.8
	S.cams = [{"id": 1, "name": "a", "x": 3.0, "z": 4.0, "yaw": 1.0, "photos": [{"day": 8, "min": 1300, "who": "doe", "x": 3.0, "z": 9.0, "yaw": 0.0, "head": "up", "pulled": true}], "set": 2}]; S.other = {"farm": {"bucks": [], "ladies": [S._lady(3)], "cams": [{"id": 2, "name": "b", "x": 3.0, "z": 4.0, "yaw": 1.0, "photos": [], "set": 4}]}}; S._bring_up(S); S._bring_up(S.other.farm)
	say(int(S.cams[0].upto) == 9 * 1440 + 540 and S.cams[0].photos.size() == 1 and int(S.other.farm.cams[0].upto) == 4 * 1440 + 1050, "cameras from an old save carry on from where they were, pictures and all")
	# what you've already pulled stays yours, and waiting for a hit deer doesn't stop the cameras
	S.fresh(); S.place = g.land.id; S._stock(); T.lay(g.land, S.trails, 1); _hang(4); for c in S.cams: for i in 24: c.photos.append({"day": 0, "min": i, "who": "doe", "x": 0.0, "z": 0.0, "yaw": 0.0, "head": "up", "pulled": true})
	S.day = 20; for c in S.cams: c.upto = 0
	C.catch_up(20 * 1440 + 900, R); say(S.cams.all(func(c): return c.photos.filter(func(p): return p.get("pulled", false)).size() == 24 and c.photos.size() <= 48), "three weeks of new pictures push out none you'd already pulled")
	var night := 0; for i in 12:
		S.day = 5; g.new_hunt(40 + i); g._no_deer(); g._add_deer(null, {"who": "x", "info": S.bucks[0], "kin": S.bucks[0], "day": 9, "rut": 0.0}); g.hurt = g.herd[0]; for c in S.cams: c.photos = []; c.upto = S.day * 1440 + int(g.minute())
		g._let_lie(600.0); for c in S.cams: for p in c.photos: night += 1; if str(p.who) == str(S.bucks[0].id): say(false, "he was photographed after he was hit")
	g.hurt = null; say(night > 10, "waiting until morning for a hit deer, 12 nights: %d pictures, none of him" % night); g._no_deer(); g.playing = false; g.paused = false
	# hidden deer, dead deer
	S.fresh(); S.place = g.land.id; S._stock(); T.lay(g.land, S.trails, 1); _hang(1); var cam: Dictionary = S.cams[0]; var tree := false; var f := Vector2(-sin(cam.yaw), -cos(cam.yaw)); var hid := 0; var seen := 0
	for k in 3000:
		var p := Vector2(R.randf_range(-400, 400), R.randf_range(-400, 400)); var c := {"x": p.x, "z": p.y, "yaw": R.randf() * TAU}; var q := p + Vector2(-sin(c.yaw), -cos(c.yaw)) * 8.0
		if C.shows(c, q.x, q.y, c.yaw + PI / 2): seen += 1
		else: hid += 1
		for t: Vector3 in g.land.near_trunks(q, 1.0): if t.z > 0.28 and g.land.depth(t.x, t.y) < 0.01: var a := Vector2(t.x, t.y); var w := Vector2.from_angle(R.randf() * TAU); var e := a - w * 3.0; var d := a + w * (t.z + 0.5); tree = tree or C.shows({"x": e.x, "z": e.y, "yaw": atan2(-w.x, -w.y)}, d.x, d.y, atan2(-w.x, -w.y))
	say(not tree, "a deer standing end-on behind a big trunk is never photographed"); say(seen > 1000 and hid > 200, "of 3000 random views %d are clear enough and %d aren't" % [seen, hid])
	g.new_hunt(5); g._no_deer(); S.day = 4; cam.photos = []; g._add_deer(null, {"who": "x", "info": S._buck(3), "kin": S._buck(3), "day": 9, "rut": 0.0}); var d: Buck = g.herd[0]; var at := Vector2(cam.x, cam.z) + f * 5.0; d.pos = Vector3(at.x, g.land.height(at.x, at.y), at.y); d.yaw = float(cam.yaw) + PI / 2
	d.state = Buck.DOWN; for i in 400: g.t += 1.0; C.watch(1.0)
	say(cam.photos.is_empty(), "a dead deer in front of a camera for six minutes: no pictures"); d.state = Buck.TRAVEL; for i in 100: g.t += 1.0; C.watch(1.0)
	say(cam.photos.size() == 3, "a live one: one every 45 seconds"); say(int(cam.upto) == S.day * 1440 + int(g.minute()), "and it has kept count of the time")
	g._no_deer(); print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
