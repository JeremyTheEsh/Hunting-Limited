class_name Scenery
extends Node3D
const Kit := preload("res://scripts/deer_kit.gd")
## Turns the land data into something to look at.
var land: Land
var bright := 1.0; var env := Environment.new(); var sky := ShaderMaterial.new(); var cover := 0.38; var haze := 1.0; var sun := DirectionalLight3D.new(); var moon := DirectionalLight3D.new()
var ground_mat := ShaderMaterial.new()
var leaf_mats: Array[ShaderMaterial] = []
var grass_nodes: Array[Node3D] = []
var meshes := {}
const CH := 48.0
const STAND_TREE := Vector2(-0.74, 0.0)

func _sm(path: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % path)
	for k in p: m.set_shader_parameter(k, p[k])
	if path in ["leaf", "wood", "scan", "carpet", "ground", "impostor", "water", "feet", "drift"]: _tell(m); sm_all.append(m)
	return m
var sm_all: Array = []           # every material that needs to know the property it is on and where you are
func _tell(m: ShaderMaterial) -> void:
	if land == null: return
	m.set_shader_parameter("canopy", load("res://tex/canopy_%s.png" % land.id)); m.set_shader_parameter("land_size", land.half * 2.0); m.set_shader_parameter("eye_at", _eye_at)
	if shade_vp: m.set_shader_parameter("shade_map", shade_vp.get_texture()); m.set_shader_parameter("shade_from", _shade_from)
var _eye_at := Vector3.ZERO
func _t(n: String) -> Texture2D: return load("res://tex/%s.png" % n)

var root: Node3D                 # everything that belongs to one property; thrown away when you go to the other
func build(l: Land, wet: bool) -> void:
	land = l; sm_all.clear(); mats.clear(); keep_mats.clear(); far_mat = null
	if root: root.queue_free()
	else: _load_meshes(); _light(); _falling()
	if leaves_air: sm_all.append(leaves_air.material_override)
	for m in sm_all: _tell(m)
	root = Node3D.new(); add_child(root); wet_mats = wet_mats.filter(func(m): return m in keep_mats); leaf_mats.clear(); carpets.clear(); carpet_mats.clear(); grass_nodes.clear(); live.clear(); todo.clear(); by64.clear(); _last = Vector2(1e9, 0)
	_ground(); _soft_shade(); _things(); _carpets()
	if l.id == "farm": _field(); _far()
	_stand(); _posted(); _water(); _beyond(); set_wet(wet)
var keep_mats: Array[ShaderMaterial] = []

var drops: GPUParticles3D
func set_rain(r: float) -> void:
	if drops == null:
		drops = GPUParticles3D.new(); drops.amount = 2600; drops.lifetime = 1.3; drops.preprocess = 1.3; drops.local_coords = false; drops.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
		var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(13, 1, 13); m.direction = Vector3(0.05, -1, 0); m.spread = 2; m.initial_velocity_min = 7.5; m.initial_velocity_max = 9.5; m.gravity = Vector3.ZERO; drops.process_material = m
		var q := QuadMesh.new(); q.size = Vector2(0.006, 0.16); drops.draw_pass_1 = q; var s := StandardMaterial3D.new(); s.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(0.8, 0.84, 0.88, 0.22); s.roughness = 0.3; drops.material_override = s; drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(drops)
	drops.emitting = r > 0; drops.visible = r > 0; drops.amount_ratio = clampf(r, 0.05, 1)

var _wet := false
func set_wet(w: bool) -> void:
	_wet = w
	for m in wet_mats: m.set_shader_parameter("wet", 1.0 if w else 0.0)

func _ground() -> void:
	var hi := Image.create_from_data(land.n, land.n, false, Image.FORMAT_RF, land.h.to_byte_array()); heights = ImageTexture.create_from_image(hi)
	if patch == null:                 # one square of ground, 64 cells across, laid down again and again
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var idx := PackedInt32Array(); var N := 64
		for j in N + 1: for i in N + 1: v.append(Vector3(i, 0, j)); nn.append(Vector3.UP)
		for j in N: for i in N: var a := j * (N + 1) + i; idx.append_array([a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1])
		var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nn; ar[Mesh.ARRAY_INDEX] = idx; patch = ArrayMesh.new(); patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var p := {"splat": _t("splat_" + land.id), "zone": _t("zone_" + land.id), "feel": _t("feel_" + land.id), "height": heights, "cell": land.cell, "dry": 0.0 if land.id == "farm" else 1.0}
	for k in ["litter", "litter2", "straw", "sand", "mud", "turf"]: p[k] = _t(k); p[k + "_n"] = _t(k + "_n")
	ground_mat = _sm("ground", p); wet_mats.append(ground_mat); var m := (land.n - 1) / 64
	for j in range(-1, m + 1):
		for i in range(-1, m + 1):
			var mi := MeshInstance3D.new(); mi.mesh = patch; mi.material_override = ground_mat; mi.scale = Vector3(land.cell, 1, land.cell); mi.position = Vector3(-land.half + i * 64 * land.cell, 0, -land.half + j * 64 * land.cell); mi.custom_aabb = AABB(Vector3(0, -25, 0), Vector3(64, 60, 64)); root.add_child(mi)
var patch: ArrayMesh; var heights: ImageTexture
## The deer trails scuffed into the ground, which are different in every save
func wear(splat: Image) -> void:
	var tx := ImageTexture.create_from_image(splat); ground_mat.set_shader_parameter("splat", tx)
	for m in carpet_mats: m.set_shader_parameter("splat", tx)

var water_m: ShaderMaterial
func _water() -> void:
	water_m = null
	for w in land.info.water:
		var q := PlaneMesh.new(); var b: Array = w.box; q.size = Vector2(b[2] - b[0], b[3] - b[1]); var mi := MeshInstance3D.new(); mi.mesh = q; mi.position = Vector3((b[0] + b[2]) / 2.0, w.y, (b[1] + b[3]) / 2.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _sm("water", {"feel": _t("feel_" + land.id), "litter": _t("litter"), "murk": 1.0}); water_m = mi.material_override; root.add_child(mi)
	env.ssr_enabled = not (land.info.water as Array).is_empty() and _q > 0

func _load_meshes() -> void:
	_load_pack("mesh"); _load_pack("scan"); _load_pack("scan2"); _load_pack("veg")
	var S: GDScript = load("res://scripts/stands.gd")
	for k in ["t11_n_w", "t11_n_l", "t11_f_w", "t11_f_l"]:
		meshes[k] = S.plumb(meshes[k])
		if k.ends_with("_w"): var st := SurfaceTool.new(); st.create_from(meshes[k], 0); st.generate_tangents(); meshes[k] = st.commit()
func _load_pack(f: String) -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % f)); var b := FileAccess.get_file_as_bytes("res://data/%s.bin" % f)
	for k in j:
		if k.begins_with("_") or f == "mesh" and not k.begins_with("t11"): continue
		var e: Dictionary = j[k]; if e.has("mat"): made_of[k] = e.mat
		var nv := int(e.nv); var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b.slice(e.v, e.v + nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b.slice(e.n, e.n + nv * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = b.slice(e.u, e.u + nv * 8).to_vector2_array(); a[Mesh.ARRAY_COLOR] = b.slice(e.c, e.c + nv * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = b.slice(e.i, e.i + int(e.ni) * 4).to_int32_array()
		var wood: bool = k.ends_with("_w") or f.begins_with("scan")
		if wood:
			var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); a = st.commit_to_arrays()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); meshes[k] = m
	if j.has("_far"): far_of = j._far.of; far_grid = Vector2(j._far.cols, j._far.rows)
var made_of := {}; var far_of := {}; var far_grid := Vector2(8, 6)

func _mm(mesh: Mesh, mat: Material, xf: Array, near: float, far: float, shadow := true, par: Node3D = null) -> MultiMeshInstance3D:
	var c := Vector3.ZERO
	for x: Transform3D in xf: c += x.origin
	c /= xf.size()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): var x: Transform3D = xf[i]; x.origin -= c; mm.set_instance_transform(i, x)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = c
	mi.visibility_range_begin = near; mi.visibility_range_end = far
	if near > 0: mi.visibility_range_begin_margin = 4.0
	if far > 0: mi.visibility_range_end_margin = 4.0
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(par if par else root).add_child(mi); return mi

