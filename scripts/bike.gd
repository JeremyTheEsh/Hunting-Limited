extends Node3D
## Your e-bike: fat tyres, a quiet motor and a rack. It's parked beside you when you walk in, for getting round the cameras without wearing yourself out.
## Deer are used to things rolling by and mostly let it pass. What they don't like is when it stops and a person gets off. See rider and _rider in buck.gd
## Origin: the ground between the wheels. Forward is -z
const Stands := preload("res://scripts/stands.gd"); const Blinds := preload("res://scripts/blinds.gd"); const Bow_ := preload("res://scripts/bow.gd")
const WHEEL := 0.36; const AXLE := 0.60
const GRACE := 12.0                      # seconds you can sit still on it, to look at a camera, before it's no longer something rolling by
var g; var at := Vector2.ZERO; var way := 0.0; var on := false; var speed := 0.0; var still := 99.0; var ran := 0.0; var seen_cam = null; var front := Node3D.new(); var wheels := []; var stand_: Node3D; var hands: Node3D; var steer := 0.0; var roll := 0.0; var bump := 0.0; var _told := 0.0
func _paint(par: Node3D, mi: MeshInstance3D, mat: Material) -> void: mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; par.add_child(mi)
func _tubes(par: Node3D, mat: Material, l: Array) -> void:
	var p := []; for q: Array in l: var pts := PackedVector3Array(q.slice(1)); var r := PackedFloat32Array(); r.resize(pts.size()); r.fill(q[0]); p.append([pts, r, 12 if q[0] > 0.006 else 5])
	_paint(par, Bow_.mesh_of(p, Color.BLACK), mat)
func _flat(kind: String, c := Color.BLACK, rough := 0.8) -> Material:
	if kind != "": var m: ShaderMaterial = Stands.stuff(kind).duplicate(); m.set_shader_parameter("baked", 0.0); return m
	var s := StandardMaterial3D.new(); s.albedo_color = c; s.roughness = rough; return s
func _wheel(par: Node3D, where: Vector3, motor: bool) -> void:
	var w := Node3D.new(); w.position = where; par.add_child(w); wheels.append(w); var tyre := TorusMesh.new(); tyre.inner_radius = WHEEL - 0.100; tyre.outer_radius = WHEEL; tyre.rings = 48; tyre.ring_segments = 14; var mi := MeshInstance3D.new(); mi.mesh = tyre; mi.rotation.z = PI / 2; mi.scale.y = 1.05; _paint(w, mi, _flat("", Color(0.026, 0.025, 0.024), 0.92))
	var rim := CylinderMesh.new(); rim.top_radius = WHEEL - 0.088; rim.bottom_radius = WHEEL - 0.088; rim.height = 0.072; rim.radial_segments = 48; rim.cap_top = false; rim.cap_bottom = false; var ri := MeshInstance3D.new(); ri.mesh = rim; ri.rotation.z = PI / 2; var rm: StandardMaterial3D = _flat("", Color(0.030, 0.030, 0.031), 0.45); rm.cull_mode = BaseMaterial3D.CULL_DISABLED; _paint(w, ri, rm)
	var sp := []; var R := WHEEL - 0.09; var hub := 0.085 if motor else 0.030
	for i in 20: var a := TAU * i / 20.0; var b := a + (0.35 if i % 2 == 0 else -0.35); var sx := 0.030 if i % 4 < 2 else -0.030; sp.append([0.0018, Vector3(sx, sin(b) * hub, cos(b) * hub), Vector3(0, sin(a) * R, cos(a) * R)])
	_tubes(w, _flat("", Color(0.30, 0.30, 0.30), 0.4), sp); var knob := []      # the lugs on the tyre
	for i in 54: var a := TAU * i / 54.0; for x: float in [-0.030, 0.0, 0.030]: var c := Vector3(x, sin(a + absf(x)) * (WHEEL - absf(x) * 0.28), cos(a + absf(x)) * (WHEEL - absf(x) * 0.28)); knob.append([0.0075, c - Vector3(0.010, 0, 0), c + Vector3(0.010, 0, 0)])
	_tubes(w, _flat("", Color(0.020, 0.020, 0.019), 0.95), knob)
	var h := CylinderMesh.new(); h.top_radius = hub; h.bottom_radius = hub; h.height = 0.085 if motor else 0.07; var hi := MeshInstance3D.new(); hi.mesh = h; hi.rotation.z = PI / 2; _paint(w, hi, _flat("black"))
