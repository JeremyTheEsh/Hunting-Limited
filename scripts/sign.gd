extends Node3D
## What the deer leave behind: rubs, scrapes, tracks, droppings and beds along the trails they really use.
## Nothing points any of it out. Fresh sign is darker and wetter, and it fades over about ten days.
var g; var land: Land
const LAST := 9
func _tex(n: String) -> Texture2D: return load("res://tex/%s.png" % n)
func _put(n: String, at: Vector3, size: Vector3, b: Basis, fade: float, bump := true, dull := 1.0) -> void:
	var d := Decal.new(); d.texture_albedo = _tex(n); if bump: d.texture_normal = _tex(n + "_n")
	d.size = size; d.transform = Transform3D(b, at); d.modulate = Color(dull, dull * 0.98, dull * 0.95, clampf(fade, 0, 1)); d.normal_fade = 0.25; d.upper_fade = 0.6; d.lower_fade = 0.6
	d.distance_fade_enabled = true; d.distance_fade_begin = 38.0 if n != "sign_rub" else 70.0; d.distance_fade_length = 12.0; add_child(d)
func _flat(n: String, x: float, z: float, w: float, l: float, a: float, fade: float) -> void:
	var s := land.slope(x, z); var q := Basis(Quaternion(Vector3.UP, Vector3(-s.x, 1, -s.y).normalized())) * Basis(Vector3.UP, a)
	_put(n, Vector3(x, land.height(x, z), z), Vector3(w, 0.5, l), q, fade, n != "sign_bed")

