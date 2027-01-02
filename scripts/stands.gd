extends RefCounted
## Tree stands, the climber, the bow hanger, the compass, and the gloved hands that hold things.
## (No class_name on purpose: this file arrives in an update. Use preload("res://scripts/stands.gd").)
##
## ladder_stand(r)  origin: ground at the stand centre. Trunk centre at (-0.74, y, 0). Platform top y = 5.0
## hook(r)          origin: trunk centre at hook height, +x the way the stand faces. Child "arm/hang" is where the bow's cam rests
## climber(r)       {"foot","seat"} origins: trunk centre at each piece's own height, +x away from the trunk. foot: y = 0 is the platform top. seat: y = 0 is the arm rails, cushion top about 0.14 below
## climber_pack()   origin: ground, middle of the bundle, 0.80 long in x
## compass()        origin: pivot of the card, flat, forward = -z. Child "card" turns about Y. red north at -z when card.rotation.y = 0
const TRUNK_X := -0.74
const TREE := Vector3(-0.74, 0, 0)
static var _j := {}; static var _b: PackedByteArray; static var _m := {}; static var _meshes := {}

static func _tex(n: String) -> Texture2D: return load("res://tex/%s.png" % n)
static func _metal(p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop_metal.gdshader"); m.set_shader_parameter("wear_t", _tex("prop_wear")); m.set_shader_parameter("grain_t", _tex("prop_grain"))
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static func _cloth(p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop_cloth.gdshader"); m.set_shader_parameter("print_t", _tex("prop_camo")); m.set_shader_parameter("weave_t", _tex("prop_weave"))
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static func stuff(kind: String) -> Material:
	if _m.has(kind): return _m[kind]
	var r: Material
	match kind:
		"steel": r = _metal({"paint": Color(0.060, 0.056, 0.040)})
		"alu": r = _metal({"paint": Color(0.215, 0.205, 0.165), "bare": Color(0.62, 0.62, 0.61), "bare_rough": 0.38, "rust": 0.0, "wear": 0.48, "gloss": 0.52, "dirty": 0.6})
		"zinc": r = _metal({"paint": Color(0.40, 0.39, 0.36), "bare": Color(0.55, 0.54, 0.52), "wear": 0.5, "rust": 0.75, "gloss": 0.40, "dirty": 0.45, "scale": 6.0, "bare_metal": 0.9})
		"body": r = _metal({"paint": Color(0.125, 0.135, 0.080), "bare": Color(0.50, 0.48, 0.42), "wear": 0.72, "rust": 0.0, "gloss": 0.58, "dirty": 0.35, "scale": 9.0, "grain": 0.35})
		"brass": r = _metal({"paint": Color(0.55, 0.40, 0.17), "bare": Color(0.7, 0.55, 0.28), "wear": 0.3, "rust": 0.0, "gloss": 0.3, "dirty": 0.1, "scale": 9.0})
		"metal": r = _metal({"paint": Color(0.30, 0.30, 0.29), "bare": Color(0.6, 0.6, 0.58), "wear": 0.5, "rust": 0.0, "gloss": 0.35, "dirty": 0.2, "scale": 9.0})
		"plastic": r = _metal({"paint": Color(0.022, 0.022, 0.022), "bare": Color(0.10, 0.10, 0.10), "bare_metal": 0.0, "bare_rough": 0.8, "wear": 0.45, "rust": 0.0, "gloss": 0.62, "dirty": 0.7, "scale": 5.0})
		"black": r = _metal({"paint": Color(0.018, 0.018, 0.019), "bare": Color(0.10, 0.10, 0.10), "bare_metal": 0.0, "bare_rough": 0.7, "wear": 0.42, "rust": 0.0, "gloss": 0.52, "dirty": 0.25, "scale": 9.0, "grain": 0.25})
		"rubber": r = _metal({"paint": Color(0.030, 0.034, 0.028), "bare": Color(0.055, 0.06, 0.05), "bare_metal": 0.0, "bare_rough": 0.95, "wear": 0.45, "rust": 0.0, "gloss": 0.78, "dirty": 0.35, "scale": 7.0, "grain": 0.75})
		"cable": r = _metal({"paint": Color(0.020, 0.020, 0.020), "bare": Color(0.08, 0.08, 0.08), "bare_metal": 0.0, "wear": 0.4, "rust": 0.0, "gloss": 0.5, "dirty": 0.5, "baked": 0.0})
		"foam": r = _cloth({"camo": 0.0, "plain": Color(0.032, 0.032, 0.031), "weave": 9.0, "bump": 0.35})
		"pad": r = _cloth({"scale": 2.6, "weave": 11.0, "bump": 0.75, "camo_gain": 1.05})
		"sleeve": r = _cloth({"scale": 3.4, "weave": 17.0, "bump": 0.55, "camo_gain": 1.05})
		"glove": r = _cloth({"camo": 0.0, "plain": Color(0.200, 0.185, 0.140), "second": Color(0.075, 0.073, 0.066), "weave": 26.0, "bump": 0.75})
		"web": r = ShaderMaterial.new(); r.shader = load("res://shaders/prop_web.gdshader"); r.set_shader_parameter("web_t", _tex("prop_web")); r.set_shader_parameter("wear_t", _tex("prop_wear"))
		"strap": r = stuff("web").duplicate(); r.set_shader_parameter("col", Color(0.065, 0.068, 0.045)); r.set_shader_parameter("stripe", Color(0.030, 0.030, 0.026))
		_:
			var s := StandardMaterial3D.new(); r = s
			match kind:
				"leaf": s.albedo_texture = _tex("leaves"); s.albedo_color = Color(0.80, 0.76, 0.72); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; s.alpha_scissor_threshold = 0.4; s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.roughness = 0.85; s.metallic_specular = 0.25; s.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				"label": s.albedo_texture = _tex("prop_label"); s.albedo_color = Color(0.72, 0.70, 0.66); s.roughness = 0.6
				"dial": s.albedo_texture = _tex("prop_dial"); s.roughness = 0.62; s.metallic_specular = 0.3; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; s.emission_enabled = true; s.emission_texture = s.albedo_texture; s.emission_energy_multiplier = 0.035
				"lume": s.albedo_color = Color(0.72, 0.80, 0.58); s.roughness = 0.6; s.emission_enabled = true; s.emission = Color(0.45, 0.75, 0.35); s.emission_energy_multiplier = 0.05
				"glass": s.albedo_color = Color(0.75, 0.82, 0.80, 0.045); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = 0.06; s.metallic_specular = 0.55; s.cull_mode = BaseMaterial3D.CULL_DISABLED
				"lens": s.albedo_color = Color(0.012, 0.010, 0.022); s.roughness = 0.04; s.metallic = 0.25; s.metallic_specular = 0.9
	_m[kind] = r; return r

static func _mesh(key: String) -> ArrayMesh:
	if _meshes.has(key): return _meshes[key]
	if _j.is_empty(): _j = JSON.parse_string(FileAccess.get_file_as_string("res://data/props2.json")); _b = FileAccess.get_file_as_bytes("res://data/props2.bin")
	var e: Dictionary = _j[key]; var nv := int(e.nv); var a := []; a.resize(Mesh.ARRAY_MAX); var at := func(k: String, n: int) -> PackedByteArray: return _b.slice(int(e[k]), int(e[k]) + n)
	a[Mesh.ARRAY_VERTEX] = at.call("v", nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = at.call("n", nv * 12).to_vector3_array(); a[Mesh.ARRAY_INDEX] = at.call("i", int(e.ni) * 4).to_int32_array(); a[Mesh.ARRAY_CUSTOM0] = at.call("c", nv * 4)
	if e.has("u"): a[Mesh.ARRAY_TEX_UV] = at.call("u", nv * 8).to_vector2_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); _meshes[key] = m; return m
## One modelled thing, with a mesh for each material it is made of
static func prop(name: String, shadow := false, swap := {}) -> Node3D:
	if _j.is_empty(): _mesh("vbrace/steel")
	var n := Node3D.new(); n.name = name
	for key: String in _j:
		if key.get_slice("/", 0) != name: continue
		var k := key.get_slice("/", 1); var mi := MeshInstance3D.new(); mi.mesh = _mesh(key); mi.material_override = stuff(swap.get(k, k)); mi.name = k
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and k != "label" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	return n

# ------------------------------------------------------------------ straps and cables, cut to the trunk
## Points along a line that leaves a, goes round the far side of a trunk (centre c, radius r) and comes to b. turn: +1 or -1, which way round
static func _round(c: Vector3, r: float, a: Vector3, b: Vector3, turn: float) -> Array:
	var pa := Vector2(a.x - c.x, a.z - c.z); var pb := Vector2(b.x - c.x, b.z - c.z)
	var ta := pa.angle() + turn * acos(minf(1.0, r / pa.length())); var tb := pb.angle() - turn * acos(minf(1.0, r / pb.length())); var sweep := fposmod((tb - ta) * turn, TAU)
	var p := []; var n := []; var na := Vector3(cos(ta), 0, sin(ta)); var nb := Vector3(cos(tb), 0, sin(tb)); var qa := Vector3(c.x, 0, c.z) + na * r; var qb := Vector3(c.x, 0, c.z) + nb * r; var fa := Vector3(a.x, 0, a.z); var fb := Vector3(b.x, 0, b.z)
	for i in 8: p.append(fa.lerp(qa, i / 8.0)); n.append(na)
	for i in 41: var t := ta + turn * sweep * i / 40.0; var d := Vector3(cos(t), 0, sin(t)); p.append(Vector3(c.x, 0, c.z) + d * r); n.append(d)
	for i in range(1, 9): p.append(qb.lerp(fb, i / 8.0)); n.append(nb)
	var L := [0.0]
	for i in range(1, p.size()): L.append(L[-1] + (p[i] as Vector3).distance_to(p[i - 1]))
	for i in p.size(): p[i] = p[i] + Vector3(0, lerpf(a.y, b.y, L[i] / L[-1]), 0)
	return [p, n]
static func _band(p: Array, n: Array, w: float, mat: String) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := 0.0; var m := p.size()
	for s: float in [1.0, -1.0]:
		L = 0.0
		for i in m:
			var t: Vector3 = (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized(); var nn: Vector3 = n[i]; var sd := t.cross(nn).normalized(); if i > 0: L += (p[i] as Vector3).distance_to(p[i - 1])
			for q: Array in [[-0.5, 0.0003, -0.6], [-0.44, 0.0010, 0.0], [0.44, 0.0010, 0.0], [0.5, 0.0003, 0.6]]: st.set_normal((nn * s + sd * q[2]).normalized()); st.set_uv(Vector2(q[0] + 0.5, L / w)); st.add_vertex(p[i] + sd * w * q[0] + nn * (0.0011 + q[1] * s))
		var o := 0 if s > 0 else m * 4
		for i in m - 1:
			for k in 3:
				var a := o + i * 4 + k
				for v: int in ([a, a + 4, a + 5, a, a + 5, a + 1] if s < 0 else [a, a + 5, a + 4, a, a + 1, a + 5]): st.add_index(v)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = stuff(mat); return mi
static func _strap(par: Node3D, c: Vector3, r: float, a: Vector3, b: Vector3, turn: float, w := 0.027, buckle := 0.0, mat := "strap") -> void:
	var q := _round(c, r + 0.002, a, b, turn); par.add_child(_band(q[0], q[1], w, mat))
	if buckle <= 0.0: return
	var i := 0; var L := 0.0; var p: Array = q[0]
	while i < p.size() - 2 and L < buckle: L += (p[i] as Vector3).distance_to(p[i + 1]); i += 1
	var t: Vector3 = (p[i + 1] - p[i - 1]).normalized(); var n: Vector3 = q[1][i]; var rt := prop("ratchet", true); rt.transform = Transform3D(Basis(t, n, t.cross(n)), p[i] + n * 0.001); par.add_child(rt)
	# the loose end, hanging from the ratchet
	var tp := []; var tn := []; var o: Vector3 = p[i] + n * 0.024 + t * 0.030; var side := t.cross(Vector3.UP).normalized() * signf(t.cross(Vector3.UP).dot(n))
	for k in 16: var u := k / 15.0; tp.append(o + t * (0.030 * sin(u * 1.7)) + side * (0.012 * sin(u * 5.0)) + Vector3(0, -0.30 * u * u - 0.03 * u + 0.012 * sin(u * PI), 0)); 
	for k in 16: var tt: Vector3 = (tp[mini(k + 1, 15)] - tp[maxi(k - 1, 0)]).normalized(); tn.append((side + t * 0.3 * sin(k * 0.35)).slide(tt).normalized())
	par.add_child(_band(tp, tn, w, mat))
static func _cable(par: Node3D, c: Vector3, r: float, a: Vector3, b: Vector3, turn: float, rad := 0.0052) -> void:
	var q := _round(c, r + rad, a, b, turn); var rr := PackedFloat32Array(); rr.resize(q[0].size()); rr.fill(rad); var mi := Bow.mesh_of([[PackedVector3Array(q[0]), rr, 10]], Color.BLACK); mi.material_override = stuff("cable"); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; par.add_child(mi)

# ------------------------------------------------------------------ the stands
## A thicker trunk stands that much further back, so the bark is always the same distance behind the frame
static func ladder_stand(trunk_r_at_top: float) -> Node3D:
	var n := prop("ladder", true); var r := trunk_r_at_top; var c := TREE - Vector3(r - 0.193, 0, 0); var x := -0.486
	for q: Array in [[4.99, 1.0], [4.352, 1.03]]:                       # toothed blades biting the bark, on short stubs from the frame
		var v := prop("vbrace", true); v.position = Vector3(c.x + r * q[1] * 1.1547, q[0] - (0.018 if q[1] == 1.0 else 0.0), 0); n.add_child(v)
		var gap: float = x - 0.012 - v.position.x - 0.045
		if gap > 0.0: var bm := BoxMesh.new(); bm.size = Vector3(gap + 0.03, 0.024, 0.024); var mi := MeshInstance3D.new(); mi.mesh = bm; var pl := stuff("steel").duplicate(); pl.set_shader_parameter("baked", 0.0); mi.material_override = pl; mi.position = v.position + Vector3(0.045 + gap * 0.5, 0, 0); n.add_child(mi)
	var ends := []                                                      # steel hooks over the rear tube, the strap leaving them along its pull
	for z: float in [0.315, -0.315]:
		var tube := Vector3(x, 4.986, z); var q := _round(c, r, tube, Vector3(tube.x, tube.y, -z), signf(z)); var s0: Vector3 = (q[0][3] - q[0][0]).normalized(); var a := tube + s0 * 0.040 - Vector3(0, 0.018, 0); ends.append(a)
		var h := prop("jhook", true); h.transform = Transform3D(Basis(s0, Vector3.UP, s0.cross(Vector3.UP)), a); n.add_child(h)
	_strap(n, c, r, ends[0], ends[1], 1.0, 0.027, 0.17)
	for z: float in [0.245, -0.245]:                                     # two that cross behind the trunk, each looped round the seat arch
		_strap(n, c, r * 0.985 + (0.0025 if z < 0 else 0.0), Vector3(x, 5.90, z), Vector3(x, 5.20, -z), signf(z), 0.027, 0.13 if z > 0 else 0.0)
		for y: float in [5.90, 5.20]:
			var lp := []; var ln := []
			for i in 25: var t := TAU * i / 24.0; var dv := Vector3(cos(t), 0, sin(t)); lp.append(Vector3(x, y, z if y > 5.5 else -z) + dv * 0.0150 / maxf(0.80, maxf(absf(dv.x), absf(dv.z)))); ln.append(dv)
			n.add_child(_band(lp, ln, 0.027, "strap"))
	_strap(n, c, r * 1.03, Vector3(x - 0.03, 4.405, 0.02), Vector3(x - 0.03, 4.405, -0.02), 1.0, 0.027, 0.0)
	var d := Vector3(0.59, 0, 0.507).normalized(); var s := Vector3(d.z, 0, -d.x); var m := Vector3(TREE.x, 2.575, TREE.z) + d * 0.285; _strap(n, c, r + 0.020, m - s * 0.026, m + s * 0.026, 1.0, 0.027, 0.0)
	return n

static func hook(trunk_r := 0.18, hull := PackedVector2Array(), hull_yaw := 0.0) -> Node3D:
	var n := Node3D.new(); n.name = "hook"; var arm := Node3D.new(); arm.name = "arm"; arm.rotation.y = HOOK_YAW; n.add_child(arm)
	var h := prop("hanger", true); h.position.x = trunk_r; arm.add_child(h); var hang := Node3D.new(); hang.name = "hang"; hang.position = Vector3(trunk_r + 0.128, 0, 0); arm.add_child(hang)
	var rim := func(a: float) -> float:                                  # the bark is not round, so the strap follows the real outline when it is known
		if hull.size() < 3: return trunk_r
		var w := Vector2.from_angle(a - HOOK_YAW - hull_yaw); var o := 0.0
		for i in hull.size(): var e := hull[i]; var f := hull[(i + 1) % hull.size()] - e; var den := w.cross(f); if absf(den) > 1e-7: var s := e.cross(w) / den; if s >= -0.001 and s <= 1.001: o = maxf(o, e.cross(f) / den)
		return o if o > 0.01 else trunk_r
	h.position.x = rim.call(0.0); hang.position.x = h.position.x + 0.128
	var p := []; var q := []                                             # one strap right round, through the plate and drawn up with a ratchet
	for i in 73: var a := TAU * i / 72.0 + PI; var d := Vector3(cos(a), 0, sin(a)); p.append(d * (rim.call(a) + 0.0025 + 0.0070 * smoothstep(0.30, 0.10, absf(angle_difference(a, 0.0)))) + Vector3(0, 0.032, 0)); q.append(d)
	arm.add_child(_band(p, q, 0.025, "strap"))
	var a2 := 0.92; var dd := Vector3(cos(a2), 0, sin(a2)); var t := Vector3(-dd.z, 0, dd.x); var rt := prop("ratchet", true); rt.transform = Transform3D(Basis(t, dd, t.cross(dd)).scaled_local(Vector3(0.86, 0.86, 0.86)), dd * (rim.call(a2) + 0.004) + Vector3(0, 0.032, 0)); arm.add_child(rt)
	return n
const HOOK_YAW := 1.22               # the arm points this far to the hunter's left of straight ahead
## Where the bow goes, as a child of the hook's "arm/hang": the arm passes under the top cam, the quiver faces out, and it swings to its balance
static func hang_bow() -> Transform3D:
	var b := Basis(Vector3.RIGHT, -0.20); return Transform3D(b, -(b * Vector3(-0.004, 0.3655, 0.061)))

static func climber(trunk_r: float) -> Dictionary:
	var d := trunk_r * 1.1547; var o := {}
	for q: Array in [["foot", "climb_foot", 0.239, 0.237], ["seat", "climb_seat", 0.030, 0.272]]:
		var n := Node3D.new(); n.name = q[0]; var b := prop(q[1], true); b.position.x = d; n.add_child(b)
		_cable(n, Vector3.ZERO, trunk_r * 0.985, Vector3(d - 0.02, q[2], q[3]), Vector3(d - 0.02, q[2], -q[3]), 1.0); o[q[0]] = n
	return o
static func climber_pack() -> Node3D:
	var n := Node3D.new(); n.name = "climber_pack"
	var a := prop("climb_foot", true); a.position = Vector3(-0.38, 0.052, 0); n.add_child(a)           # the seat piece sits down inside the uprights of the foot piece
	var b := prop("climb_seat", true); b.position = Vector3(-0.34, 0.318, 0); n.add_child(b)
	for q: Array in [[0.291, 0.237, -0.39], [0.348, 0.272, -0.36]]: _cable(n, Vector3(q[2] - 0.10, 0, 0), 0.155, Vector3(q[2], q[0], q[1]), Vector3(q[2], q[0], -q[1]), 1.0)
	return n

# ------------------------------------------------------------------ things held in the hands
static func compass(hand := true) -> Node3D:
	var n := prop("compass", false); n.name = "compass"; var c := prop("compass_card", false); c.name = "card"; n.add_child(c)
	n.add_child(_watch()); if hand: n.add_child(prop("hand_compass"))
	return n
## The lid of the compass carries a field watch, and a little thermometer is riveted beside it. Forward is -z, twelve o'clock is away from you
static func _watch() -> Node3D:
	var n := Node3D.new(); n.name = "watch"; n.position = Vector3(0, 0.0052, -0.0910); n.rotation.x = 0.10
	var add := func(par: Node3D, m: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
		var q := MeshInstance3D.new(); q.mesh = m; q.material_override = mat; q.position = at; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(q); return q
	var cyl := func(r: float, h: float, r2 := -1.0) -> CylinderMesh: var c := CylinderMesh.new(); c.bottom_radius = r; c.top_radius = r if r2 < 0.0 else r2; c.height = h; c.radial_segments = 64; c.rings = 1; return c
	var bar := func(w: float, h: float, l: float) -> BoxMesh: var b := BoxMesh.new(); b.size = Vector3(w, h, l); return b
	add.call(n, cyl.call(0.0312, 0.0060), stuff("black"), Vector3(0, 0.0030, 0))
	var ring := TorusMesh.new(); ring.inner_radius = 0.0284; ring.outer_radius = 0.0318; ring.rings = 64; ring.ring_segments = 14; add.call(n, ring, stuff("metal"), Vector3(0, 0.0062, 0))
	add.call(n, cyl.call(0.0034, 0.0050), stuff("metal"), Vector3(0.0335, 0.0032, 0)).rotation.z = PI / 2          # the crown
	add.call(n, _disc(0.0288), _face("prop_watch", 0.05), Vector3(0, 0.00625, 0))
	for q: Array in [["hour", 0.0034, 0.0150, 0.0070], ["minute", 0.0024, 0.0232, 0.0076]]:
		var h := Node3D.new(); h.name = q[0]; h.position.y = q[3]; n.add_child(h); add.call(h, bar.call(q[1], 0.0004, q[2]), stuff("lume"), Vector3(0, 0, -q[2] * 0.5 + 0.001))
		add.call(h, bar.call(q[1] * 0.34, 0.0002, q[2] * 0.28), stuff("black"), Vector3(0, 0.0003, -q[2] * 0.14))
	add.call(n, cyl.call(0.0021, 0.0022), stuff("metal"), Vector3(0, 0.0076, 0)); add.call(n, cyl.call(0.0286, 0.0004), stuff("glass"), Vector3(0, 0.0088, 0))
	var th := Node3D.new(); th.name = "thermo"; th.position = Vector3(0.0425, 0.0022, 0.0); n.add_child(th); add.call(th, bar.call(0.0152, 0.0018, 0.0556), stuff("metal"))
	var pl := PlaneMesh.new(); pl.size = Vector2(0.0122, 0.0530); add.call(th, pl, _face("prop_thermo", 0.02), Vector3(0, 0.00150, 0))
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.62, 0.03, 0.02); red.roughness = 0.35; var col := Node3D.new(); col.name = "red"; col.position = Vector3(0, 0.0019, 0.0530 * 0.40); col.scale.z = 0.02; th.add_child(col)
	add.call(col, bar.call(0.0011, 0.0008, 1.0), red, Vector3(0, 0, -0.5)); var bulb := SphereMesh.new(); bulb.radius = 0.0017; bulb.height = 0.0034; add.call(th, bulb, red, Vector3(0, 0.0016, 0.0530 * 0.425))
	return n
static func _face(tex: String, glow: float) -> StandardMaterial3D:
	var s := StandardMaterial3D.new(); s.albedo_texture = _tex(tex); s.roughness = 0.6; s.metallic_specular = 0.3; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; s.emission_enabled = true; s.emission_texture = s.albedo_texture; s.emission_energy_multiplier = glow; return s
static func _disc(r: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for i in 64:
		for a: float in [-1.0, i * TAU / 64.0, (i + 1) * TAU / 64.0]:
			var p := Vector2.ZERO if a < 0.0 else Vector2(cos(a), sin(a)); st.set_uv(p * 0.5 + Vector2(0.5, 0.5)); st.add_vertex(Vector3(p.x, 0, p.y) * r)
	return st.commit()
static func binos() -> Node3D:
	var n := prop("binos", false, {"glass": "lens"}); n.add_child(prop("hand_binos")); var l := prop("hand_binos"); l.name = "left"; l.scale = Vector3(-1, 1, 1); n.add_child(l); return n

# ------------------------------------------------------------------ the trunks themselves
## Centre line of the stand tree (kind 11) as it was grown: it leans 0.35 m by 5 m up. height, x, z in the mesh's own frame
const LEAN := [[0.0, 0.0, -0.05], [0.3, -0.0052, -0.0659], [1.0, -0.0099, -0.1001], [2.0, -0.0149, -0.1480], [2.55, -0.0246, -0.1769], [3.0, -0.0446, -0.2054], [3.5, -0.0667, -0.2371], [4.0, -0.0889, -0.2688], [4.4, -0.1067, -0.2942], [5.0, -0.1046, -0.3378], [5.5, -0.0693, -0.3805], [6.0, -0.0340, -0.4233], [6.35, -0.0093, -0.4533], [6.72, 0.0168, -0.4850], [7.0, 0.0366, -0.5089], [7.3, 0.0327, -0.5336], [8.0, -0.0180, -0.5897]]
## Stand the leaning stand tree up straight, so that its centre is over its foot at every height up to 8 m. Give it all four t11 meshes.
static func plumb(m: ArrayMesh) -> ArrayMesh:
	var o := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var y := v[i].y; var k := 0
			while k < LEAN.size() - 2 and y > LEAN[k + 1][0]: k += 1
			var p: Array = LEAN[k]; var q: Array = LEAN[k + 1]; var u: float = clampf((y - p[0]) / (q[0] - p[0]), 0, 1); v[i] -= Vector3(lerpf(p[1], q[1], u), 0, lerpf(p[2], q[2], u))
		a[Mesh.ARRAY_VERTEX] = v; o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return o
## Cut any trunk mesh at a world height: returns [centre: Vector3, mean radius: float, outline: PackedVector2Array about the centre, world x and z] ([] if there is nothing there). near: world xz to look around
static func trunk_at(m: Mesh, xf: Transform3D, y: float, near := Vector2.INF, reach := 0.75) -> Array:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var pts := PackedVector2Array(); var w := PackedVector3Array(); w.resize(v.size()); var c := near if near.is_finite() else Vector2(xf.origin.x, xf.origin.z)
	for i in v.size(): w[i] = xf * v[i]
	for i in range(0, ix.size(), 3):
		for e in 3:
			var p := w[ix[i + e]]; var q := w[ix[i + (e + 1) % 3]]
			if (p.y - y) * (q.y - y) < 0.0: var h := p.lerp(q, (y - p.y) / (q.y - p.y)); if Vector2(h.x, h.z).distance_to(c) < reach: pts.append(Vector2(h.x, h.z))
	if pts.size() < 6: return []
	var lim := reach
	for k in 5:
		var s := Vector2.ZERO; var n := 0
		for p in pts: if p.distance_to(c) < lim: s += p; n += 1
		if n == 0: return []
		c = s / n; var r := 0.0
		for p in pts: if p.distance_to(c) < lim: r += p.distance_to(c) / n
		lim = r * 1.6; if k == 4:
			var h := PackedVector2Array()
			for p in pts: if p.distance_to(c) < lim: h.append(p - c)
			return [Vector3(c.x, y, c.y), r, Geometry2D.convex_hull(h)]
	return []
## A path for the eye up the ladder, k 0 on the ground .. 1 standing on the platform, from the stand's origin
static func ladder_eye(k: float, ground_eye := 1.64, stand_eye := 6.62) -> Vector3:
	var up := smoothstep(0.0, 0.86, k); var over := smoothstep(0.78, 1.0, k); return Vector3(-0.15 * (1.0 - over), lerpf(ground_eye, stand_eye, up), lerpf(0.90, 0.0, over) - 0.12 * up * (1.0 - over))