func setup(main) -> void:
	g = main; var body := Blinds.stuff("panel"); var dark := _flat("black"); var rub := _flat("rubber"); var head := Vector3(0, 0.98, -0.34); var low := Vector3(0, 0.76, -0.42); var bb := Vector3(0, 0.34, 0.08); var seat := Vector3(0, 0.80, 0.27); var ax := Vector3(0, WHEEL, AXLE)
	_tubes(self, body, [[0.034, low, bb], [0.020, head, low], [0.021, head + Vector3(0, -0.05, 0), seat + Vector3(0, -0.10, -0.03)], [0.019, bb, seat]] + _pairs(0.011, bb + Vector3(0, 0, 0.03), ax, 0.075) + _pairs(0.009, seat + Vector3(0, -0.08, -0.02), ax, 0.075))
	Blinds._boxes(self, "trim", [[low.lerp(bb, 0.16) + Vector3(0, 0.030, 0.022), low.lerp(bb, 0.84) + Vector3(0, 0.030, 0.022), 0.066]])      # the battery
	_tubes(self, dark, [[0.014, seat, seat + Vector3(0, 0.12, 0.035)], [0.006, Vector3(-0.07, 0.80, 0.42), Vector3(-0.07, 0.80, 0.86), Vector3(0.07, 0.80, 0.86), Vector3(0.07, 0.80, 0.42), Vector3(-0.07, 0.80, 0.42)], [0.006, Vector3(0, 0.80, 0.42), Vector3(0, 0.80, 0.86)], [0.006, Vector3(-0.09, WHEEL, AXLE), Vector3(-0.07, 0.80, 0.68)], [0.006, Vector3(0.09, WHEEL, AXLE), Vector3(0.07, 0.80, 0.68)], [0.009, bb - Vector3(0.10, 0, 0), bb + Vector3(0.10, 0, 0)], [0.008, bb + Vector3(0.10, 0, 0), bb + Vector3(0.11, -0.13, 0.10)], [0.008, bb - Vector3(0.10, 0, 0), bb + Vector3(-0.11, 0.13, -0.10)], [0.011, bb + Vector3(0.11, -0.13, 0.10), bb + Vector3(0.20, -0.13, 0.10)], [0.011, bb + Vector3(-0.11, 0.13, -0.10), bb + Vector3(-0.20, 0.13, -0.10)]])
	var ring := TorusMesh.new(); ring.inner_radius = 0.070; ring.outer_radius = 0.082; var rg := MeshInstance3D.new(); rg.mesh = ring; rg.position = bb + Vector3(0.062, 0, 0); rg.rotation.z = PI / 2; _paint(self, rg, dark); _tubes(self, dark, [[0.004, bb + Vector3(0.062, 0.076, 0), ax + Vector3(0.062, 0.032, 0)], [0.004, bb + Vector3(0.062, -0.076, 0), ax + Vector3(0.062, -0.032, 0)]])
	var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; for q: Array in [[Vector3(0, 0.935, 0.335), Vector3(0.21, 0.07, 0.19)], [Vector3(0, 0.940, 0.20), Vector3(0.075, 0.05, 0.26)]]: var s := MeshInstance3D.new(); s.mesh = sm; s.position = q[0]; s.scale = q[1]; _paint(self, s, rub)
	var bag := BoxMesh.new(); bag.size = Vector3(0.20, 0.15, 0.30); var bi := MeshInstance3D.new(); bi.mesh = bag; bi.position = Vector3(0, 0.885, 0.66); _paint(self, bi, Blinds.stuff("camo"))
	stand_ = Node3D.new(); add_child(stand_); _tubes(stand_, dark, [[0.008, bb + Vector3(-0.05, -0.02, 0.10), Vector3(-0.27, 0.02, 0.22)]])
	_wheel(self, ax, true); front.position = head; add_child(front); var o := -head; var fx := Vector3(0, WHEEL, -AXLE)      # everything that turns with the bars
	_tubes(front, dark, _pairs(0.017, low + o + Vector3(0, -0.02, -0.01), fx + o, 0.072) + [[0.017, low + o + Vector3(-0.08, -0.01, -0.01), low + o + Vector3(0.08, -0.01, -0.01)], [0.016, Vector3.ZERO, Vector3(0, 0.10, 0.02), Vector3(0, 0.145, -0.035)], [0.0125, Vector3(-0.36, 0.205, 0.115), Vector3(-0.20, 0.200, 0.055), Vector3(-0.07, 0.150, -0.035), Vector3(0.07, 0.150, -0.035), Vector3(0.20, 0.200, 0.055), Vector3(0.36, 0.205, 0.115)], [0.0035, Vector3(-0.22, 0.20, 0.03), Vector3(-0.31, 0.195, 0.015)], [0.0035, Vector3(0.22, 0.20, 0.03), Vector3(0.31, 0.195, 0.015)], [0.0026, Vector3(-0.21, 0.20, 0.03), Vector3(-0.13, 0.15, -0.14), Vector3(-0.02, 0.0, -0.10)], [0.0026, Vector3(0.21, 0.20, 0.03), Vector3(0.12, 0.14, -0.15), Vector3(0.02, 0.0, -0.10)]])
	_tubes(front, rub, [[0.0165, Vector3(-0.365, 0.2055, 0.117), Vector3(-0.245, 0.2015, 0.072)], [0.0165, Vector3(0.365, 0.2055, 0.117), Vector3(0.245, 0.2015, 0.072)]]); Blinds._boxes(front, "trim", [[Vector3(0, 0.178, -0.030), Vector3(0.075, 0.016, 0.055)], [Vector3(0, 0.085, -0.075), Vector3(0.06, 0.05, 0.05)]])
	_wheel(front, fx + o, false); hands = Node3D.new(); front.add_child(hands)
	for k: float in [-1.0, 1.0]:
		var m := Node3D.new(); m.scale.x = -k; hands.add_child(m); var n := Node3D.new(); m.add_child(n); n.position = Vector3(-0.305, 0.2035, 0.094); n.basis = Basis(Vector3.UP, 0.80) * Basis(Vector3.BACK, -0.12) * Basis(Vector3.BACK, -PI / 2)      # the hand that holds the bow, laid over on its side
		for q in [["glove", "glove"], ["sleeve", "camo"]]: n.add_child(Bow_.prop(q[0], Bow_.stuff(q[1])))
	park()
