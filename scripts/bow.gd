class_name Bow
extends Node3D
## The bow in your hands and the arrow physics.
const V0 := 85.34                 # 280 fps
const DRAG := 0.0019              # 280 fps is down to about 255 at 60 yards
const G := 18.5                   # more drop than the real 9.81, so the pins can sit further apart on a screen that shows the world smaller than life. The pins are worked out from the flight, so they always hit where they say
const NOCK_BELOW_EYE := 0.10
const PINS := [20, 30, 40, 50, 60]
const PIN_COL := [Color(0.35, 1, 0.35), Color(1, 0.85, 0.2), Color(1, 0.35, 0.25), Color(0.4, 0.75, 1), Color(1, 0.55, 0.95)]
var spare: Array = []; var left := 3      # arrows in the quiver
var pull := 0.0                   # 0 rest .. 1 full draw
var nocked := true
var hung := false                 # hanging on the hook, not in your hand
var low := 0.0                    # 1 = below your view, on its way up or down
var float_px := Vector2.ZERO      # the bow drifting off your line of sight, radians
var str_top := MeshInstance3D.new(); var str_bot := MeshInstance3D.new(); var arrow := Node3D.new(); var hand := MeshInstance3D.new()
var launch := 0.0                 # upward angle so the 40 yard pin sits at centre
var pin_ang := []                 # each pin's angle below(-)/above(+) centre
const TOP := Vector3(0.0, 0.40, 0.099); const BOT := Vector3(0.0, -0.40, 0.099)

static func fly(p: Vector3, v: Vector3, dt: float) -> Array:
	var a := -v * v.length() * DRAG + Vector3(0, -G * (1.0 + 0.5 * pow(maxf(0.0, 1.0 - v.length() / V0) * 10.0, 2.0) * float(v.length() > V0 * 0.6)), 0)      # falls off faster as it slows, so the last gap is the widest
	return [p + v * dt + a * dt * dt * 0.5, v + a * dt]

static func height_at(ang: float, d: float) -> float:
	var p := Vector3(0, -NOCK_BELOW_EYE, 0); var v := Vector3(cos(ang) * V0, sin(ang) * V0, 0)
	while p.x < d:
		var r := fly(p, v, 0.002); 
		if r[0].x >= d: return lerpf(p.y, r[0].y, (d - p.x) / (r[0].x - p.x))
		p = r[0]; v = r[1]
	return p.y

func sight_in() -> void:
	var lo := 0.0; var hi := 0.1
	for i in 30:
		var m := (lo + hi) / 2
		if height_at(m, 40 * Land.YD) < 0: lo = m
		else: hi = m
	launch = (lo + hi) / 2; pin_ang.clear()
	for y in PINS: pin_ang.append(atan(height_at(launch, y * Land.YD) / (y * Land.YD)))