# ---------------------------------------------------------------- everything that grows
## How far each kind is drawn: close-up model to here, simple model to here, then a flat picture to here
const REACH := {"pine": [44.0, 100.0, 340.0], "oak": [34.0, 92.0, 340.0], "cyp": [34.0, 92.0, 340.0], "snag": [30.0, 90.0, 300.0], "pole": [28.0, 76.0, 260.0], "slim": [26.0, 72.0, 200.0], "gum": [26.0, 72.0, 200.0], "holly": [24.0, 70.0, 210.0], "ypine": [24.0, 66.0, 230.0],
	"briar": [17.0, 62.0, 0.0], "reed": [30.0, 120.0, 0.0], "sedge": [26.0, 115.0, 0.0], "top": [30.0, 95.0, 0.0], "knee": [22.0, 60.0, 0.0], "brush": [24.0, 66.0, 0.0], "honey": [20.0, 60.0, 0.0], "sprig": [22.0, 0.0, 0.0], "log": [28.0, 95.0, 0.0], "stump": [28.0, 90.0, 0.0], "rock": [28.0, 100.0, 0.0], "stick": [30.0, 0.0, 0.0], "fern": [30.0, 0.0, 0.0], "limb": [36.0, 0.0, 0.0]}
const TILT := ["log", "rock", "stump", "top", "limb", "stick", "fern"]      # these lie on the slope
const NO_SHADE := ["sprig", "fern", "sedge", "knee", "stick"]
var by64 := {}                   # 64 m square -> kind -> [[first record, count], ...]
var wide_ := 1.0                  # on open ground there are few enough trees to keep them real a good deal farther out
func _r1(rc: Array) -> float: return rc[1] * lod * (wide_ if rc[2] > 0.0 else 1.0)
var live := {}; var todo: Array = []; var _last := Vector2(1e9, 0); var _q := 1; var mats := {}; var far_mat: ShaderMaterial; var lod := 0.8
func _fam(n: String) -> String: return n.rstrip("0123456789_")

func _things() -> void:
	var kinds: Array = land.names
	for c: Vector2i in land.cells:
		for q in land.cells[c]:
			var k := Vector2i(floori(c.x / 2.0), floori(c.y / 2.0)); if not by64.has(k): by64[k] = {}
			var d: Dictionary = by64[k]; if not d.has(q[0]): d[q[0]] = []
			d[q[0]].append([q[1], q[2]])
	if far_mat == null: far_mat = _sm("impostor", {"tex": _t("faraway"), "grid": far_grid})
	_solo(STAND_TREE)

## The stand's own tree
func _solo(at: Vector2) -> void:
	var x := [Transform3D(Basis(Vector3.UP, 0.7), Vector3(at.x, land.height(at.x, at.y), at.y))]
	for q in [["t11_n_w", "bark", 0.0, 46.0], ["t11_f_w", "bark", 46.0, 0.0], ["t11_n_l", "oakleaf", 0.0, 46.0], ["t11_f_l", "oakleaf", 46.0, 0.0]]: _mm(meshes[q[0]], _mat(q[1], Vector2(0, 100000), q[0].ends_with("_w")), x, q[2], q[3])

const LEAFY := {"pine": {"ragged": 0.85, "fill": 0.10, "flutter": 0.55, "cut": 0.30, "through": 0.35, "tint": Color(0.98, 1.0, 0.94)}, "pinetuft": {"ragged": 0.7, "fill": 0.12, "flutter": 0.45, "cut": 0.30, "through": 0.35, "tint": Color(1.02, 1.04, 0.96)}, "holly": {"flutter": 0.30, "cut": 0.36, "through": 0.55, "tint": Color(1.0, 1.04, 0.96), "shine": 0.10, "puff": 0.72}, "gum": {"flutter": 1.0, "cut": 0.36, "through": 1.0}, "bare": {"flutter": 0.35, "cut": 0.24, "through": 0.0, "tint": Color(0.60, 0.585, 0.57), "twig": 1.0, "fill": 0.42}, "greenbriar": {"rooted": 0.5, "flutter": 0.6, "cut": 0.30, "through": 0.75, "tint": Color(0.80, 0.82, 0.76)}, "reeds": {"rooted": 0.9, "fill": 0.16, "flutter": 1.6, "cut": 0.28, "through": 0.30, "tint": Color(0.76, 0.80, 0.86)}, "oakleaf": {}}
const BARKS := {"pinebark": [1.35, Color(0.72, 0.74, 0.76), 0.35], "bark": [1.0, Color(0.80, 0.79, 0.78), 0.5], "bark2": [1.0, Color(0.72, 0.70, 0.68), 0.5], "bark3": [1.7, Color(0.95, 0.95, 0.93), 0.4], "bark4": [1.0, Color(0.70, 0.69, 0.68), 0.5], "snagbark": [1.0, Color(1, 1, 1), 0.1], "cypbark": [1.0, Color(0.95, 0.92, 0.90), 0.8], "vine": [1.0, Color(0.85, 1.0, 0.55), 0.0]}
func _mat(n: String, span: Vector2, wood: bool, thin := false) -> ShaderMaterial:
	var k := "%s|%d|%d%s" % [n, roundi(span.x), roundi(span.y), "|t" if thin and wood else ""]
	if mats.has(k): return mats[k]
	var m: ShaderMaterial
	if wood:
		var q: Array = BARKS[n]; var tx := n if n != "vine" else "bark4"; m = _sm("wood", {"tex": _t(tx), "tex_n": _t(tx + "_n"), "scale": q[0], "tint": q[1], "moss": q[2], "span": span})
		if thin: m.set_shader_parameter("slim", 0.025)      # stay inside the trunk you see, so it can't shade itself
		wet_mats.append(m); keep_mats.append(m); m.set_shader_parameter("wet", 1.0 if _wet else 0.0)
	else:
		var p: Dictionary = (LEAFY[n] as Dictionary).duplicate(); p.merge({"tex": _t(n), "span": span}); if n in ["pine", "pinetuft", "holly"]: p["tex_n"] = _t(n + "_n"); p["bumpy"] = span.x <= 0.0
		m = _sm("leaf", p)
	mats[k] = m; return m
const SCANS := {"brush": {"cut": 0.40, "flutter": 1.0, "through": 0.6}, "honey": {"cut": 0.40, "flutter": 0.8, "through": 0.3}, "sprig": {"cut": 0.40, "flutter": 0.7, "through": 0.35}, "fern": {"cut": 0.40, "flutter": 0.8, "through": 0.4, "tint": Color(0.80, 0.74, 0.66)}, "log2": {"dust": 0.8}, "log1": {"dust": 0.8}, "stump": {"dust": 0.9}, "rock2": {"dust": 1.0}, "rock1": {"dust": 1.0}, "stick": {}, "limb": {"dust": 0.35}}
func _scan(n: String, span: Vector2) -> ShaderMaterial:
	var fam := n.left(5) if n.begins_with("rock") else (n if n.begins_with("log") else _fam(n)); var k := "s%s|%d|%d" % [fam, roundi(span.x), roundi(span.y)]
	if mats.has(k): return mats[k]
	var tx := "stick" if fam == "limb" else fam; var p: Dictionary = (SCANS[fam] as Dictionary).duplicate(); p.merge({"tex": _t("s_" + tx), "tex_n": _t("s_" + tx + "_n"), "litter": _t("litter"), "span": span}); var m := _sm("scan", p); wet_mats.append(m); keep_mats.append(m); m.set_shader_parameter("wet", 1.0 if _wet else 0.0); mats[k] = m; return m

## Which squares ought to be drawn from here, and in what detail
func _want(eye: Vector2) -> Dictionary:
	var out := {}
	for c: Vector2i in _near_cells(eye, 40.0, 32.0):
		for q in land.cells.get(c, []):
			var nm: String = land.names[q[0]]; if _gap(eye, c, 32.0) < REACH[_fam(nm)][0] * lod + 5.0: out["n|%d|%d|%d" % [q[0], c.x, c.y]] = 1
	wide_ = 1.7 if land.id == "farm" and _q == 2 else 1.0
	for c: Vector2i in _near_cells(eye, 124.0 * wide_, 64.0):
		for i in by64.get(c, {}):
			var rc: Array = REACH[_fam(land.names[i])]; var g := _gap(eye, c, 64.0); if rc[1] > 0.0 and g < _r1(rc) + 6.0 and _span(eye, c, 64.0) > rc[0] * lod - 4.0: out["f|%d|%d|%d" % [i, c.x, c.y]] = 1
	for c: Vector2i in _near_cells(eye, 344.0, 64.0):
		if _span(eye, c, 64.0) > 50.0: out["x|0|%d|%d" % [c.x, c.y]] = 1
	return out
func _near_cells(eye: Vector2, r: float, s: float) -> Array:
	var o := []; var a := (eye - Vector2(r, r) + Vector2(land.half, land.half)) / s; var b := (eye + Vector2(r, r) + Vector2(land.half, land.half)) / s
	for i in range(floori(a.x), floori(b.x) + 1): for j in range(floori(a.y), floori(b.y) + 1): if _gap(eye, Vector2i(i, j), s) < r: o.append(Vector2i(i, j))
	return o