static func _pairs(r: float, a: Vector3, b: Vector3, w: float) -> Array: return [[r, a + Vector3(w * 0.8, 0, 0), b + Vector3(w, 0, 0)], [r, a - Vector3(w * 0.8, 0, 0), b - Vector3(w, 0, 0)]]

# ------------------------------------------------------------------ where it is
## Beside where you start, out of the trees
func park() -> void:
	on = false; speed = 0.0; still = 99.0; steer = 0.0; roll = 0.0; seen_cam = null; var st: Array = g.land.info.start; var s := Vector2(st[0], st[1]); way = float(st[2]) + 0.25; var best := s
	for q: Vector2 in [Vector2(1.5, -0.6), Vector2(-1.5, -0.6), Vector2(1.9, 1.2), Vector2(-1.9, 1.2), Vector2(0, 2.4), Vector2(3.0, 0), Vector2(-3.0, 0)]:
		best = s + q.rotated(-float(st[2])); if g.land.room(best, 0.95) and g.land.clutter(best, 0.7) == 0 and g.land.depth(best.x, best.y) < 0.05 and not _fenced(s, best): break
	at = best; show_it()
func _fenced(a: Vector2, b: Vector2) -> bool: return g.land.info.fence and (signf(a.x - g.fence(a.y)) != signf(b.x - g.fence(b.y)) or absf(b.x - g.fence(b.y)) < 0.9)
func show_it() -> void:
	var f := Vector2(-sin(way), -cos(way)); var a := at + f * AXLE; var b := at - f * AXLE; var ha: float = g.land.height(a.x, a.y); var hb: float = g.land.height(b.x, b.y)
	position = Vector3(at.x, (ha + hb) / 2.0 - 0.012, at.y); basis = Basis(Vector3.UP, way) * Basis(Vector3.RIGHT, atan2(ha - hb, AXLE * 2.0)) * Basis(Vector3.BACK, roll if on else 0.13); front.rotation = Vector3(0, steer if on else 0.45, 0); stand_.visible = not on; hands.visible = on
