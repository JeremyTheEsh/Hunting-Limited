extends SceneTree
## Tests the deer in res://deer against everything the game asks of him: family, saves, every gait, lying down, getting up, being hit, falling.
## Every line should start with ok. Run it after any change in deer/.
class Ground extends Land:
	var tilt := 0.0
	func height(_x: float, z: float) -> float: return z * tilt
var bad := 0; var _after := 0
func _process(_dt: float) -> bool:      # only reached again if a mistake cut the check short
	_after += 1; if _after > 5: print("\nSTOPPED EARLY: see the error above"); quit(1)
	return false
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
func fine(v: Vector3) -> bool: return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)
func _initialize() -> void:
	var at := "res://deer/%s.gd"
	var B: GDScript = load(at % "body"); var K: GDScript = load(at % "kin"); var H: GDScript = load(at % "horns"); print("checking ", at % "*"); var land := Ground.new(); await process_frame
	var img := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8)); B.set("shade_tex", img); B.in_woods(land, null); B.sky_light(Color(0.2, 0.2, 0.2)); B.sun_reach(90.0)
	var mk := func(look: Dictionary, age: int, doe := false, young := false, button := false): var b = B.new(); root.add_child(b); b.rng.seed = 5; b.setup(land, {"look": look, "age": age, "doe": doe, "young": young, "button": button}, 0.8, 9); return b
	var bred := func(s: int, doe := false) -> Dictionary: var r := RandomNumberGenerator.new(); r.seed = s; return K.born(r, doe)
	# ---- who he is
	var same := true; var fields := true; var lo := 99; var hi := 0; var t0 := Time.get_ticks_msec()
	for s in range(1, 41):
		var q: Dictionary = bred.call(s); var back: Dictionary = JSON.parse_string(JSON.stringify(q)); var age := 1 + s % 8; var a: Dictionary = K.measured(q, age); var b: Dictionary = K.measured(back, age)
		for k in ["gross", "net", "points", "left", "right", "beams", "spread", "tine", "base", "g", "h", "inch", "odd", "strays"]: if not a.has(k): fields = false
		if absf(float(a.gross) - float(b.gross)) > 0.01 or int(a.points) != int(b.points) or H.name_of(K.rack(q, age)) != H.name_of(K.rack(back, age)): same = false
		lo = mini(lo, int(a.points)); hi = maxi(hi, int(a.points)); if str(K.tell(back, age)) == "" or not K.marks(back) is Array or not H.words(K.rack(back, age)) is Array: fields = false
	say(same, "40 bucks come back from a save unchanged"); say(fields, "measured, words, marks and tell all answer in full"); say(lo <= 3 and hi >= 9, "racks run from %d to %d points" % [lo, hi]); print("       %.0f ms to grow and measure a buck" % ((Time.get_ticks_msec() - t0) / 80.0))
	var was := {"s": 12.5, "frame": 1.01, "build": 0.2, "tone": 0.1, "red": 0.0, "legs": 0.0, "white": 0.0, "black": 0.0, "salt": 0.0, "patch": 0.0, "ear": 1}; var OH: GDScript = load("res://scripts/horns.gd"); var OK: GDScript = load("res://scripts/kin.gd"); var off := 0.0; var pts := 0
	for s in range(1, 9):
		var r := RandomNumberGenerator.new(); r.seed = s * 9; var q := was.duplicate(); q["horn"] = OH.genes(r); q = JSON.parse_string(JSON.stringify(q)); var o: Dictionary = OK.measured(q, 4); var n: Dictionary = K.measured(q, 4); off = maxf(off, absf(float(o.gross) - float(n.gross))); pts = maxi(pts, absi(int(o.points) - int(n.points)))
	say(off < 15.0 and pts <= 1, "bucks from old saves keep their racks, give or take %.0f inches and %d points" % [off, pts])
	# ---- how he moves
	var q5: Dictionary = bred.call(7); t0 = Time.get_ticks_msec(); var d = mk.call(q5, 5); print("       %d ms to make him" % (Time.get_ticks_msec() - t0)); var hoofs := [0]; d.hoof.connect(func(p: Vector3, _hard: float): hoofs[0] += 1; if not fine(p): bad += 1)
	var miss := ["pose", "nose", "eyes", "heart", "strike", "dress", "busy", "stamp"].filter(func(m): return not d.has_method(m)); for v in ["lie", "jolt", "nib", "look", "hind", "sc", "phase"]: if not v in d: miss.append(v)
	say(miss.is_empty(), "everything the game calls is there" + ("" if miss.is_empty() else ": missing " + ", ".join(miss)))
	var who := [d]
	var run := func(sec: float, v: float, head: String, lk := 0.0, duck := 0.0, flag := false, dead := 0.0, turn := 0.0) -> Dictionary:
		var pos: Vector3 = who[0].get_meta("pos", Vector3.ZERO); var yaw: float = who[0].get_meta("yaw", 0.0); var clean := true; hoofs[0] = 0; var worst := 0.0; var last: Vector3 = who[0].heart(); var ot := 0.0
		for i in int(sec * 60.0):
			yaw += turn / 60.0; pos += Vector3(-sin(yaw), 0, -cos(yaw)) * v / 60.0; pos.y = land.height(pos.x, pos.z); who[0].pose(1.0 / 60.0, pos, yaw, v, head, lk, duck, flag, dead)
			var h: Vector3 = who[0].heart(); clean = clean and fine(h) and fine(who[0].nose()) and fine(who[0].eyes()); if i > 5: worst = maxf(worst, h.distance_to(last) * 60.0 - v)
			last = h; var f: Vector3 = who[0].nose() - who[0].eyes(); var real := angle_difference(yaw, atan2(-f.x, -f.z)); if v < 0.1 and Vector2(f.x, f.z).length() > 0.5 * f.length(): ot = maxf(ot, absf(angle_difference(real, who[0].look)))
		who[0].set_meta("pos", pos); who[0].set_meta("yaw", yaw); return {"clean": clean, "steps": hoofs[0], "jerk": worst, "off": ot, "h": last.y - pos.y}
	var st: Dictionary = run.call(3.0, 0.0, "up"); var f0: Vector3 = d.nose() - d.heart(); say(f0.z < -0.3 and absf(f0.x) < 0.25, "he faces -Z"); say(st.steps == 0, "standing still is silent"); var tall: float = st.h
	for c in [["graze", 0.0], ["down", 0.0], ["nibble", 0.0], ["peer", 0.0], ["walk", 0.4], ["walk", 0.85], ["trail", 1.3], ["up", 3.2], ["trail", 4.6], ["trail", 8.4], ["up", 9.5], ["up", 10.5]]:
		var o: Dictionary = run.call(4.0, c[1], c[0], 0.0, 0.0, c[1] == 9.5, 0.0, 0.3 if c[1] > 0.0 else 0.0); say(o.clean and (o.steps > 3 or c[1] < 0.1) and o.jerk < 4.0, "%-6s at %4.1f m/s, turning: %d hoof falls, chest never more than %.1f m/s off the pace" % [c[0], c[1], o.steps, o.jerk])
	run.call(3.0, 0.0, "up"); run.call(2.0, 0.0, "up", 0.8); var side: Vector3 = (d.nose() - d.eyes()).rotated(Vector3.UP, -d.get_meta("yaw")); say(d.look > 0.4 and side.x < -0.02, "told to look to his left (+0.8), he does, and says so (look = %.2f)" % d.look)
	var pe: Dictionary = run.call(25.0, 0.0, "peer"); say(pe.off < 0.45, "while he looks around, look stays within %.0f degrees of where his head really points" % rad_to_deg(pe.off)); run.call(2.0, 0.0, "up"); var by: float = run.call(1.0, 0.0, "up", 0.0, 0.38).h; say(by < tall - 0.2, "drops %.0f cm at the shot when told 38" % ((tall - by) * 100.0)); run.call(2.0, 0.0, "up")
	d.lie = 1.0; var n1 := 0; var low: float = tall; while low > tall - 0.3 and n1 < 200: low = run.call(0.05, 0.0, "up").h; n1 += 1
	say(n1 < 200, "beds down in %.1f s" % (n1 * 0.05)); run.call(6.0, 0.0, "up"); d.lie = 0.0; n1 = 0; run.call(0.05, 0.0, "up"); while d.busy() and n1 < 200: run.call(0.05, 0.0, "up"); n1 += 1
	say(run.call(1.5, 0.0, "up").h > tall - 0.06 and n1 < 170, "gets up in %.1f s" % (n1 * 0.05)); d.lie = 1.0; run.call(8.0, 0.0, "up"); d.lie = 0.0; var bolt: Dictionary = run.call(3.0, 9.5, "up", 0.0, 0.0, true); say(bolt.clean and bolt.h > tall - 0.25, "bolts straight out of his bed")
	d.set_meta("pos", Vector3(300, 0, -200)); say(run.call(1.0, 0.85, "walk").clean and d.heart().distance_to(d.get_meta("pos")) < 1.6, "turns up somewhere else without a trail of legs behind him")
	land.tilt = 0.3; var hill: Dictionary = run.call(5.0, 0.85, "walk"); say(hill.clean and absf(hill.h - tall) < 0.22, "climbs a steep bank"); land.tilt = 0.0; run.call(2.0, 0.0, "up"); d.jolt = 1.0; say(run.call(1.0, 10.5, "up").clean, "kicks at the hit and runs"); d.stamp(); say(run.call(1.0, 0.0, "peer").clean, "stomps")
	# ---- where the arrow goes
	run.call(3.0, 0.0, "up"); var hp: Vector3 = d.heart(); var yw: float = d.get_meta("yaw"); var ax := Vector3(1, 0, 0).rotated(Vector3.UP, yw); var fw := Vector3(0, 0, -1).rotated(Vector3.UP, yw); var hit := func(o: Vector3) -> Dictionary: return d.strike(hp + o - ax * 1.5, hp + o + ax * 1.5)
	var h1: Dictionary = hit.call(Vector3(0, 0.07, 0)); say(h1.has("pos") and h1.get("where") == "body" and h1.organs.has("lungL") and h1.organs.has("lungR"), "behind the shoulder, broadside: %s" % str(h1.get("organs", {}).keys())); say((hit.call(Vector3(0, 0.45, 0)) as Dictionary).is_empty(), "over his back is a miss"); say((hit.call(Vector3(0, -0.36, 0) + fw * 0.03) as Dictionary).get("where", "miss") in ["miss", "leg"], "under his chest is a miss or a leg"); say((hit.call(fw * -0.32) as Dictionary).get("organs", {}).has("gut"), "a foot too far back is gut"); say(d.strike(d.eyes() - ax, d.eyes() + ax).get("where", "miss") == "head", "at the eye is the head")
	var n0: Vector3 = d.nose(); d.visible = false; say(fine(n0) and d.nose().distance_to(n0) < 0.01, "nose and eyes still work while he is hidden"); d.visible = true; for i in 120: d.pose(1.0 / 60.0, d.get_meta("pos"), yw, 0.0, "down", 0.0, 0.0, false, minf(1.0, i / 40.0))
	say(d.heart().y < 0.45, "falls over dead"); var held := [weakref(d.mover), weakref(d.mover.neck), weakref(d.mover.run)]; d.free()
	say(held.all(func(w: WeakRef) -> bool: return w.get_ref() == null), "is let go for good when he's taken away")      # before 1.7.3 he never was, and the game crashed as it closed
	# ---- all of them, and what they cost
	var hts := []; for c in [[1, false, false, false], [3, false, false, false], [6, false, false, false], [3, true, false, false], [0, true, true, false], [0, false, true, true]]: d = mk.call(bred.call(30 + hts.size(), c[1]), c[0], c[1], c[2], c[3]); who[0] = d; hts.append(snappedf(run.call(1.0, 0.85, "walk").h, 0.01)); d.free()
	say(hts[4] < hts[3] and hts[3] < hts[2] and hts[0] < hts[2], "chest heights: yearling %s, 3 %s, 6 %s, doe %s, doe fawn %s, button buck %s" % hts); var herd := []; for i in 8: herd.append(mk.call(bred.call(60 + i, i % 2 == 0), 2 + i % 5, i % 2 == 0)); for b in herd: b.dress(false)
	var us := 1e9                     # the best of ten tries, so a busy computer doesn't make him look slow
	for go in 10:
		t0 = Time.get_ticks_usec()
		for i in 20: for b in herd: b.pose(1.0 / 60.0, Vector3((go * 20 + i) * 0.05, 0, 0), 0.0, 3.0, "up", 0.0, 0.0, false, 0.0)
		us = minf(us, (Time.get_ticks_usec() - t0) / 160.0)
	say(us < 500.0, "moving one deer takes %.0f microseconds of processor time" % us); var tris := [0]; var count := func(nd: Node, again: Callable) -> void:
		if nd is MeshInstance3D and nd.is_visible_in_tree() and nd.mesh: for s in nd.mesh.get_surface_count(): var ar: Array = nd.mesh.surface_get_arrays(s); tris[0] += (ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX] != null else ar[Mesh.ARRAY_VERTEX].size()) / 3
		for k in nd.get_children(): again.call(k, again)
	count.call(herd[1], count); print("       %d triangles on a buck out in the woods, before any thinning with distance" % tris[0]); print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