func _gap(e: Vector2, c: Vector2i, s: float) -> float: var lo := Vector2(c) * s - Vector2(land.half, land.half); return e.distance_to(e.clamp(lo, lo + Vector2(s, s)))
func _span(e: Vector2, c: Vector2i, s: float) -> float: var m := Vector2(c) * s - Vector2(land.half, land.half) + Vector2(s, s) / 2.0; return ((e - m).abs() + Vector2(s, s) / 2.0).length()

## Bring the woods around you up to date. all: do the lot now instead of a little every frame
func stream(p: Vector3, all := false) -> void:
	var e := Vector2(p.x, p.z)
	if all or e.distance_to(_last) > 3.0:
		_last = e; var w := _want(e); todo.clear()
		for k in live: if not w.has(k): (live[k] as Array).map(func(n): n.queue_free()); live[k] = null
		for k in live.keys(): if live[k] == null: live.erase(k)
		for k in w: if not live.has(k): todo.append(k)
		if not all: todo.sort_custom(func(a, b): return a[0] == "n" and b[0] != "n")
	var t0 := Time.get_ticks_usec()
	while not todo.is_empty() and (all or Time.get_ticks_usec() - t0 < 1500): var k: String = todo.pop_front(); live[k] = _plant(k)

func _plant(key: String) -> Array:
	var q := key.split("|"); var c := Vector2i(int(q[2]), int(q[3])); var out := []
	if q[0] == "x": return _faraway(c)
	var i := int(q[1]); var nm: String = land.names[i]; var fam := _fam(nm); var rc: Array = REACH[fam]; var near: bool = q[0] == "n"; var runs: Array = []
	if near: runs = land.cells[c].filter(func(g): return g[0] == i).map(func(g): return [g[1], g[2]])
	else: runs = by64[c][i]
	var span := Vector2(0.0, rc[0] * lod) if near else Vector2(rc[0] * lod, _r1(rc)); if near and rc[1] == 0.0: span = Vector2(0, rc[0] * lod)
	var tier := "n" if near else "f"; var mm := _buffer(runs, fam in TILT, 0.02 if fam in ["fern", "sprig", "brush", "honey", "sedge", "reed"] else (0.60 if fam == "holly" else (0.22 if fam == "ypine" else 0.0))); var shade: bool = not fam in NO_SHADE and (near or _gap(_last, c, 64.0) < 105.0)
	if made_of.has("%s_n_w" % nm) or made_of.has("%s_n_l" % nm):
		for s in ["w", "l"]:
			var mk := "%s_%s_%s" % [nm, tier, s]; if not meshes.has(mk): continue
			var casts: bool = shade and (near or fam in ["pine", "oak", "cyp", "holly", "pole", "ypine"]) and not (s == "l" and made_of[mk] == "bare"); var plainer := "%s_f_%s" % [nm, s]
			var swap: bool = near and casts and lean_shadows and meshes.has(plainer); out.append(_put(meshes[mk], _mat(made_of[mk], span, s == "w"), mm, casts and not swap))
			if swap: out.append(_shade(meshes[plainer], _mat(made_of.get(plainer, made_of[mk]), span, s == "w", true), mm))
	else:
		var mk := "%s_%s" % [nm, tier]; var swap: bool = near and shade and lean_shadows and fam in ["brush", "honey"] and meshes.has(nm + "_f")
		if lean_shadows and not near and fam.rstrip("0123456789_") in ["log", "rock", "stump", "honey", "top"]: shade = false          # past thirty yards nobody can pick out the shadow of a log
		var low: bool = lean_shadows and shade and (fam == "limb" or not near and fam == "brush"); if low: shade = false
		if meshes.has(mk): out.append(_put(meshes[mk], _scan(nm, span), mm, shade and not swap))
		if swap: out.append(_shade(meshes[nm + "_f"], _scan(nm, span), mm))
		if low: var sh := _shade(meshes[mk], _scan(nm, span), mm); sh.visibility_range_end = 32.0 if fam == "limb" else 58.0; out.append(sh)
	return out

## A close-up plant's shadow is cast by the simpler model of the same plant: soft shadows can't show the difference, and it is several times cheaper
var lean_shadows := true
func _shade(mesh: Mesh, mat: Material, mm: Array) -> MultiMeshInstance3D: var mi := _put(mesh, mat, mm, true); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; return mi
func _put(mesh: Mesh, mat: Material, mm: Array, shade: bool) -> MultiMeshInstance3D:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = mesh; m.instance_count = mm[1]; m.buffer = mm[0]
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.position = mm[2]
	if not shade: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi); return mi

func _buffer(runs: Array, tilt: bool, sink: float) -> Array:
	var n := 0
	for g in runs: n += g[1]
	var b := PackedFloat32Array(); b.resize(n * 12); var d := land.data; var k := 0; var o0 := Vector3(d.decode_s16(runs[0][0] * 6) / 50.0, 0, d.decode_s16(runs[0][0] * 6 + 2) / 50.0); o0.y = land.height(o0.x, o0.z)
	for g in runs:
		for i in range(g[0], g[0] + g[1]):
			var o: int = i * 6; var x := d.decode_s16(o) / 50.0; var z := d.decode_s16(o + 2) / 50.0; var s := 0.2 + d[o + 4] * 0.01; var a := d[o + 5] / 255.0 * TAU; var y := land.height(x, z) - sink
			if tilt:
				var sl := land.slope(x, z); var q := Basis(Quaternion(Vector3.UP, Vector3(-sl.x, 1, -sl.y).normalized())) * Basis(Vector3.UP, a).scaled(Vector3(s, s, s))
				b[k] = q.x.x; b[k + 1] = q.y.x; b[k + 2] = q.z.x; b[k + 4] = q.x.y; b[k + 5] = q.y.y; b[k + 6] = q.z.y; b[k + 8] = q.x.z; b[k + 9] = q.y.z; b[k + 10] = q.z.z
			else: var ca := cos(a) * s; var sa := sin(a) * s; b[k] = ca; b[k + 2] = sa; b[k + 5] = s; b[k + 8] = -sa; b[k + 10] = ca
			b[k + 3] = x - o0.x; b[k + 7] = y - o0.y; b[k + 11] = z - o0.z; k += 12
	return [b, n, o0]

## A 64 m square of far-off trees in one go. Past the property line the same woods carry on, mirrored.
var card: ArrayMesh
func _faraway(c: Vector2i) -> Array:
	var N := int(land.half * 2.0 / 64.0); var src := c; var mx := c.x < 0 or c.x >= N; var mz := c.y < 0 or c.y >= N
	if c.x < 0: src.x = -1 - c.x
	elif c.x >= N: src.x = 2 * N - 1 - c.x
	if c.y < 0: src.y = -1 - c.y
	elif c.y >= N: src.y = 2 * N - 1 - c.y
	if not by64.has(src): return []
	if card == null:
		var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5, 0, 0), Vector3(.5, 0, 0), Vector3(.5, 1, 0), Vector3(-.5, 1, 0)]); ar[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]); ar[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.004, .998), Vector2(.996, .998), Vector2(.996, .002), Vector2(0.004, .002)]); ar[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3]); card = ArrayMesh.new(); card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var b := PackedFloat32Array(); var n := 0; var d := land.data; var o0 := Vector3((c.x + .5) * 64.0 - land.half, 0, (c.y + .5) * 64.0 - land.half); var beyond := mx or mz
	for i in by64[src]:
		var nm: String = land.names[i]; var f = far_of.get(nm); if f == null: continue
		var fam := _fam(nm); var rc: Array = REACH[fam]; if beyond and fam in ["slim", "gum"]: continue
		for g in by64[src][i]:
			for j in range(g[0], g[0] + g[1]):
				var o: int = j * 6; var x := d.decode_s16(o) / 50.0; var z := d.decode_s16(o + 2) / 50.0; var s := 0.2 + d[o + 4] * 0.01; var y := land.height(x, z) - (0.60 if fam == "holly" else 0.05)
				if mx: x = signf(x) * 2.0 * land.half - x
				if mz: z = signf(z) * 2.0 * land.half - z
				b.append_array([f[1] * s, 0, 0, x - o0.x, 0, f[2] * s, 0, y, 0, 0, s, z - o0.z, float(f[0]), 0.0 if beyond else _r1(rc) / lod, rc[2], d[o + 5] / 255.0]); n += 1
	if n == 0: return []
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = card; m.instance_count = n; m.buffer = b
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = far_mat; mi.position = o0; mi.custom_aabb = AABB(Vector3(-40, -12, -40), Vector3(80, 56, 80)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi); return [mi]
var wet_mats: Array[ShaderMaterial] = []