func near(feet: Vector2) -> bool: return feet.distance_to(at) < 1.35
func eye() -> Vector3: var e := to_global(Vector3(0, 1.56, 0.20)); return e + Vector3(0, 0.010 * sin(bump * 2.3) * clampf(speed / 4.0, 0, 1) + 0.006 * sin(bump * 5.1) * clampf(speed / 4.0, 0, 1), 0)
## While this is true you're only something rolling by
func rolling() -> bool: return on and still < GRACE
func get_on() -> void: on = true; speed = 0.0; still = 0.0; ran = 0.0; g.yaw = way; g.pit = -0.12; g.feet = at; seen_cam = null; show_it()
## Down on whichever side has room, or null
func side():
	for q: Vector2 in [Vector2(-0.8, 0.1), Vector2(0.8, 0.1), Vector2(-0.8, 0.9), Vector2(0.8, 0.9), Vector2(0, 1.5)]:
		var p: Vector2 = at + q.rotated(-way); if g.land.room(p, 0.32) and g.land.depth(p.x, p.y) < 0.6 and not _fenced(at, p): return p
	return null
func get_off() -> void: var p = side(); on = false; speed = 0.0; g.feet = p if p != null else at; show_it()

## Forward and back work the throttle and the brake. It goes where you look, and left and right turn you
func ride(mv: Vector2, slow: bool, fast: bool, dt: float) -> float:
	var land: Land = g.land; var f := Vector2(-sin(way), -cos(way)); g.yaw -= mv.x * dt * 1.1; var br := maxf(land.briars(at.x, at.y), land.tight(at.x, at.y)); var deep := land.depth(at.x, at.y)
	var top := (2.2 if slow else 6.4 if fast else 4.4) * lerpf(1.0, 0.16, clampf(br * 1.2, 0, 1)) * lerpf(1.0, 0.4, clampf(deep / 0.25, 0, 1)) * clampf(1.0 - maxf(0.0, land.slope(at.x, at.y).dot(f)) * 1.2, 0.5, 1.0)
	var want := top if mv.y > 0.0 else (-0.7 if mv.y < 0.0 and speed < 0.15 else 0.0); var hard := 1.9 if want > speed and mv.y > 0.0 else 4.5 if mv.y < 0.0 else 2.6 if speed > top else 1.1
	speed = move_toward(speed, want, hard * dt); var off := angle_difference(way, g.yaw); var rate := clampf(off * 2.2, -1.5, 1.5) * clampf(absf(speed) / 1.6, 0.0, 1.0); way = wrapf(way + rate * dt, -PI, PI)
	steer = lerpf(steer, clampf(off * 0.55, -0.55, 0.55) * clampf(1.3 - speed * 0.16, 0.25, 1.0), 1.0 - exp(-dt * 7.0)); roll = lerpf(roll, clampf(rate * speed * 0.055, -0.22, 0.22), 1.0 - exp(-dt * 5.0)); f = Vector2(-sin(way), -cos(way)); var was := at; at = (at + f * speed * dt).clamp(-Vector2(land.walk, land.walk), Vector2(land.walk, land.walk)); _told -= dt
	if land.depth(at.x, at.y) > 0.30 and land.depth(at.x, at.y) > deep: at = was; speed = 0.0; _say("Too deep to ride through.")
	if _fenced(was, at): at = was; speed = 0.0; _say("It won't go over a fence. You'll have to walk from here.")
	for tr: Vector3 in land.in_the_way(at, 1.2) + [Vector3(-0.74, 0.0, 0.26)]:      # trunks, blinds and the old stand tree
		for end: float in [0.45, -0.45]: var p := at + f * end; var q := p - Vector2(tr.x, tr.y); if q.length() < tr.z + 0.34: at += q.normalized() * (tr.z + 0.34 - q.length()); speed *= exp(-dt * 9.0 * maxf(0.0, -q.normalized().dot(f) * signf(speed)))
	var gone := was.distance_to(at); bump += gone; for w in wheels: w.rotation.x -= gone * signf(speed) / WHEEL
	if absf(speed) > 0.5: ran += gone
	elif still > 2.0: ran = 0.0
	still = 0.0 if absf(speed) > 0.5 and ran > 4.0 else still + dt          # creeping a yard every few seconds isn't riding by
	if seen_cam != null and at.distance_to(Vector2(seen_cam.x, seen_cam.z)) > 5.0: seen_cam = null
	g.feet = at; show_it(); return clampf(absf(speed) / 6.0, 0.0, 1.0) * 0.25
func _say(s: String) -> void: if _told <= 0.0: _told = 12.0; g.tell(s)
