extends Node3D
const Kit := preload("res://scripts/deer_kit.gd")
## Trail cameras. A photo only exists if a deer's trail actually ran through the picture.
const REACH := 11.5; const HALF := 0.46; const MOST := 4         # how many you own. They come with you: one left on the other property is one you do not have here
var g; var nodes: Array = []; var last := {}; var tick := 0.0
var view: SubViewport; var eye: Camera3D; var flash: SpotLight3D
func setup(main) -> void:
	g = main
	view = SubViewport.new(); view.size = Vector2i(960, 600); view.render_target_update_mode = SubViewport.UPDATE_DISABLED; view.msaa_3d = Viewport.MSAA_2X; add_child(view)
	eye = Camera3D.new(); eye.fov = 38; eye.near = 0.2; eye.far = 400; view.add_child(eye)
	flash = SpotLight3D.new(); flash.spot_range = 24; flash.spot_angle = 58; flash.light_energy = 9; flash.spot_attenuation = 0.5; flash.light_color = Color(1, 1, 1); flash.visible = false; add_child(flash)

func list() -> Array: return g.season.cams
func left() -> int:
	var n := list().size()
	for k in g.season.other: n += (g.season.other[k].get("cams", []) as Array).size()
	return maxi(0, MOST - n)
func left_words() -> String: var n := left(); return "That was your last camera." if n == 0 else "%d left in your pack." % n
func eye_of(c: Dictionary) -> Transform3D:
	var f := Vector3(-sin(c.yaw), 0, -cos(c.yaw)); var p := Vector3(c.x, g.land.height(c.x, c.z) + 1.05, c.z) + f * 0.06; var q := p + f * 7.0; q.y = g.land.height(q.x, q.z) + 0.85
	return Transform3D(Basis(), p).looking_at(q, Vector3.UP)
func sees(c: Dictionary, x: float, z: float) -> bool:
	var d := Vector2(x - c.x, z - c.z); var r := d.length()
	return r > 1.8 and r < REACH and absf(angle_difference(c.yaw, atan2(-d.x, -d.y))) < HALF

func _off(c: Dictionary, p: Vector2) -> float: return absf(angle_difference(c.yaw, atan2(-(p.x - c.x), -(p.y - c.z))))

## Every camera has a number of its own, and a name you can change
func _number() -> int:
	var used := {}; var all: Array = list() + g.season.film
	for k in g.season.other: all += g.season.other[k].get("cams", []) + g.season.other[k].get("film", [])
	for c in all: used[int(c.get("id", 0))] = true
	var n := 1; while used.has(n): n += 1
	return n
func rename(c: Dictionary, s: String) -> void: c["name"] = s.strip_edges() if s.strip_edges() != "" else "Camera %d" % int(c.id); g.season.save()
func called(id: int) -> String:
	for c in list() + g.season.film: if int(c.get("id", 0)) == id: return str(c.name)
	return ""
## Off the tree and back in your pack. Whatever you pulled from it stays in the album
func take_down(c: Dictionary) -> void:
	list().erase(c); var got: Array = c.photos.filter(func(p): return p.get("pulled", false))
	if not got.is_empty(): var k := c.duplicate(); k.photos = got; g.season.film.append(k); while g.season.film.size() > 8: g.season.film.pop_front()
	g.season.save(); show_all()
func show_all() -> void:
	for c in list():
		if not c.has("id"): c["id"] = _number()
		if not c.has("name"): c["name"] = "Camera %d" % int(c.id)
	for n in nodes: n.queue_free()
	nodes.clear()
	for c in list():
		var n := Node3D.new(); add_child(n); n.global_transform = eye_of(c)
		var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(.10, .135, .06); b.mesh = m; b.material_override = Bow.stuff("limb"); n.add_child(b)
		n.add_child(Bow.mesh_of([[[Vector3(0, .015, -.028), Vector3(0, .015, -.036)], [.013, .013], 14], [[Vector3(-.052, -.02, .01), Vector3(-.12, -.02, .12)], [.008, .008], 4], [[Vector3(.052, -.02, .01), Vector3(.12, -.02, .12)], [.008, .008], 4]], Color(.02, .02, .025), .25))
		n.add_child(Bow.mesh_of([[[Vector3(0, .048, -.029), Vector3(0, .048, -.033)], [.020, .020], 12]], Color(.10, .02, .02), .3)); nodes.append(n)