## A clump of real blades: bent strips, root dark and tip bright
func _blades(n: int, h0: float, h1: float, spread: float, wide: float, segs: int, sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = sd; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := rng.randf() * TAU; var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)); var h := rng.randf_range(h0, h1); var r0 := out.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * spread * sqrt(rng.randf()) * 0.6; var ln := rng.randf_range(0.10, 0.95) * h; var strip := floorf(rng.randf() * 8.0) / 8.0; var tone := rng.randf(); var prev := []
		for k in segs + 1:
			var u := float(k) / segs; var c := r0 + out * ln * u * u + Vector3(0, h * (u - 0.28 * u * u * (ln / h)), 0); var w := wide * (1.0 - pow(u, 2.2)) + 0.0004; var nn := (Vector3(0, 1, 0) * 0.6 + out * 0.5 - out * u * 0.6).normalized()
			var cur := [[c - side * w, Vector2(strip + 0.01, 1.0 - u * 0.95)], [c + side * w, Vector2(strip + 0.115, 1.0 - u * 0.95)]]
			if k > 0:
				for q in ([[prev[0], u - 1.0 / segs], [prev[1], u - 1.0 / segs], [cur[1], u], [prev[0], u - 1.0 / segs], [cur[1], u], [cur[0], u]] if k < segs else [[prev[0], u - 1.0 / segs], [prev[1], u - 1.0 / segs], [cur[1], u]]): st.set_normal(nn); st.set_uv(q[0][1]); st.set_color(Color(q[1], 1, tone)); st.add_vertex(q[0][0])
			prev = cur
	st.index(); return st.commit()

var carpets: Array = []          # [multimesh, full count]
func _carpets() -> void:
	# a fallen leaf: a small sheet with enough points to curl
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		for j in 2:
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var u := Vector2((i + q[0]) / 3.0, (j + q[1]) / 2.0); st.set_uv(u); st.set_normal(Vector3.UP); st.add_vertex(Vector3(u.x - 0.5, 0, u.y - 0.5))
	st.index()
	var kinds := [[st.commit(), "leaves", 46000 if land.id == "farm" else 30000, 26.0, 13.0, 0, 0.7, 1.15, true], [_blades(30, 0.15, 0.40, 0.24, 0.0034, 4, 3), "blade", 5200, 30.0, 15.0, 1, 0.7, 1.15, false], [_blades(38, 0.045, 0.14, 0.22, 0.0028, 3, 4), "blade", 13500, 24.0, 12.0, 2, 0.8, 1.2, false]]
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for q in kinds:
		var m := _sm("carpet", {"tex": _t(q[1]), "height": heights, "splat": _t("splat_" + land.id), "under": _t("under_" + land.id), "zone": _t("zone_" + land.id), "feel": _t("feel_" + land.id), "cell": land.cell, "dry": 0.0 if land.id == "farm" else 1.0, "box": q[3], "reach": q[4], "kind": q[5]}); wet_mats.append(m); carpet_mats.append(m)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q[0]; mm.instance_count = q[2]
		for i in int(q[2]): var k := rng.randf_range(q[6], q[7]); mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, k, 1)), Vector3(rng.randf() * q[3], 0, rng.randf() * q[3])))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.custom_aabb = AABB(Vector3(-700, -80, -700), Vector3(1400, 200, 1400)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi); carpets.append([mm, q[2], mi])
	_feet_ready()
var carpet_mats: Array[ShaderMaterial] = []
## Litter heaped against the foot of every trunk near you, and leaves caught there, so a tree grows out of the floor instead of standing on it.
## Each trunk keeps its own place in the list while it's near: only the ones coming and going change
const FEET := 420; var feet: Array = []; var foot_at := {}; var foot_free: Array = []; var _foot_last := Vector2(1e9, 0)
func _feet_ready() -> void:
	feet.clear(); foot_at.clear(); foot_free = range(FEET); _foot_last = Vector2(1e9, 0); var p := {"height": heights, "cell": land.cell, "dry": 0.0 if land.id == "farm" else 1.0}
	for k in ["splat", "zone", "feel"]: p[k] = _t(k + "_" + land.id)
	var ring_ := SurfaceTool.new(); ring_.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 48; var us := [0.0, 0.1, 0.2, 0.38, 0.55, 0.75, 1.0]
	for u in us: for i in n: ring_.set_normal(Vector3.UP); ring_.add_vertex(Vector3(sin(TAU * i / n), u, cos(TAU * i / n)))
	for j in us.size() - 1: for i in n: var a := j * n + i; var b := j * n + (i + 1) % n; for k in [a, b, a + n, b, b + n, a + n]: ring_.add_index(k)
	var card := SurfaceTool.new(); card.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in 96: for i in 2: for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var u := Vector2((i + q[0]) / 2.0, q[1]); card.set_uv(u); card.set_color(Color(l / 96.0, 0, 0)); card.set_normal(Vector3.UP); card.add_vertex(Vector3(u.x - 0.5, 0, u.y - 0.5))
	card.index(); var gp := p.duplicate(); for k in ["litter", "litter2", "straw", "sand", "mud", "turf"]: gp[k] = _t(k); gp[k + "_n"] = _t(k + "_n")
	p["tex"] = _t("leaves"); p.erase("dry")
	for q in [[ring_.commit(), "feet", gp], [card.commit(), "drift", p]]:
		var m := _sm(q[1], q[2]); wet_mats.append(m); carpet_mats.append(m); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q[0]; mm.instance_count = FEET
		for i in FEET: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -900, 0))); mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.custom_aabb = AABB(Vector3(-700, -80, -700), Vector3(1400, 200, 1400)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi); feet.append(mm)
func _feet_near(e: Vector2) -> void:
	if feet.is_empty() or e.distance_to(_foot_last) < 2.0: return
	_foot_last = e; var near := {}; 
	for q: Vector3 in land.near_trunks(e, 28.0): if q.z > 0.035 and Vector2(q.x, q.y).distance_to(e) < 28.0: near[Vector2(q.x, q.y)] = q.z
	for k in foot_at.keys(): if not near.has(k): var i: int = foot_at[k]; foot_at.erase(k); foot_free.append(i); for mm in feet: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -900, 0)))
	for k: Vector2 in near:
		if foot_at.has(k) or foot_free.is_empty(): continue
		var i: int = foot_free.pop_back(); foot_at[k] = i
		for mm in feet: mm.set_instance_custom_data(i, Color(near[k], fposmod(k.x * 0.713 + k.y * 0.371, 1.0), 0, 0)); mm.set_instance_transform(i, Transform3D(Basis(), Vector3(k.x, land.height(k.x, k.y), k.y)))

var leaves_air: GPUParticles3D
func _falling() -> void:
	var g := GPUParticles3D.new(); leaves_air = g; g.amount = 46; g.lifetime = 11; g.preprocess = 11; g.visibility_aabb = AABB(Vector3(-40, -16, -40), Vector3(80, 32, 80)); g.local_coords = false
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(30, 5, 30); m.gravity = Vector3(0, -0.35, 0); m.direction = Vector3(0, -1, 0); m.initial_velocity_min = 0.35; m.initial_velocity_max = 0.8; m.damping_min = 0.25; m.damping_max = 0.35
	m.angular_velocity_min = -160; m.angular_velocity_max = 160; m.angle_min = 0; m.angle_max = 360; m.turbulence_enabled = true; m.turbulence_noise_strength = 0.6; m.turbulence_noise_scale = 2.2; m.turbulence_influence_min = 0.06; m.turbulence_influence_max = 0.14; m.particle_flag_rotate_y = true; m.scale_min = 0.7; m.scale_max = 1.2
	g.process_material = m; var q := QuadMesh.new(); q.size = Vector2(0.10, 0.10); q.orientation = PlaneMesh.FACE_Z; g.draw_pass_1 = q
	var l := _sm("leaf", {"tex": _t("leaf1"), "flutter": 0.0}); g.material_override = l; g.position = Vector3(-6, 9, 0); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)

func _clump(w: float, h: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a := PI * i / n + 0.3; var s := Vector3(cos(a), 0, sin(a)) * w / 2
		var p := [-s, s, s + Vector3(0, h, 0), -s + Vector3(0, h, 0)]; var u := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]; var sh := [0.0, 0.0, 1.0, 1.0]
		for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3.UP); st.set_uv(u[k]); st.set_color(Color(sh[k], 0.95, 1)); st.add_vertex(p[k])
	return st.commit()

