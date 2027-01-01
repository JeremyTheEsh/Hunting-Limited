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
	var o := (feet - Vector2(best.x, best.y)).normalized(); var p := Vector2(best.x, best.y) + o * (best.z + 0.04)
	var no := _number(); list().append({"id": no, "name": "Camera %d" % no, "x": p.x, "z": p.y, "yaw": atan2(-o.x, -o.y), "photos": [], "set": g.season.day}); g.season.save(); show_all(); return "Camera %d is up, facing where you're standing. Mark it on your map (%s) so you can find it again.\n%s" % [no, g.K.nm("map"), left_words()]

func near(feet: Vector2):
	for c in list():
		if Vector2(c.x, c.z).distance_to(feet) < 1.7: return c
	return null

## Deer walking past during the hunt
func watch(dt: float) -> void:
	tick -= dt
	if tick > 0: return
	tick = 0.5
	for i in list().size():
		for d in g.herd:
			if d.state in [Buck.BED, Buck.GONE] or not sees(list()[i], d.pos.x, d.pos.z): continue
			var k := "%d%s" % [i, d.who]
			if g.t - last.get(k, -99.0) < 45.0: continue
			last[k] = g.t; var m: float = g.minute()
			_snap(list()[i], g.season.day, m, str(d.kin.get("id", "doe")), d.pos.x, d.pos.z, d.yaw, d.head)

func _snap(c: Dictionary, day: int, minute: float, who: String, x: float, z: float, yaw: float, head: String) -> void:
	c.photos.append({"day": day, "min": int(minute), "who": who, "x": snappedf(x, .01), "z": snappedf(z, .01), "yaw": snappedf(yaw, .01), "head": head, "new": true})
	while c.photos.size() > 24: c.photos.pop_front()

## What came by while you were home: overnight and at first light. Old deer stay in the dark.
func overnight(day: int, r: RandomNumberGenerator) -> void:
	var who: Array = g.season.bucks.filter(func(b): return day < 0 or int(b.away_until) <= day)
	for c in list():
		var got: Array = []
		for k in (who.size() + (3 if g.land.id == "farm" else 10)) * 2:                      # everyone makes a trip or two in a night
			var b = who[k / 2] if k / 2 < who.size() else null
			if r.randf() > (0.62 if b != null else 0.5): continue
			var rt: Dictionary = g.land.routes[r.randi() % g.land.routes.size()]
			if b != null and rt.bed != int(b.bed) and r.randf() < 0.6: continue
			if b != null and b.avoid.has(rt.name) and int(b.avoid[rt.name]) > day: continue
			var pts: PackedVector2Array = rt.pts; var hits: Array = []
			for i in range(1, pts.size() - 1): if sees(c, pts[i].x, pts[i].y): hits.append(i)
			if hits.is_empty() or r.randf() > 0.85: continue
			hits.sort_custom(func(a, b): return _off(c, pts[a]) < _off(c, pts[b])); var i: int = hits[mini(r.randi() % 3, hits.size() - 1)]; var out := r.randf() < 0.5; var d := (pts[i + 1] - pts[i - 1]) * (1.0 if out else -1.0)
			var wary: float = b.wary if b != null else 0.0; var m: float
			if r.randf() < 0.30 - 0.3 * wary: m = r.randf_range(6 * 60 + 35, 9 * 60)
			else: m = fposmod(r.randf_range(18 * 60 + 20, 30 * 60), 1440)
			got.append([m, _some_lady(r) if b == null else b.id, pts[i].x + r.randf_range(-.8, .8), pts[i].y + r.randf_range(-.8, .8), atan2(-d.x, -d.y) + r.randf_range(-.3, .3), ["walk", "walk", "up", "graze"][r.randi() % 4]])
		got.sort_custom(func(a, b): return fposmod(a[0] - 1080, 1440) < fposmod(b[0] - 1080, 1440))
		for q in got: _snap(c, day + (0 if q[0] > 1000 else 1), q[0], q[1], q[2], q[3], q[4], q[5])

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
	for d in range(-5, 0): overnight(d, r)