## Lay out everything for today. A new season starts clean: nothing carries over from the last. It comes from the date, so going back in tomorrow finds it all a day older
## Every piece is worked out from the day it was made, a number of its own, and the bucks that were about that day. So what's on the ground stays where it is until it
## has worn away, whatever happens to the deer who left it
func lay(l: Land, day: int, bucks: Array) -> void:
	land = l; _who_was_here(day, bucks); scrapes.clear(); _at = Vector3(1e9, 0, 0)
	for c in get_children(): c.queue_free()
	var big := land.id != "farm"; var pellets: Array = []; var made := {"rub": 0, "scrape": 0, "track": 0, "drop": 0, "bed": 0}
	for back in range(LAST, -1, -1):
		var made_on := day - back; var then: Array = g.season.signs[str(made_on)]; var rut: float = g.season.rut(made_on); var old := float(back) / LAST; var r := RandomNumberGenerator.new()
		for i in (9 if big else 4):
			r.seed = _number(made_on, i)
			# most of it belongs to a buck you could meet, on the trails out of the place he sleeps
			var b = then[r.randi() % then.size()] if not then.is_empty() and r.randf() < 0.7 else null
			var own: Array = land.routes.filter(func(q): return b == null or q.bed == int(b[0])); if own.is_empty(): own = land.routes
			var pts: PackedVector2Array = own[r.randi() % own.size()].pts; if pts.size() < 12: continue
			var k := r.randi_range(4, pts.size() - 5); var p := pts[k]; var d := (pts[k + 2] - pts[k - 2]).normalized(); var side := Vector2(-d.y, d.x); var kind := r.randf(); var years: int = 1 if b == null else int(b[1])
			if land.depth(p.x, p.y) > 0.03 or p.length() < 5.0: continue
			if b != null and kind < 0.28 + 0.12 * rut:
				# older bucks take on bigger trees, and rub them higher
				var pick = null; var bd := 9.0
				for t: Vector3 in land.saplings(p, 9.0):
					var td := Vector2(t.x, t.y).distance_to(p); var want := 0.040 + 0.012 * years
					if t.z > 0.03 and td + absf(t.z - want) * 60.0 < bd: bd = td + absf(t.z - want) * 60.0; pick = t
				if pick == null: continue
				var at := Vector2(pick.x, pick.y); var out: Vector2 = (p - at).normalized(); var h := 0.38 + 0.045 * years; var tall := 0.30 + 0.075 * years
				var y := Vector3(-out.x, 0, -out.y); var up := Vector3(0, 1, 0); var c: Vector2 = at + out * float(pick.z)
				_put("sign_rub", Vector3(at.x, land.height(at.x, at.y) + h + tall * 0.35, at.y) + Vector3(out.x, 0, out.y) * (float(pick.z) + 0.05), Vector3(float(pick.z) * 2.0 + 0.16, float(pick.z) * 2.0 + 0.24, tall), Basis(up.cross(y).normalized(), -y, up).orthonormalized(), 0.86 - 0.42 * old, false, 0.80 - 0.10 * old)
				made.rub += 1
			elif b != null and kind < 0.52 + 0.10 * rut and land.openness(p.x, p.y) < 0.8:
				# always under a sapling he can reach up into: he works the branch over with his face and paws the dirt under it
				var tree = null; var td := 1e9; var s := r.randf_range(1.35, 1.70) + 0.08 * years; var to := Vector2.ZERO
				for go in 7:                   # he wants room to work, in plain sight of the trail: never down in the briars if there's an open place further along
					var at := p if go == 0 else pts[r.randi_range(4, pts.size() - 5)]
					if at.length() < 5.0 or land.depth(at.x, at.y) > 0.03 or land.openness(at.x, at.y) > 0.8: continue
					for t: Vector3 in land.saplings(at, 6.5):
						var f := Vector2(t.x, t.y); var e := f.distance_to(at); if t.z <= 0.012 or e < s + 1.0 or land.depth(t.x, t.y) >= 0.02: continue
						var w := (at - f) / e; var score := e * 0.3 + 1.6 * go + 2.2 * land.clutter(f + w * (t.z + s * 0.62), 1.8)
						if score < td: td = score; tree = t; to = w
					if td < 3.0: break
				if tree == null: continue
				var foot := Vector2(tree.x, tree.y); to = to.rotated(r.randf_range(-0.25, 0.25)); var q: Vector2 = foot + to * (float(tree.z) + s * 0.62)
				scrapes.append(Vector3(q.x, q.y, s * lerpf(0.58, 0.44, old))); _pawed(q, atan2(-to.x, -to.y), s, old, r); _licked(foot, q, r); made.scrape += 1
			elif kind < 0.72:
				var q := p + side * r.randf_range(-0.8, 0.8); pellets.append([q, r.randi_range(18, 38), old, r.randi()]); made.drop += 1
			if back < 4:           # tracks last where the ground is soft
				var soft := []; for u in range(2, pts.size() - 2): if land.floor_kind(pts[u].x, pts[u].y) == "sand": soft.append(u)      # where the trail crosses an old road, every hoof shows
				for j in r.randi_range(2, 4):
					var u := clampi(k + r.randi_range(-22, 22), 2, pts.size() - 3); if not soft.is_empty() and r.randf() < 0.65: u = soft[r.randi() % soft.size()]
					var q := pts[u] + side * r.randf_range(-0.7, 0.7); var f: String = land.floor_kind(q.x, q.y); if f == "water": continue
					var e := (pts[u + 2] - pts[u - 2]).normalized(); if r.randf() < 0.3: e = -e
					var w := 0.42 + 0.03 * years; _flat("sign_prints", q.x, q.y, w, w * 4.0, atan2(-e.x, -e.y), (0.95 if f == "sand" else (0.75 if land.id != "farm" and f == "needle" else 0.6)) * (1.0 - 0.2 * back)); made.track += 1
		if back < 5:
			for i in 2:
				r.seed = _number(made_on, 100 + i)
				var c: Vector2
				if r.randf() < 0.5 and not land.thick.is_empty(): var t: Array = land.thick[r.randi() % land.thick.size()]; c = Vector2(t[0], t[1]) + Vector2.from_angle(r.randf() * TAU) * float(t[2]) * 0.4
				else: var t2 = land.beds[r.randi() % land.beds.size()]; c = Vector2(t2[0], t2[1])
				for j in r.randi_range(1, 3): var q := c + Vector2(r.randf_range(-3, 3), r.randf_range(-3, 3)); if land.depth(q.x, q.y) < 0.02: _flat("sign_bed", q.x, q.y, r.randf_range(0.6, 0.85), r.randf_range(1.0, 1.3), r.randf() * TAU, 0.9 - 0.12 * back); made.bed += 1
	if not pellets.is_empty(): _droppings(pellets)
	g.mocks.draw()
	if g.test.has("only"): printerr("sign ", made)
	g.note("  sign laid: %s" % str(made))