func _field() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var short := {}; var tall := {}; var ends := []; var ragged := FastNoiseLite.new(); ragged.seed = 21; ragged.frequency = 0.075
	for r in land.routes: ends.append(r.pts[r.pts.size() - 1])
	for i in 105000:
		var x := rng.randf_range(4, 122); var z := rng.randf_range(-72, 62); var o := land.openness(x, z); var c := Vector2i(floori(x / 20), floori(z / 20))
		var g := Vector3(x, land.height(x, z) - 0.01, z)
		if o > 0.75:
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.2), 1) * rng.randf_range(0.8, 1.25))
			if not short.has(c): short[c] = []
			short[c].append(Transform3D(b, g))
		elif o > 0.05 and rng.randf() < 0.85:
			if Vector2(x, z).length() < 6: continue
			var near := false
			for r in land.routes:
				var e: Vector2 = r.pts[r.pts.size() - 1]
				if e.distance_to(Vector2(x, z)) < 2.4: near = true
			if near: continue
			var lush := clampf(ragged.get_noise_2d(x, z) * 1.6 + 0.55, 0, 1)      # weeds grow in patches, not in a hedge
			if rng.randf() > lush * 1.15: continue
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.45, 0.8) * lerpf(0.6, 1.4, lush))
			if not tall.has(c): tall[c] = []
			tall[c].append(Transform3D(b, g))
	var gm := _sm("leaf", {"tex": _t("grass"), "flutter": 0.5, "cut": 0.3, "tint": Color(0.56, 0.62, 0.47), "through": 0.25}); var tm := _sm("leaf", {"tex": _t("tall"), "flutter": 1.6, "cut": 0.3})
	leaf_mats.append(gm); leaf_mats.append(tm)
	var m1 := _clump(0.50, 0.135, 3); var m2 := _clump(0.62, 0.95, 3); var m3 := _clump(0.42, 1.35, 2); var om := _sm("leaf", {"tex": _t("golden"), "flutter": 1.8, "cut": 0.3}); leaf_mats.append(om)
	var gold := {}
	for i in 26000:
		var x := rng.randf_range(2, 126); var z := rng.randf_range(-76, 66); var o := land.openness(x, z)
		if o < 0.02 or o > 0.55 or Vector2(x, z).length() < 6 or rng.randf() > ragged.get_noise_2d(x, z) * 1.7 + 0.5: continue
		var close := false
		for e in ends:
			if (e as Vector2).distance_to(Vector2(x, z)) < 2.4: close = true; break
		if close: continue
		var c := Vector2i(floori(x / 20), floori(z / 20)); var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.15), 1) * rng.randf_range(0.6, 1.1)), Vector3(x, land.height(x, z) - 0.02, z)); var d: Dictionary = gold if rng.randf() < 0.22 else tall
		if not d.has(c): d[c] = []
		d[c].append(tr)
	for c in short: grass_nodes.append(_mm(m1, gm, short[c], 0, 105, false))

## Posted signs along the property line, on whatever tree is handy, or on a stake where the line crosses open ground. They face in, as a neighbour's would
var posted: Array = []
func _posted() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 61; var L: float = land.walk; var at := []; var stakes := []; posted.clear()
	for side in 4:
		var u := -L + 8.0
		while u < L - 4.0:
			var inn: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][side]; var on := -inn * L + inn.orthogonal() * u; var best := Vector3.ZERO; var bd := 11.0      # which way is in
			for q: Vector3 in land.near_trunks(on - inn * 1.8, 10.0):
				var p := Vector2(q.x, q.y); var past := -(p - on).dot(inn); if past < 0.35 or past > 5.0 or q.z < 0.115 or q.z > 0.45: continue
				var d := absf((p - on).dot(inn.orthogonal())) + past * 0.8; if d < bd: bd = d; best = q
			var face := inn.rotated(r.randf_range(-0.28, 0.28)); var spot := Vector2.ZERO; var rad := 0.045
			if best != Vector3.ZERO: spot = Vector2(best.x, best.y); rad = best.z
			elif land.openness(on.x, on.y) > 0.35 and land.depth(on.x, on.y) < 0.1: spot = on - inn * 0.8; stakes.append(Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(spot.x, land.height(spot.x, spot.y) + 0.70, spot.y)))
			if spot != Vector2.ZERO:
				var y := land.height(spot.x, spot.y) + (r.randf_range(1.45, 1.75) if best != Vector3.ZERO else 1.28); var c := spot + face * (rad * 1.02 + 0.012); var b := Basis(Vector3.UP, atan2(face.x, face.y)) * Basis(Vector3.BACK, r.randf_range(-0.07, 0.07))
				at.append([Transform3D(b, Vector3(c.x, y, c.y)), [0, 0, 1, 1, 1, 2][r.randi() % 6]]); posted.append(c)
			u += r.randf_range(17.0, 27.0)
	if at.is_empty(): return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)                 # bent a little round the trunk, seen from both sides
	for i in 6:
		for q in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]: var x: float = (i + q[0]) / 6.0 - 0.5; st.set_uv(Vector2((x + 0.5) / 3.0, 1.0 - q[1])); st.set_normal(Vector3(x * 0.7, 0, 1).normalized()); st.add_vertex(Vector3(x * 0.29, (q[1] - 0.5) * 0.29, -x * x * 0.055))
	st.index(); st.generate_tangents(); var mesh := st.commit(); var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = mesh; m.instance_count = at.size()
	for i in at.size(): m.set_instance_transform(i, at[i][0]); m.set_instance_custom_data(i, Color(at[i][1] / 3.0, 0, 0, 0))
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/posted.gdshader"); mat.set_shader_parameter("tex", _t("posted")); _tell(mat)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi)
	if not stakes.is_empty():
		var bx := BoxMesh.new(); bx.size = Vector3(0.085, 1.5, 0.085); var wood := StandardMaterial3D.new(); wood.albedo_texture = _t("snagbark"); wood.uv1_scale = Vector3(0.4, 1.6, 1); wood.albedo_color = Color(0.62, 0.58, 0.52); wood.roughness = 0.95; _mm(bx, wood, stakes, 0.0, 0.0)
func _stand() -> void:
	var n: Node3D = (load("res://scripts/stands.gd") as GDScript).ladder_stand(0.193); n.position = Vector3(0, land.height(0, 0), 0); root.add_child(n)