## Hang one on the trunk in front of you, looking back at where you stand
func hang(feet: Vector2, yaw: float) -> String:
	if left() == 0: return "All %d of your cameras are already out. Take one down first." % MOST
	var best := Vector3.ZERO; var bd := 1.7
	for t: Vector3 in g.land.near_trunks(feet, 2.4):
		var d := Vector2(t.x, t.y) - feet
		if d.length() - t.z < bd and absf(angle_difference(yaw, atan2(-d.x, -d.y))) < 0.7: bd = d.length() - t.z; best = t
	if best == Vector3.ZERO: return "Stand close to a tree and look at it to hang a camera."
	if g.sets.on_tree(Vector2(best.x, best.y)) != null: return "Your stand is on this tree. Hang it on another."
	var o := (feet - Vector2(best.x, best.y)).normalized(); var p := Vector2(best.x, best.y) + o * (best.z + 0.04)
	var no := _number(); list().append({"id": no, "name": "Camera %d" % no, "x": p.x, "z": p.y, "yaw": atan2(-o.x, -o.y), "photos": [], "set": g.season.day, "upto": g.season.day * 1440 + int(g.minute())}); g.season.save(); show_all(); return "Camera %d is up, facing where you're standing. Mark it on your map (%s) so you can find it again.\n%s" % [no, g.K.nm("map"), left_words()]

func near(feet: Vector2, r := 1.7):
	for c in list():
		if Vector2(c.x, c.z).distance_to(feet) < r: return c
	return null

## Deer walking past during the hunt
func watch(dt: float) -> void:
	tick -= dt
	if tick > 0: return
	tick = 0.5
	for i in list().size():
		list()[i]["upto"] = maxi(int(list()[i].get("upto", 0)), g.season.day * 1440 + int(g.minute()))
		for d in g.herd:
			if d.state in [Buck.BED, Buck.DOWN, Buck.GONE, Buck.LAID] or not sees(list()[i], d.pos.x, d.pos.z): continue
			var k := "%d%s" % [i, d.who]
			if g.t - last.get(k, -99.0) < 45.0: continue
			if not shows(list()[i], d.pos.x, d.pos.z, d.yaw): continue
			last[k] = g.t; var m: float = g.minute()
			_snap(list()[i], g.season.day, m, str(d.kin.get("id", "doe")), d.pos.x, d.pos.z, d.yaw, d.head)

func _snap(c: Dictionary, day: int, minute: float, who: String, x: float, z: float, yaw: float, head: String) -> void:
	c.photos.append({"day": day + int(minute) / 1440, "min": int(minute) % 1440, "who": who, "x": snappedf(x, .01), "z": snappedf(z, .01), "yaw": snappedf(yaw, .01), "head": head, "new": true})
	for kind in [true, false]:            # room for 24 you haven't seen yet, and the last 24 you have: new ones never push out those
		var l: Array = c.photos.filter(func(p): return bool(p.get("pulled", false)) == kind); for i in l.size() - 24: for k in c.photos.size(): if is_same(c.photos[k], l[i]): c.photos.remove_at(k); break

## What came by while you weren't looking, from the minute each camera had got to until now: nights, mornings, and the hours between two hunts.
## Every camera keeps count of its own, so one on the other property has caught up by the time you're back there. Old deer stay in the dark.
func catch_up(now: int, r: RandomNumberGenerator = null, but := "") -> void:
	if r == null: r = RandomNumberGenerator.new(); r.randomize()
	for c in list():
		var from := int(c.get("upto", now)); if now > from: _gone_by(c, from, now, r, but)
		c["upto"] = maxi(from, now)