static func tube(st: SurfaceTool, pts: PackedVector3Array, r: PackedFloat32Array, n := 8, flat := 1.0) -> void:
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]).normalized(); var s := d.cross(Vector3(1, 0.02, 0.01)).normalized(); var t := d.cross(s)
		for k in n:
			var q := []
			for e in [[i, k], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var a: float = TAU * e[1] / n; var o: Vector3 = s * cos(a) * flat + t * sin(a); q.append([pts[e[0]] + o * r[e[0]], o.normalized()])
			for m in [0, 2, 1, 1, 2, 3]: st.set_normal(q[m][1]); st.add_vertex(q[m][0])

static func mesh_of(paths: Array, col: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in paths: tube(st, PackedVector3Array(p[0]), PackedFloat32Array(p[1]), p[2] if p.size() > 2 else 8, p[3] if p.size() > 3 else 1.0)
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = glow
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi

static func thin(c: Color, r: float) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://shaders/thin.gdshader"); m.set_shader_parameter("col", c); m.set_shader_parameter("radius", r); return m

## The reflector in every nock, one paint for all of them: main tells it when your headlamp is on
static var _spark: ShaderMaterial
static func spark() -> ShaderMaterial:
	if _spark == null: _spark = ShaderMaterial.new(); _spark.shader = load("res://shaders/spark.gdshader")
	return _spark
## held: in your hands or the quiver, so it's shaded the way you are. glow: daylight in the nock while it flies, so you can follow it
static func make_arrow(glow := 1.6, held := false) -> Node3D:
	var n := Node3D.new()                     # nock at origin, points along -Z
	n.add_child(mesh_of([[[Vector3(0, 0, -.012), Vector3(0, 0, -0.72)], [0.003, 0.003], 7]], Color(0.05, 0.05, 0.05), 0.5))
	n.add_child(mesh_of([[[Vector3(0, 0, -0.72), Vector3(0, 0, -0.735), Vector3(0, 0, -0.77)], [0.003, 0.013, 0.0005], 3]], Color(0.6, 0.6, 0.62), 0.3, 0.8))
	# the wrap the vanes are glued to, the nock, and the reflector set in the end of it
	n.add_child(mesh_of([[[Vector3(0, 0, -.022), Vector3(0, 0, -.118)], [0.0033, 0.0033], 7]], Color(0.50, 0.47, 0.38), 0.6))
	var nk := mesh_of([[[Vector3(0, 0, 0.004), Vector3(0, 0, -0.008), Vector3(0, 0, -0.022)], [0.0036, 0.0040, 0.0034], 8]], Color(1, 0.25, 0.12), 0.5, 0, glow); nk.name = "nock"; n.add_child(nk)
	var sp := SphereMesh.new(); sp.radius = 0.0042; sp.height = 0.0060; sp.radial_segments = 10; sp.rings = 5; var rf := MeshInstance3D.new(); rf.mesh = sp; rf.material_override = spark(); rf.position = Vector3(0, 0, 0.0055); rf.rotation.x = PI / 2; rf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rf.custom_aabb = AABB(Vector3(-.3, -.3, -.3), Vector3(.6, .6, .6)); n.add_child(rf)
	for i in 3:
		var a := TAU * i / 3 + PI / 2; var o := Vector3(cos(a), sin(a), 0); var tw := o.cross(Vector3.BACK) * 0.0016      # set at a slight turn, which spins it
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var e := [[-.031, .0], [-.033, .0125], [-.040, .0165], [-.054, .0145], [-.072, .0095], [-.092, .0025], [-.095, .0]]
		for k in e.size() - 1:
			var p := []; for q in [[k, 0], [k, 1], [k + 1, 1], [k + 1, 0]]: var z: float = e[q[0]][0]; p.append(o * (.0032 + (float(e[q[0]][1]) if q[1] else 0.0)) + tw * (z + .063) / .032 + Vector3(0, 0, z))
			for v in [0, 1, 2, 0, 2, 3]: st.set_normal(o.rotated(Vector3.BACK, PI / 2)); st.add_vertex(p[v])
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var kind := "vane_a" if i == 0 else "vane_b"
		if held: mi.material_override = stuff(kind)
		else: var m := ShaderMaterial.new(); m.shader = load("res://shaders/vane.gdshader"); m.set_shader_parameter("col", VANE[kind]); mi.material_override = m
		n.add_child(mi)
	return n
const VANE := {"vane_a": Color(0.88, 0.86, 0.22), "vane_b": Color(0.90, 0.34, 0.10)}
## Once it's stuck it stops catching your eye like a flying one does
static func landed(n: Node3D, day: float) -> void: var m: StandardMaterial3D = (n.get_node("nock") as MeshInstance3D).material_override; m.emission_energy_multiplier = 0.35 * day

static var _pj := {}; static var _pb: PackedByteArray; static var _mats := {}
static func prop(name: String, mat: Material) -> MeshInstance3D:
	if _pj.is_empty(): _pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json")); _pb = FileAccess.get_file_as_bytes("res://data/props.bin")
	var e: Dictionary = _pj[name]; var nv := int(e.nv); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _pb.slice(e.v, e.v + nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = _pb.slice(e.n, e.n + nv * 12).to_vector3_array(); a[Mesh.ARRAY_INDEX] = _pb.slice(e.i, e.i + int(e.ni) * 4).to_int32_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi
static func stuff(kind: String) -> Material:
	if _mats.has(kind): return _mats[kind]
	var r: Material
	if kind in ["camo", "limb", "glove", "tube", "riser", "hood"]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/cloth.gdshader"); r = m
		match kind:
			"limb": m.set_shader_parameter("scale", 40.0); m.set_shader_parameter("weave", 0.0); m.set_shader_parameter("rough", 0.40); m.set_shader_parameter("spec", 0.45)
			"riser", "hood": for q in [["a", Color(0.150, 0.142, 0.108)], ["b", Color(0.082, 0.082, 0.062)], ["c", Color(0.235, 0.212, 0.160)], ["d", Color(0.045, 0.042, 0.036)]]: m.set_shader_parameter(q[0], q[1])
		if kind in ["riser", "hood"]: m.set_shader_parameter("scale", 34.0); m.set_shader_parameter("weave", 0.0); m.set_shader_parameter("rough", 0.44 if kind == "riser" else 0.80); m.set_shader_parameter("spec", 0.55 if kind == "riser" else 0.12)
		match kind:
			"glove": m.set_shader_parameter("pattern", 0.0); m.set_shader_parameter("a", Color(0.125, 0.128, 0.115)); m.set_shader_parameter("weave", 1500.0)
			"camo": m.set_shader_parameter("scale", 17.0)
	else:
		var m := StandardMaterial3D.new(); r = m
		var q: Array = {"rubber": [Color(.04, .04, .04), .9, 0.0], "steel": [Color(.105, .105, .108), .50, .75], "carbon": [Color(.030, .030, .032), .52, .1], "foam": [Color(.020, .020, .021), .98, 0.0], "vane_a": [VANE.vane_a, .7, 0.0], "vane_b": [VANE.vane_b, .7, 0.0], "case": [Color(.085, .095, .07), .62, 0.0], "bottle": [Color(.72, .71, .66), .5, 0.0], "ring": [Color(.05, .05, .05), .5, .3]}[kind]
		m.albedo_color = q[0]; m.roughness = q[1]; m.metallic = q[2]
	_mats[kind] = r; if r is StandardMaterial3D: r.set_meta("full", r.albedo_color)
	return r
## Things in your hands sit in the same shade you do
const Gear := preload("res://scripts/gear.gd")
static var _sh := 1.0
static func shade(k: float) -> void:
	if absf(k - _sh) < 0.01: return
	_sh = k
	for m in _mats.values() + Gear.held.values():
		if m is ShaderMaterial: m.set_shader_parameter("shade", k)
		elif not m.has_meta("full"): continue
		else: m.albedo_color = Color(m.get_meta("full") * k, 1.0)
var rest := 0.0; var _still := 0.0      # nobody holds a bow up for half an hour

var _hc := Vector3.ZERO; var housing: Node3D; var cable := MeshInstance3D.new()
func _ready() -> void:
	sight_in()
	for q in [["riser", "riser"], ["grip", "rubber"], ["limbs", "limb"], ["cams", "steel"], ["sight", "riser"], ["fittings", "carbon"], ["qhood", "hood"], ["qfoam", "foam"], ["qrods", "carbon"], ["qgrip", "rubber"], ["qmount", "steel"]]: add_child(prop(q[0], stuff(q[1])))
	housing = prop("housing", stuff("ring")); add_child(housing); var hb := AABB(); for q in housing.get_children(): if q is MeshInstance3D and q.mesh: hb = q.get_aabb() if hb.size == Vector3.ZERO else hb.merge(q.get_aabb())
	if housing is MeshInstance3D and (housing as MeshInstance3D).mesh: hb = (housing as MeshInstance3D).get_aabb()
	_hc = hb.get_center()
	var cb := mesh_of([[[Vector3(.013, .395, .035), Vector3(.016, 0, .022), Vector3(.013, -.395, .035)], [.0011, .0011, .0011], 4], [[Vector3(-.006, .395, .030), Vector3(.010, 0, .018), Vector3(-.006, -.395, .030)], [.0011, .0011, .0011], 4]], Color(.03, .03, .03)); cb.material_override = thin(Color(.03, .03, .03), .0011); add_child(cb)
	for m in [str_top, str_bot]: m.material_override = thin(Color(0.03, 0.03, 0.03), 0.0011); m.cast_shadow = 0; add_child(m)
	hand = prop("glove", stuff("glove")); hand.add_child(prop("sleeve", stuff("camo")))
	add_child(hand)
	arrow = make_arrow(0.0, true); add_child(arrow)
	for i in 3:                       # three in the quiver, heads up in the foam
		var a := make_arrow(0.0, true); a.position = Vector3(.106, -.514, -.034 + (i - 1) * .037); a.basis = Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.BACK, [0.3, 1.5, 0.9][i]); add_child(a); spare.append(a)

func _process(_dt: float) -> void:
	var nk := Vector3(0, 0.0, 0.099 + 0.46 * pull)
	for q in [[str_top, TOP], [str_bot, BOT]]:
		var a: Vector3 = q[1] + Vector3(0, -signf(q[1].y) * 0.03 * pull, -0.004 * pull)
		var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES); var ax := (nk - a).normalized(); var sx := ax.cross(Vector3.RIGHT).normalized(); var sy := ax.cross(sx)
		for i in 4:
			var n0 := sx * cos(TAU * i / 4) + sy * sin(TAU * i / 4); var n1 := sx * cos(TAU * (i + 1) / 4) + sy * sin(TAU * (i + 1) / 4)
			for v in [[a, n0], [a, n1], [nk, n1], [a, n0], [nk, n1], [nk, n0]]: im.surface_set_normal(v[1]); im.surface_add_vertex(v[0] + v[1] * 0.0011)
		im.surface_end(); (q[0] as MeshInstance3D).mesh = im
	str_top.visible = pull < 0.93; str_bot.visible = pull < 0.93
	var hk := lerpf(1.0, 1.9, smoothstep(0.35, 0.90, pull)) if not hung and nocked else 1.0; housing.scale = Vector3.ONE * hk; housing.position = _hc * (1.0 - hk)      # it swells to meet the drawn one
	housing.visible = pull < 0.90 or not nocked       # at full draw the sight is drawn exactly, pins and all
	arrow.visible = nocked; arrow.position = nk; for i in 3: spare[i].visible = i < left
	if hung: return
	# at rest the bow hangs low and left; at full draw it comes up into the line of sight
	_still = _still + _dt if pull <= 0.0 else 0.0; rest = move_toward(rest, 1.0 if _still > 5.0 else 0.0, _dt * (0.35 if _still > 5.0 else 3.0)); var rs := smoothstep(0.0, 1.0, rest)
	var e := pull * pull * (3 - 2 * pull)
	position = Vector3(-0.20, -0.36, -0.56).lerp(Vector3(0.0, -0.085, -0.68), e)
	position += Vector3(-0.045, -0.105, 0.02) * rs * (1.0 - e); position += Vector3(-0.12, -0.55, 0.10) * low + Vector3(float_px.x, float_px.y, 0) * 0.68 * e
	rotation = Vector3(0.10, 0.25, 0.55).lerp(Vector3.ZERO, e) + Vector3(-0.5, 0, 0) * low + Vector3(-0.16, 0.04, 0.20) * rs * (1.0 - e)