func _far() -> void:
	var w := StandardMaterial3D.new(); w.albedo_color = Color(0.33, 0.29, 0.24); w.roughness = 1
	var post := CylinderMesh.new(); post.top_radius = .06; post.bottom_radius = .07; post.height = 1.4; var xf := []; var wires := []
	for i in 127:
		var z := -252.0 + i * 4.0; var x := 128.0 + 1.5 * sin(z * 0.03); xf.append(Transform3D(Basis(), Vector3(x, land.height(x, z) + .6, z)))
		if i > 0:
			for y in [.45, .85, 1.2]: var a: Vector3 = xf[i - 1].origin; var b: Vector3 = xf[i].origin; wires.append([[a + Vector3(0, y - .6, 0), b + Vector3(0, y - .6, 0)], [.006, .006], 3])
	_mm(post, w, xf, 0, 0); var wm := Bow.mesh_of(wires, Color(.3, .3, .3)); wm.material_override = Bow.thin(Color(.3, .3, .3), .006); root.add_child(wm)
	# an old tobacco barn: boards gone grey-brown, rust running down the tin, a lean-to and a silo
	var bx := 172.0; var bz := -46.0; var g := land.height(bx, bz) - .5
	var pm := func(n: String, c: Color, sc: float, metal := 0.0): var m := StandardMaterial3D.new(); m.albedo_texture = _t(n); m.albedo_color = c; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * sc; m.roughness = 0.92; m.metallic = metal; m.metallic_specular = 0.2; return m
	var wear := FastNoiseLite.new(); wear.seed = 4; wear.frequency = 0.02; wear.fractal_octaves = 5; var nt := NoiseTexture2D.new(); nt.noise = wear; nt.seamless = true; nt.width = 256; nt.height = 256
	var stain := func(m: StandardMaterial3D, c0: Color, c1: Color, sc: float): var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.30, 0.68]); gr.colors = PackedColorArray([c0, c1]); var n2 := nt.duplicate(); n2.color_ramp = gr; m.detail_enabled = true; m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL; m.detail_albedo = n2; m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2; m.uv2_triplanar = true; m.uv2_world_triplanar = true; m.uv2_scale = Vector3(sc, sc * 0.22, sc); return m
	var red: Material = stain.call(pm.call("planks", Color(0.46, 0.25, 0.20), 0.5), Color(0.55, 0.62, 0.62), Color(1.0, 0.95, 0.90), 0.22); var grey: Material = stain.call(pm.call("planks", Color(0.40, 0.37, 0.33), 0.5), Color(0.5, 0.5, 0.5), Color(1, 1, 1), 0.3)
	var roof: Material = stain.call(pm.call("tin", Color(0.62, 0.60, 0.58), 0.4, 0.15), Color(0.55, 0.27, 0.15), Color(0.95, 0.93, 0.92), 0.16); var con: Material = stain.call(pm.call("concrete", Color(0.66, 0.65, 0.61), 0.35), Color(0.45, 0.44, 0.40), Color(1, 1, 1), 0.12)
	var hole := StandardMaterial3D.new(); hole.albedo_color = Color(0.012, 0.011, 0.010); hole.roughness = 1.0; hole.metallic_specular = 0.0
	var add := func(m: Mesh, mt: Material, p: Vector3, r := Vector3.ZERO): var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mt; mi.position = p; mi.rotation = r; root.add_child(mi)
	var bxm := func(x: float, y: float, z: float) -> BoxMesh: var q := BoxMesh.new(); q.size = Vector3(x, y, z); return q
	add.call(bxm.call(11, 6, 20), red, Vector3(bx, g + 3, bz)); var pr := PrismMesh.new(); pr.size = Vector3(11, 4.2, 20); add.call(pr, red, Vector3(bx, g + 8.1, bz))
	for s in [-1.0, 1.0]: add.call(bxm.call(7.75, 0.10, 21.4), roof, Vector3(bx + s * 3.05, g + 8.32, bz), Vector3(0, 0, -s * atan2(4.2, 5.5)))
	var wx := bx - 5.52                                        # the long side facing the field
	add.call(bxm.call(0.06, 3.7, 3.6), hole, Vector3(wx, g + 1.95, bz + 3.4)); add.call(bxm.call(0.14, 3.9, 2.0), grey, Vector3(wx - 0.06, g + 1.95, bz + 6.3)); add.call(bxm.call(0.12, 0.16, 8.6), grey, Vector3(wx - 0.05, g + 3.98, bz + 4.4))
	for q in [[-7.4, 3.9, 0.9, 1.1], [-3.4, 3.9, 0.9, 1.1], [8.6, 4.2, 0.9, 1.1]]: add.call(bxm.call(0.06, q[3], q[2]), hole, Vector3(wx, g + q[1], bz + q[0])); for e in [-1.0, 1.0]: add.call(bxm.call(0.10, q[3] + 0.2, 0.12), grey, Vector3(wx - 0.02, g + q[1], bz + q[0] + e * (q[2] / 2.0 + 0.05)))
	for z2 in [-10.03, 10.03]: add.call(bxm.call(1.5, 1.7, 0.06), hole, Vector3(bx, g + 7.2, bz + z2))
	add.call(bxm.call(5.2, 0.09, 10.5), roof, Vector3(wx - 2.2, g + 3.35, bz - 5.2), Vector3(0, 0, 0.24)); add.call(bxm.call(0.08, 2.7, 10.0), hole, Vector3(wx - 0.02, g + 1.4, bz - 5.2))
	for i in 5: add.call(bxm.call(0.16, 2.9, 0.16), grey, Vector3(wx - 4.4, g + 1.35, bz - 10.0 + i * 2.4))
	var sl := CylinderMesh.new(); sl.top_radius = 2.2; sl.bottom_radius = 2.25; sl.height = 13; add.call(sl, con, Vector3(bx + 1, g + 6.5, bz + 14.5)); var dome := SphereMesh.new(); dome.radius = 2.25; dome.height = 3.2; add.call(dome, roof, Vector3(bx + 1, g + 13, bz + 14.5))
	var band := CylinderMesh.new(); band.top_radius = 2.27; band.bottom_radius = 2.27; band.height = 0.05
	for i in 11: add.call(band, grey, Vector3(bx + 1, g + 1.0 + i * 1.1, bz + 14.5))
	# round bales nobody has fetched in yet
	var bale := CylinderMesh.new(); bale.top_radius = 0.76; bale.bottom_radius = 0.76; bale.height = 1.35; bale.radial_segments = 28; var hay: Material = stain.call(pm.call("straw", Color(1.0, 1.0, 1.0), 1.4), Color(0.70, 0.72, 0.62), Color(1.0, 1.0, 0.92), 0.7); (hay as StandardMaterial3D).albedo_texture = _t("blade") if false else null; (hay as StandardMaterial3D).albedo_color = Color(0.21, 0.175, 0.115)
	for q in [[112.0, -58.0, 0.4], [96.0, -52.0, 1.9], [117.5, -22.0, 0.9], [103.0, -8.0, 2.6], [119.0, 6.0, 0.2], [88.0, 44.0, 1.2]]: add.call(bale, hay, Vector3(q[0], land.height(q[0], q[1]) + 0.70, q[1]), Vector3(PI / 2, q[2], 0))

## Hills and woods beyond the fence line, so the farm sits in real country
func _beyond() -> void:
	ring = Node3D.new(); root.add_child(ring)
	var tl := _t("treeline")
	for q in ([[400.0, 26.0, -1.0, 10.0, 18, 0.0, 0.95], [500.0, 30.0, 8.0, 17.0, 20, 0.31, 0.92], [640.0, 38.0, 24.0, 30.0, 20, 0.57, 0.90]] if land.id == "farm" else [[352.0, 25.0, -3.0, 1.5, 17, 0.0, 0.62], [430.0, 29.0, -3.0, 2.0, 17, 0.31, 0.70]]):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 180; var nz := FastNoiseLite.new(); nz.seed = int(q[0]); nz.frequency = 0.9
		var top := func(i: int) -> Array: var a: float = TAU * (i % n) / n; var y: float = q[2] + q[3] * nz.get_noise_2d(cos(a) * 1.6, sin(a) * 1.6) + (7.0 * smoothstep(0.2, 1.0, cos(a)) if land.id == "farm" else 0.0); return [Vector3(cos(a), 0, sin(a)) * q[0], y]
		for i in n:
			var a: Array = top.call(i); var b: Array = top.call(i + 1); var u0: float = float(i) / n * q[4] + q[5]; var u1: float = float(i + 1) / n * q[4] + q[5]
			var v := [a[0] + Vector3(0, a[1], 0), b[0] + Vector3(0, b[1], 0), b[0] + Vector3(0, b[1] + q[1], 0), a[0] + Vector3(0, a[1] + q[1], 0)]; var uv := [Vector2(u0, 0.99), Vector2(u1, 0.99), Vector2(u1, 0.01), Vector2(u0, 0.01)]
			for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3(0, 1, 0)); st.set_uv(uv[k]); st.set_color(Color(0, q[6], 1)); st.add_vertex(v[k])
			var g := [a[0] + Vector3(0, a[1] + 0.6, 0), b[0] + Vector3(0, b[1] + 0.6, 0), b[0] * 0.62 + Vector3(0, -34, 0), a[0] * 0.62 + Vector3(0, -34, 0)]      # hillside in front of each line of trees
			for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3(0, 1, 0)); st.set_uv(Vector2(0.5, 0.975)); st.set_color(Color(0, q[6] * 1.15, 1)); st.add_vertex(g[k])
			if land.id != "farm":          # low growth behind the trunks, or the sky glitters through at the bottom of the woods
				var w := [a[0] * 1.01 + Vector3(0, a[1], 0), b[0] * 1.01 + Vector3(0, b[1], 0), b[0] * 1.01 + Vector3(0, b[1] + 12.0 + 2.5 * sin(i * 2.3 + 2.3), 0), a[0] * 1.01 + Vector3(0, a[1] + 12.0 + 2.5 * sin(i * 2.3), 0)]
				for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3(0, 1, 0)); st.set_uv(Vector2(0.5, 0.975)); st.set_color(Color(0, q[6] * 0.80, 1)); st.add_vertex(w[k])
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/far.gdshader"); m.set_shader_parameter("tex", tl)
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ring.add_child(mi)
var ring: Node3D

func _light() -> void:
	sky.shader = load("res://shaders/sky.gdshader")
	var s := Sky.new(); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = s; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.4; env.ambient_light_sky_contribution = 0.45
	env.fog_enabled = true; env.fog_aerial_perspective = 0.5; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.07
	env.ssao_enabled = true; env.ssao_radius = 1.0; env.ssao_intensity = 2.4; env.ssao_power = 1.6
	env.volumetric_fog_enabled = true; env.volumetric_fog_length = 110; env.volumetric_fog_anisotropy = 0.7; env.volumetric_fog_ambient_inject = 0.12
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.0
	env.glow_enabled = true; env.glow_intensity = 0.22; env.glow_bloom = 0.01; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.glow_hdr_threshold = 1.0; env.ssr_fade_in = 0.1; env.ssr_fade_out = 1.5; env.ssr_depth_tolerance = 0.4
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 130; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_blend_splits = true; sun.light_angular_distance = 0.0; sun.shadow_bias = 0.09; sun.shadow_normal_bias = 0.9; sun.shadow_blur = 1.6
	add_child(sun); moon.light_color = Color(0.62, 0.72, 1.0); moon.light_specular = 0.3; moon.shadow_enabled = false; moon.rotation = Vector3(-0.9, 0.7, 0); moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; moon.visible = false; add_child(moon)