static func when(p: Dictionary) -> int: return int(p.day) * 1440 + int(p.min)
## What's on it by now. Cards from before 1.8 can hold a picture from later this morning
func on_card(c: Dictionary) -> Array: var now: int = g.season.day * 1440 + int(g.minute()); var l: Array = c.photos.filter(func(p): return p.get("pulled", false) or when(p) <= now); l.sort_custom(func(a, b): return when(a) < when(b)); return l
func _gone_by(c: Dictionary, from: int, to: int, r: RandomNumberGenerator, but: String) -> void:
	var ways: Array = g.land.routes.map(func(rt): return range(1, rt.pts.size() - 1).filter(func(i): return sees(c, rt.pts[i].x, rt.pts[i].y) and shows(c, rt.pts[i].x, rt.pts[i].y, _along(rt.pts, i)))); var got: Array = []
	for day in range(floori(from / 1440.0) - 1, floori(to / 1440.0) + 1):
		var who_: Array = g.season.bucks.filter(func(b): return int(b.away_until) <= day and str(b.get("id", "")) != but); var does: int = 3 if g.land.id == "farm" else 10; var rut: float = g.season.rut(day)
		for k in (who_.size() + does) * 3:                      # everyone makes a trip or two in a night, and now and then one by day
			var b = who_[k / 3] if k / 3 < who_.size() else null; var wary: float = b.wary if b != null else 0.0; var noon := k % 3 == 2
			if r.randf() > ((0.20 + 0.30 * rut * (1.0 - wary) if b != null else 0.34) if noon else 0.62 if b != null else 0.5): continue
			var n: int = r.randi() % g.land.routes.size(); var rt: Dictionary = g.land.routes[n]
			if b != null and rt.bed != int(b.bed) and r.randf() < 0.6: continue
			if b != null and b.avoid.has(rt.name) and int(b.avoid[rt.name]) > day: continue
			var at: int = day * 1440; var m: float
			if noon: m = 540 + 560 * pow(r.randf(), 0.6)            # more of them late in the afternoon
			elif r.randf() < 0.30 - 0.3 * wary: m = r.randf_range(30 * 60 + 35, 33 * 60)
			else: m = r.randf_range(18 * 60 + 20, 30 * 60)
			at += int(m); if at <= from or at > to: continue
			var hits: Array = (ways[n] as Array).duplicate(); if hits.is_empty() or r.randf() > 0.85: continue
			var pts: PackedVector2Array = rt.pts; hits.sort_custom(func(a, b2): return _off(c, pts[a]) < _off(c, pts[b2])); var i: int = hits[mini(r.randi() % 3, hits.size() - 1)]
			var yaw := _along(pts, i) + (0.0 if r.randf() < 0.5 else PI) + r.randf_range(-.3, .3); var p := pts[i]; var q := p + Vector2(r.randf_range(-.8, .8), r.randf_range(-.8, .8)); if sees(c, q.x, q.y) and shows(c, q.x, q.y, yaw): p = q
			elif not shows(c, p.x, p.y, yaw): continue
			got.append([at, _some_lady(r) if b == null else str(b.id), p.x, p.y, yaw, ["walk", "walk", "up", "graze"][r.randi() % 4]])
		for k in g.season.mocks:                                 # the buck who keeps a scrape in front of it, on the nights he came by
			var at := day * 1440 + int(r.randf_range(18 * 60 + 30, 30 * 60)); var yaw := float(k.a) + r.randf_range(-.6, .6)
			if str(k.by) != "" and (k.get("came", []) as Array).any(func(d): return int(d) == day) and at > from and at <= to and sees(c, k.x, k.z) and shows(c, k.x, k.z, yaw): got.append([at, str(k.by), float(k.x), float(k.z), yaw, ["graze", "up"][r.randi() % 2]])
	got.sort_custom(func(a, b): return a[0] < b[0])
	for q in got: _snap(c, 0, q[0], q[1], q[2], q[3], q[4], q[5])
static func _along(pts: PackedVector2Array, i: int) -> float: var d := pts[i + 1] - pts[i - 1]; return atan2(-d.x, -d.y)
## Is enough of him in the clear to trip it, with the trunks, brush, ground and blinds between them? Seven spots from rump to nose
func shows(c: Dictionary, x: float, z: float, yaw: float) -> bool: return clear_spots(c, x, z, yaw) >= 4
func clear_spots(c: Dictionary, x: float, z: float, yaw: float) -> int:
	var e := eye_of(c).origin; var f := Vector2(-sin(yaw), -cos(yaw)); var y: float = g.land.height(x, z); var n := 0
	for s in [[-0.6, 0.85], [-0.3, 0.55], [-0.2, 1.0], [0.2, 0.55], [0.3, 0.95], [0.6, 1.15], [0.85, 1.35]]:
		var p := Vector3(x + f.x * s[0], y + s[1], z + f.y * s[0]); if g.land.trunk_hit(e, p).is_empty() and g.land.veil(e, p) < 0.3 and not _hill(e, p) and g.sets.stops(e, p) == null: n += 1
	return n
func _hill(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 6): var p := a.lerp(b, i / 6.0); if p.y < g.land.height(p.x, p.z): return true
	return false

## Whose picture it is
func who(id: String) -> Dictionary:
	for q in g.season.bucks + g.season.taken: if str(q.get("id", "")) == id: g.season.looks(q); return {"look": q.look, "age": int(q.age), "sort": "Buck"}
	for q in g.season.ladies:
		if q.id == id: return {"look": q.look, "age": int(q.age), "doe": true, "sort": "Doe"}
		for k in q.kids: if k.id == id: return {"look": k.look, "age": 0, "doe": not bool(k.button), "young": true, "button": bool(k.button), "sort": "Young deer"}
	var r := RandomNumberGenerator.new(); r.seed = hash(id); var S = g.season; return {"look": S.Kin.born(r, id == "doe" or r.randf() < 0.7), "age": r.randi_range(1, 4), "doe": true, "sort": "Doe" if id == "doe" else "Deer"}      # shot or gone since