func _number(made_on: int, i: int) -> int: return hash([land.id, made_on, 77, i] + ([] if g.season.trails == 0 else [g.season.trails, g.season.year]))
## Remember which bucks were about, by where each sleeps and how old he is, on every day there's still sign from. Days nobody wrote down count as today
func _who_was_here(day: int, bucks: Array) -> void:
	var s: Dictionary = g.season.signs; var now: Array = bucks.map(func(b): return [int(b.bed), int(b.age)])
	for k in s.keys(): if int(k) < day - LAST or int(k) > day: s.erase(k)
	for d in range(day - LAST, day + 1): if not s.has(str(d)): s[str(d)] = now
## Leaves gone, dirt opened up in strokes and thrown out behind him. Real shape on the ground, so low light catches the lip of it
var _soil: ShaderMaterial
func _pawed(at: Vector2, a: float, s: float, old: float, r: RandomNumberGenerator) -> void:
	if _soil == null: _soil = ShaderMaterial.new(); _soil.shader = load("res://shaders/soil.gdshader"); _soil.set_shader_parameter("tex", _tex("sign_scrape")); _soil.set_shader_parameter("tex_n", _tex("sign_scrape_n")); _soil.set_shader_parameter("mud", _tex("mud")); _soil.set_shader_parameter("mud_n", _tex("mud_n"))
	_soil.set_shader_parameter("canopy", _tex("canopy_" + land.id)); _soil.set_shader_parameter("land_size", land.half * 2.0)
	var no := FastNoiseLite.new(); no.seed = r.randi() % 100000; no.frequency = 1.0; no.fractal_octaves = 3; var nx := 30; var nz := 38; var w := s * 0.60; var l := s * 0.74; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var b := Basis(Vector3.UP, a); var damp := lerpf(1.0, 1.45, old); var base := land.height(at.x, at.y)
	var strokes := []; for i in 5: strokes.append([r.randf_range(-0.55, 0.55), r.randf_range(-0.25, 0.25), r.randf_range(0.6, 1.0)])
	var spot := func(u: float, v: float) -> Array:
		var x := u * w * 1.25; var z := v * l * 1.25; var p := b * Vector3(x, 0, z); var gx := at.x + p.x; var gz := at.y + p.z; var d := Vector2(u * 1.25, v * 1.25).length() + 0.32 * no.get_noise_2d(x * 2.2, z * 2.2)
		var dig := 0.0; for k in strokes: dig = maxf(dig, k[2] * exp(-pow((u - k[0] - k[1] * v) / 0.075, 2.0)) * smoothstep(-0.95, -0.5, v) * smoothstep(0.75, 0.3, v))
		var lip := exp(-pow((d - 0.86) / 0.13, 2.0)) * (0.35 + 0.65 * smoothstep(-0.1, 0.8, v)); var up := 0.020 + 0.045 * lip + 0.007 * no.get_noise_2d(x * 5.0, z * 5.0) - 0.011 * dig - 0.11 * smoothstep(0.90, 1.12, d)
		var c := damp * (0.80 - 0.30 * dig + 0.38 * lip + 0.10 * no.get_noise_2d(x * 5.0 + 40.0, z * 5.0)); return [Vector3(gx, land.height(gx, gz) + up * lerpf(1.0, 0.6, old), gz), Color(c, c, c, clampf(0.80 + 0.20 * lip - 0.10 * dig, 0, 1)), d]
	var g_ := []; for j in nz + 1: for i in nx + 1: g_.append(spot.call(i * 2.0 / nx - 1.0, j * 2.0 / nz - 1.0))
	for j in nz: for i in nx: for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var q: Array = g_[(j + k[1]) * (nx + 1) + i + k[0]]; st.set_color(q[1]); st.set_uv2(Vector2(q[2], 0)); st.set_uv(Vector2(0.28 + 0.44 * (i + k[0]) / nx, 0.25 + 0.5 * (j + k[1]) / nz)); st.add_vertex(q[0])
	# clods and crumbs, most of them flung out behind
	for i in 170:
		var z := r.randf_range(-0.7, 1.55); var x := r.randfn(0.0, 0.42 + 0.16 * maxf(z, 0.0)); var p := b * Vector3(x * w, 0, z * l); var gx := at.x + p.x; var gz := at.y + p.z; var big := r.randf_range(0.006, 0.013) if r.randf() < 0.75 else r.randf_range(0.014, 0.026); var inside := Vector2(x, z).length() < 0.9
		var o := Vector3(gx, land.height(gx, gz) + (0.022 if inside else 0.004) + big * 0.4, gz); var c := damp * r.randf_range(0.6, 1.15); st.set_color(Color(c, c, c, 0.95)); var tw := Basis(Vector3(r.randf() - 0.5, r.randf() - 0.5, r.randf() - 0.5).normalized(), r.randf() * TAU); var v := []; for q in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]: v.append(o + tw * q * big * r.randf_range(0.7, 1.25)); 
		var uv := Vector2(r.randf_range(0.35, 0.65), r.randf_range(0.35, 0.65))
		for f in [[0, 1, 2], [1, 3, 2], [3, 4, 2], [4, 0, 2], [1, 0, 5], [3, 1, 5], [4, 3, 5], [0, 4, 5]]: for k in f: st.set_uv2(Vector2.ZERO); st.set_uv(uv + Vector2(k * 0.004, k * 0.003)); st.add_vertex(v[k])
	st.generate_normals(); st.generate_tangents(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _soil; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 95.0; mi.visibility_range_end_margin = 8.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED; mi.set_meta("scrape", at); add_child(mi)
## The branch over it, chewed and broken at the tip
func _licked(foot: Vector2, at: Vector2, r: RandomNumberGenerator) -> void:
	var y := land.height(foot.x, foot.y); var d := (at - foot).normalized(); var h := r.randf_range(1.25, 1.55); var o := Vector3(foot.x, y + h, foot.y); var f := Vector3(d.x, 0, d.y); var side := Vector3(-d.y, 0, d.x); var L := foot.distance_to(at) * r.randf_range(0.95, 1.2); var tip := o + f * L + Vector3(0, -0.06, 0); var paths := [[[o, o + f * L * 0.5 + Vector3(0, 0.07, 0), tip], [0.009, 0.0065, 0.0035], 5]]
	for i in 5: var k := r.randf_range(0.35, 1.0); var p := o.lerp(tip, k) + Vector3(0, 0.05 * (1.0 - k), 0); var e := (f * 0.4 + side * r.randf_range(-1, 1) + Vector3(0, r.randf_range(-0.9, 0.3), 0)).normalized() * r.randf_range(0.10, 0.24); paths.append([[p, p + e * 0.6, p + e + Vector3(0, -0.03, 0)], [0.0032, 0.0024, 0.0012], 4])
	var m := Bow.mesh_of(paths, Color(0.075, 0.058, 0.044), 0.9); m.visibility_range_end = 70.0; add_child(m)
var scrapes: Array = []; var _at := Vector3(1e9, 0, 0)
func clear_leaves(p: Vector3, mats: Array) -> void:
	if p.distance_to(_at) < 2.0: return
	_at = p; var l: Array = scrapes + g.sets.floors; l.sort_custom(func(a, b): return Vector2(a.x, a.y).distance_squared_to(Vector2(p.x, p.z)) < Vector2(b.x, b.y).distance_squared_to(Vector2(p.x, p.z)))
	var out := PackedVector3Array(); out.resize(10)
	for i in mini(10, l.size()): out[i] = l[i]
	for m: ShaderMaterial in mats: m.set_shader_parameter("bare", out)
func _droppings(list: Array) -> void:
	var m := SphereMesh.new(); m.radius = 0.0062; m.height = 0.017; m.radial_segments = 6; m.rings = 3; var n := 0
	for q in list: n += q[1]
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = m; mm.instance_count = n; var i := 0
	for q in list:
		var r := RandomNumberGenerator.new(); r.seed = q[3]
		for k in int(q[1]):
			var p: Vector2 = q[0] + Vector2.from_angle(r.randf() * TAU) * 0.11 * sqrt(r.randf()); var b := Basis(Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5).normalized(), r.randf() * TAU)
			mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, land.height(p.x, p.y) + 0.010 + r.randf() * 0.012, p.y))); mm.set_instance_color(i, Color(0.045, 0.036, 0.028).lerp(Color(0.17, 0.14, 0.10), q[2])); i += 1
	var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.roughness = 0.45; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = s; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