const KEY_SKY := [        # sun height, zenith, horizon, glow, sunlight, brightness
	[14.0, Color(0.27, 0.43, 0.68), Color(0.76, 0.81, 0.85), Color(0.98, 0.86, 0.66), Color(1.0, 0.84, 0.64), 1.00],
	[6.0, Color(0.29, 0.42, 0.66), Color(0.84, 0.80, 0.77), Color(1.0, 0.68, 0.38), Color(1.0, 0.68, 0.42), 0.92],
	[1.0, Color(0.36, 0.47, 0.68), Color(0.88, 0.78, 0.75), Color(1.0, 0.62, 0.40), Color(1.0, 0.46, 0.22), 0.72],
	[-2.5, Color(0.38, 0.46, 0.65), Color(0.83, 0.70, 0.74), Color(0.98, 0.60, 0.46), Color(1.0, 0.4, 0.2), 0.42],
	[-6.0, Color(0.27, 0.33, 0.50), Color(0.62, 0.51, 0.58), Color(0.86, 0.50, 0.40), Color(1.0, 0.4, 0.2), 0.20],
	[-10.0, Color(0.095, 0.125, 0.225), Color(0.25, 0.235, 0.32), Color(0.42, 0.28, 0.28), Color(1.0, 0.4, 0.2), 0.085],
	[-16.0, Color(0.028, 0.038, 0.072), Color(0.055, 0.064, 0.098), Color(0.060, 0.064, 0.090), Color(1.0, 0.4, 0.2), 0.035]]

## keep rain and drifting leaves around the camera
func follow(p: Vector3, all := false) -> void:
	if p.distance_to(_eye_at) > 0.05:
		_eye_at = p
		for m in sm_all: m.set_shader_parameter("eye_at", p)
	stream(p, all); _shade_now(); _around_you(Vector2(p.x, p.z), all)
	if ring and land.id != "farm": ring.position = Vector3(p.x, 0, p.z)
	_feet_near(Vector2(p.x, p.z))
	for m in carpet_mats: m.set_shader_parameter("eye", p)
	if not carpets.is_empty():
		var lo := 1.0; var hi := 0.0
		for q in [Vector2.ZERO, Vector2(12, 0), Vector2(-12, 0), Vector2(0, 12), Vector2(0, -12), Vector2(8, 8), Vector2(-8, 8), Vector2(8, -8), Vector2(-8, -8)]: var o := land.openness(p.x + q.x, p.z + q.y); lo = minf(lo, o); hi = maxf(hi, o)
		carpets[0][2].visible = lo < 0.7; carpets[1][2].visible = lo < 0.75; carpets[2][2].visible = hi > 0.3
	if drops: drops.position = p + Vector3(0, 6, 0)
	if leaves_air: leaves_air.position = p + Vector3(-6, 5, 0)

## k: 0 broad light, 1 too dark to shoot, 1.4 night. The same in the morning, only the other way round and in the east. Returns how much light there is.
var dim := 0.0                   # how dark it is to the eye, for the edges of your view
## across: the middle of the day, 0 when the morning light is done, 1 when the evening light begins. The sun swings from one side to the other and climbs in between
## The sky lets go slowly: it starts well before the sun is down and never drops off a ledge
const FADE := [[12.0, 1.0], [9.0, 0.96], [6.0, 0.87], [3.0, 0.75], [0.8, 0.65], [-1.5, 0.53], [-3.5, 0.44], [-6.0, 0.46], [-10.0, 0.95], [-12.0, 1.0]]
func _fade(el: float) -> float:
	for i in FADE.size() - 1: if el >= FADE[i + 1][0]: return lerpf(FADE[i + 1][1], FADE[i][1], clampf((el - FADE[i + 1][0]) / (FADE[i][0] - FADE[i + 1][0]), 0, 1))
	return 1.0
func time_of_day(k: float, am := false, across := -1.0) -> float:
	if across < 0.0: across = 0.0 if am else 1.0
	var noon := sin(across * PI); var early := 1.0 - smoothstep(0.0, 0.5, across)
	var el := lerpf(14.0, -5.5, pow(clampf(k, 0, 1), 1.2)) - 5.0 * smoothstep(0.62, 1.0, k) - maxf(0.0, k - 1.0) * 28.0 + 19.0 * noon; var az := deg_to_rad(lerpf(128.0, 232.0, across) + minf(k, 1.2) * (18.0 if not am else -18.0))
	var i := 0
	while i < KEY_SKY.size() - 2 and el < KEY_SKY[i + 1][0]: i += 1
	var a: Array = KEY_SKY[i]; var b: Array = KEY_SKY[i + 1]; var u: float = clampf((a[0] - el) / (a[0] - b[0]), 0, 1)
	var zen: Color = a[1].lerp(b[1], u); var hor: Color = a[2].lerp(b[2], u); var gl: Color = a[3].lerp(b[3], u); var sc: Color = a[4].lerp(b[4], u); var br: float = lerpf(a[5], b[5], u)
	var grey := smoothstep(0.55, 0.95, cover)                 # overcast takes the colour out
	var flat := Color(0.60, 0.62, 0.65) * lerpf(0.35, 1.0, br); zen = zen.lerp(flat * 0.82, grey); hor = hor.lerp(flat, grey); gl = gl.lerp(flat, grey * 0.9)
	var e := deg_to_rad(maxf(el, 1.2)); var to := Vector3(sin(az) * cos(e), sin(e), -cos(az) * cos(e)); var ts := Vector3(sin(az) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), -cos(az) * cos(deg_to_rad(el)))
	sun.look_at_from_position(Vector3.ZERO, -to, Vector3.UP)
	sc = sc.lerp(Color(1.0, 0.80, 0.66), 0.25 * early).lerp(Color(1.0, 0.94, 0.86), 0.7 * noon); gl = gl.lerp(Color(1.0, 0.55, 0.50), 0.22 * smoothstep(-8.0, 0.0, el) * early)
	var up := smoothstep(-0.8, 3.0, el); dim = 1.0 - smoothstep(-9.0, 9.0, el) * lerpf(1.0, 0.82, grey)
	sun.light_energy = 4.3 * up * lerpf(0.5, 1.0, smoothstep(1.0, 9.0, el)) * lerpf(1.0, 0.06, grey); sun.visible = sun.light_energy > 0.01; sun.light_color = sc; faint = grey > 0.85; _reach_of_sun()
	for q in [["zenith", zen], ["horizon", hor], ["glow", gl], ["sun_dir", ts], ["cover", cover], ["energy", (lerpf(0.34, 1.05, br) + 0.30 * smoothstep(5.0, -2.0, el) * smoothstep(-11.0, -4.0, el)) * _fade(el)], ["stars", smoothstep(-7.0, -13.0, el) * (1.0 - smoothstep(0.3, 0.8, cover))], ["sun_up", up * (1.0 - grey)], ["cloud_lit", sc.lerp(hor, 0.45 + 0.47 * smoothstep(-1.0, -7.0, el)) * lerpf(0.5, 1.05, br)], ["cloud_dark", zen.lerp(hor, 0.45) * lerpf(0.55, 0.85, br)], ["haze", (hor * lerpf(0.55, 1.0, br)).lerp(Color(0.56, 0.57, 0.58) * lerpf(0.4, 1.0, br), 0.5)], ["haze_e", lerpf(0.02, 0.46, pow(br, 1.3))]]: sky.set_shader_parameter(q[0], q[1])
	if water_m:
		var hz := (hor * lerpf(0.55, 1.0, br)).lerp(Color(0.56, 0.57, 0.58) * lerpf(0.4, 1.0, br), 0.5); var en := lerpf(0.34, 1.05, br); var lo := hor.srgb_to_linear() * en; var hi := zen.srgb_to_linear() * en
		water_m.set_shader_parameter("haze", hz); water_m.set_shader_parameter("haze_e", lerpf(0.02, 0.46, pow(br, 1.3))); water_m.set_shader_parameter("sky_lo", Vector3(lo.r, lo.g, lo.b)); water_m.set_shader_parameter("sky_hi", Vector3(hi.r, hi.g, hi.b))
	# under an open sky the light is cool and even; the woods take their share away in the shaders
	env.ambient_light_color = hor.lerp(Color(0.56, 0.58, 0.60), 0.80); env.ambient_light_energy = lerpf(0.13, 1.26, pow(br, 0.88)) * lerpf(1.0, 1.10, grey) * lerpf(1.0, _fade(el), 0.45); Kit.Body.sky_light(env.ambient_light_color * env.ambient_light_energy * 0.95); env.adjustment_saturation = lerpf(1.0, 0.45, smoothstep(0.50, 1.0, dim))          # in poor light your eyes lose the colours first
	_grade(1.0 - smoothstep(0.35, 0.9, dim))
	_br = br; _expose()
	_among(); var late := smoothstep(-3.0, -9.0, el); for m in carpet_mats + [ground_mat]: m.set_shader_parameter("night", late)
	env.fog_density = 0.0015 * haze; env.volumetric_fog_density = 0.0040 * haze * lerpf(1.0, 1.5, early) * lerpf(1.0, 0.6, noon)
	env.fog_light_color = (hor * lerpf(0.55, 1.0, br)).lerp(Color(0.56, 0.57, 0.58) * lerpf(0.4, 1.0, br), 0.5); env.fog_light_energy = lerpf(0.02, 0.46, pow(br, 1.3)); env.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	moon.light_energy = 0.055 * smoothstep(-6.0, -12.0, el) * lerpf(1.0, 0.25, grey); moon.visible = moon.light_energy > 0.002
	return clampf(br * lerpf(0.78, 1.0, up) * lerpf(1.0, 0.85, grey), 0.035, 1)