func sort_of(id: String) -> String: return who(id).sort
func _some_lady(r: RandomNumberGenerator) -> String:
	var l: Array = g.season.ladies; if l.is_empty(): return "doe"
	var q: Dictionary = l[r.randi() % l.size()]; return q.kids[r.randi() % q.kids.size()].id if not q.kids.is_empty() and r.randf() < 0.35 else q.id
static func clock(m: int) -> String:
	m = posmod(m, 1440); var h := m / 60; return "%d:%02d %s" % [(h + 11) % 12 + 1, m % 60, "AM" if h < 12 else "PM"]

var busy := false            # one picture at a time: they share the camera, the flash, and the woods' own light and fog
## Set the scene up again and take the picture. The waiting is kept apart from the work on purpose: if the game is closed while a function
## waits, the engine never clears away what that function held, and crashes on any Transform3D, Basis or AABB it finds left over
func develop(c: Dictionary, ph: Dictionary) -> ImageTexture:
	busy = true; var was := _set_up(c, ph)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	busy = false; return _taken(was[0], was[1], was[2])
func _set_up(c: Dictionary, ph: Dictionary) -> Array:
	var m := int(ph.min); var night := m < 390 or m > 17 * 60 + 25; var b := Kit.new_body(); b.fixed = 1; g.add_child(b); var w := who(ph.who)
	b.rng.seed = m; b.setup(g.land, w, g.season.rut(), g.season.day); b.phase = fmod(m * 0.137, 1.0)
	for i in 50: b.pose(0.03, Vector3(ph.x, g.land.height(ph.x, ph.z), ph.z), ph.yaw, 1.0 if ph.head == "walk" else 6.0 if ph.head == "trail" else 0.0, ph.head, 0.5 * sin(m) if ph.head in ["up", "peer"] else 0.0, 0, false, 0)
	var hz: float = g.scenery.haze; g.scenery.haze = 0.8; g.scenery.time_of_day(1.25 if night else (0.35 if m > 900 else clampf(1.0 - (m - 365) / 105.0, 0.1, 0.9)), m < 720); flash.visible = night
	eye.global_transform = eye_of(c); g.scenery.follow(eye.global_position, true); flash.global_transform = eye.global_transform.translated_local(Vector3(0, 0.05, -0.12)); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return [b, night, hz]
func _taken(b: Node3D, night: bool, hz: float) -> ImageTexture:
	var im := view.get_texture().get_image(); view.render_target_update_mode = SubViewport.UPDATE_DISABLED; flash.visible = false; b.queue_free(); g.scenery.haze = hz; g.scenery.follow(g.cam.global_position, true)
	if night: im.convert(Image.FORMAT_L8); im.convert(Image.FORMAT_RGB8); im.adjust_bcs(1.35, 1.12, 1.0)
	im.convert(Image.FORMAT_RGB8); return ImageTexture.create_from_image(im)

## Hang one on the best-used trail behind the stand. Only the picture tests use this now: a new season starts with all four in your pack
func first_camera() -> void:
	var best := {}; var bs := 0.0
	g.land.near_trunks(Vector2.ZERO, 70.0)
	for key in g.land.trunks:
		for t: Vector3 in g.land.trunks[key]:
			var p := Vector2(t.x, t.y); var r := p.length()
			if r < 28 or r > 62 or p.x > -8 or t.z < 0.17: continue
			for k in 8:
				var a := TAU * k / 8; var c := {"x": t.x - sin(a) * (t.z + .04), "z": t.y - cos(a) * (t.z + .04), "yaw": a, "photos": [], "set": 0}; var s := 0.0
				for rt in g.land.routes:
					for q in rt.pts: if sees(c, q.x, q.y) and q.distance_to(p) < 7.5 and q.distance_to(p) > 4.0 and _off(c, q) < 0.2: s += 1.0; break
				for q: Vector2 in g.land.near_brush(p - Vector2(sin(a), cos(a)) * 4, 3.2): s -= 0.4
				for o: Vector3 in g.land.near_trunks(p - Vector2(sin(a), cos(a)) * 4.5, 3.0): if Vector2(o.x, o.y).distance_to(p) > 0.5: s -= 1.2
				if s > bs: bs = s; best = c
	if best.is_empty(): return
	g.season.cams = [best]; var r := RandomNumberGenerator.new(); r.randomize()
	best["upto"] = -5 * 1440 + 1080; catch_up(540, r)