## Daylight has bright brights and deep darks. The curve lets go as the light does
var _graded := -1.0; var _grade_t := GradientTexture1D.new()
const CURVE := [[0.0, 0.0], [0.03, 0.016], [0.10, 0.085], [0.22, 0.225], [0.36, 0.40], [0.50, 0.60], [0.62, 0.77], [0.74, 0.90], [0.88, 0.98], [1.0, 1.0]]
func _grade(k: float) -> void:
	if absf(k - _graded) < 0.03 and _graded >= 0.0: return
	_graded = k; var g := Gradient.new(); var x := PackedFloat32Array(); var c := PackedColorArray()
	for q in CURVE: x.append(q[0]); var y: float = lerpf(q[0], q[1], k); c.append(Color(y, y, y))
	g.offsets = x; g.colors = c; _grade_t.width = 512; _grade_t.gradient = g; env.adjustment_color_correction = _grade_t
## When the picture can't keep up, give away the things you would miss least, one step at a time
var ease_ := 0; var _vp: Viewport
var faint := false               # an overcast sun hardly casts a shadow, so there is no sense in paying for them far away
func _reach_of_sun() -> void:
	sun.directional_shadow_max_distance = [70, 110, 140][_q] * [1.0, 0.85, 0.80, 0.70, 0.60, 0.50][ease_] * (0.4 if faint else 1.0); sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if faint else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	env.volumetric_fog_length = minf(110.0, sun.directional_shadow_max_distance * 0.96)      # mist past the last shadow would be lit as if no tree stood there
	var far_ := sun.directional_shadow_max_distance if sun.visible else 0.5
	if absf(far_ - _shade_from) > 0.1: _shade_reach()
## Mist out in the open takes its light from the whole sky and the sun. In under the trees it stands in their shade, or the feet of the far trunks glow
var among := 0.0; var _deep := Vector2.ZERO; var _deep_at := Vector2(1e9, 0)
func _around_you(e: Vector2, now: bool) -> void:
	if e.distance_to(_deep_at) > 2.0 or now: _deep_at = e; _deep = _how_deep(e)
	if absf(_deep.x - among) + absf(_deep.y - gloom) < 0.004: return
	var k := 1.0 if now else minf(get_process_delta_time() * 0.7, 1.0); among = lerpf(among, _deep.x, k); gloom = lerpf(gloom, _deep.y, k); _among(); _expose()
func _among() -> void: env.fog_aerial_perspective = lerpf(0.5, 0.10, among); env.fog_sun_scatter = lerpf(0.07, 0.015, among); sun.light_volumetric_fog_energy = lerpf(0.62, 0.34, among)
## Your eyes open up a little under thick pines, and narrow out where the sun gets in
var _br := 1.0; var gloom := 0.0; var _over: Image; var _over_of := ""
func _expose() -> void: env.tonemap_exposure = lerpf(1.85, 1.72, smoothstep(0.1, 0.9, _br)) * lerpf(1.0, lerpf(0.80, 1.18, gloom), smoothstep(0.15, 0.85, _br)) * bright
func _how_deep(e: Vector2) -> Vector2:      # how far in the woods you are, and how thick they are overhead
	if _over_of != land.id: _over_of = land.id; _over = Land.picture("res://tex/canopy_%s.png" % land.id)
	var s := 0.0; var o := 0.0; var n := _over.get_width()
	for i in 12:
		var q := e + Vector2.from_angle(i * 2.4) * (4.0 + 4.0 * i); s += 1.0 - land.openness(q.x, q.y); var c := _over.get_pixel(clampi(int((q.x / land.half + 1.0) * 0.5 * n), 0, n - 1), clampi(int((q.y / land.half + 1.0) * 0.5 * n), 0, n - 1)); o += c.r + 0.8 * c.g
	return Vector2(smoothstep(0.35, 0.95, s / 12.0), smoothstep(0.17, 0.50, o / 12.0))
## Beyond the reach of real shadows the woods still stand in the sun's way. A small picture of the whole property, seen from above, holds how much of
## the sun gets down to each spot. It is only worked out again when you or the sun have moved a little, so it costs next to nothing
var shade_vp: SubViewport; var _shade_m := ShaderMaterial.new(); var _shade_from := 1e5; var _shade_eye := Vector2(1e9, 0); var _shade_sun := Vector3.ZERO; var _shade_cast := 0.0; var _woods := {}
func _soft_shade() -> void:
	if not _woods.has(land.id):
		var im := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBAH, Land.unpack("res://data/%s_s.bin" % land.id)); im.generate_mipmaps(); _woods = {land.id: ImageTexture.create_from_image(im)}
	if shade_vp == null:
		shade_vp = SubViewport.new(); shade_vp.disable_3d = true; shade_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE; var r := ColorRect.new(); r.material = _shade_m; r.set_anchors_preset(Control.PRESET_FULL_RECT); shade_vp.add_child(r); _shade_m.shader = load("res://shaders/shade.gdshader")
		shade_vp.size = Vector2i(1024, 1024); shade_vp.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(shade_vp); Kit.Body.shade_tex = shade_vp.get_texture(); for m in sm_all: _tell(m)
	for q in [["woods", _woods[land.id]], ["height", heights], ["land_size", land.half * 2.0], ["cell", land.cell]]: _shade_m.set_shader_parameter(q[0], q[1])
	_shade_eye = Vector2(1e9, 0); _shade_reach()
func _shade_now() -> void:
	if shade_vp == null: return
	var e := Vector2(_eye_at.x, _eye_at.z); var by: Vector3 = (sun if sun.visible else moon).global_transform.basis.z; var cast := (92.0 * lod * wide_ if sun.visible else 0.0)
	if e.distance_to(_shade_eye) < 3.0 and by.distance_to(_shade_sun) < 0.004 and absf(cast - _shade_cast) < 0.5: return
	_shade_eye = e; _shade_sun = by; _shade_cast = cast
	for q in [["eye", e], ["to_sun", by], ["cast", cast]]: _shade_m.set_shader_parameter(q[0], q[1])
	shade_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
func _shade_reach() -> void:
	_shade_from = sun.directional_shadow_max_distance if sun.visible else 0.5      # the moon casts no real shadows at all
	for m in sm_all: m.set_shader_parameter("shade_from", _shade_from)
	Kit.Body.sun_reach(_shade_from)
func ease_off(k: int) -> void:
	ease_ = k; if _vp == null: return
	var sc: float = [1.0, 0.92, 0.85, 0.77, 0.70, 0.62][k] * (0.8 if _q == 0 else 1.0); _vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR; _vp.scaling_3d_scale = sc; _vp.fsr_sharpness = 0.35
	_vp.msaa_3d = Viewport.MSAA_DISABLED if _q == 0 else Viewport.MSAA_2X          # 4x took 1 ms more on his laptop for next to nothing at 2560 wide
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][_q], true); _reach_of_sun(); env.ssr_enabled = env.ssr_enabled and k < 4
func quality(q: int, vp: Viewport) -> void:
	_q = q
	env.volumetric_fog_enabled = q >= 1; env.ssao_enabled = q >= 1
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q]); sun.shadow_blur = 1.1 if q == 2 else 1.6
	_vp = vp
	for c in carpets: c[0].visible_instance_count = int(c[1] * [0.35, 0.7, 1.0][q])
	_q = q; env.ssr_enabled = q >= 1 and land != null and not (land.info.water as Array).is_empty(); env.ssr_max_steps = [24, 40, 64][q]; ease_off(ease_)
	var want: float = [0.6, 0.82, 1.0][q]
	if want != lod:
		lod = want; sm_all = sm_all.filter(func(m): return not m in mats.values()); mats.clear(); keep_mats.clear(); wet_mats = wet_mats.filter(func(m): return m == ground_mat or m in carpet_mats); far_mat.set_shader_parameter("scale", lod)
		for k in live: (live[k] as Array).map(func(n): n.queue_free())
		live.clear(); _last = Vector2(1e9, 0); set_wet(_wet)
	for g in grass_nodes: (g as MultiMeshInstance3D).visibility_range_end = [45, 80, 120][q]
