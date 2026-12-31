class_name BuckBody
extends Node3D
## Skeleton, walking, and what an arrow meets on the way through.
signal hoof(pos: Vector3, hard: float)
var land: Land
var skel := Skeleton3D.new()
var rest := {}                 # bone name -> rest pivot (model space)
var id := {}
var phase := 0.0
var foot_down := [true, true, true, true]
var neck := [0.25, 0.1, -0.3]  # pitch of lower neck, upper neck, head
var look := 0.0                # head yaw relative to body
var chew := 0.0; var nib := 0.5   # how high he reaches when nibbling, 0 low .. 1 high
var hind := false
var ear := [0.0, 0.0]; var ear_t := 0.0
var tail := 0.0; var flick := 0.0
var pitch := 0.0
var clock := 0.0
var mv := 0.0
var rng := RandomNumberGenerator.new()
const LEGS := [["fl", 0.25], ["fr", 0.75], ["hl", 0.0], ["hr", 0.5]]
const RUN_PH := [0.50, 0.60, 0.0, 0.08]
const SPREAD := [0.185, -0.085, -0.100, 0.060]
const STANCES := [[0.035, -0.055, -0.115, 0.055], [0.0, 0.05, 0.075, -0.125], [-0.045, 0.045, -0.02, 0.03], [0.095, -0.035, -0.07, -0.02], [-0.02, 0.075, -0.15, 0.02]]; var stood := 0; var lean_on := 1.0      # nobody stands with all four feet square
const TROT_PH := [0.5, 0.0, 0.0, 0.5]
var bow_ := 0.0; var planted := true
var gait := 0.0                 # 0 walking, 1 trotting, 2 bounding, and every step between
# torso outline: [forward, centre height, half height, half width]
const LOFT := [[-0.689, 0.802, 0.01, 0.01], [-0.669, 0.802, 0.096, 0.077], [-0.644, 0.8, 0.119, 0.107], [-0.584, 0.801, 0.16, 0.14], [-0.504, 0.805, 0.183, 0.166], [-0.404, 0.802, 0.205, 0.178], [-0.308, 0.788, 0.213, 0.172], [-0.202, 0.774, 0.217, 0.165], [-0.095, 0.759, 0.217, 0.172], [0.011, 0.757, 0.213, 0.172], [0.12, 0.754, 0.217, 0.18], [0.21, 0.756, 0.219, 0.178], [0.29, 0.758, 0.213, 0.168], [0.36, 0.76, 0.195, 0.14], [0.42, 0.765, 0.145, 0.095], [0.465, 0.77, 0.01, 0.01]]
const Kin := preload("res://scripts/kin.gd"); const Hide := preload("res://scripts/hide.gd"); const Horns := preload("res://scripts/horns.gd")

static var horn: ShaderMaterial; static var ground_canopy: Texture2D; static var ground_size := 512.0
static func _tell(m: ShaderMaterial) -> void: m.set_shader_parameter("canopy", ground_canopy); m.set_shader_parameter("land_size", ground_size)
## Light from the whole sky, so a deer in a tree's shadow goes dim instead of black
static var _fill := Color(0.2, 0.2, 0.2)
static var _all: Array = []      # every hide and antler material there is
static func _each(q: ShaderMaterial) -> Array:
	var o := []
	while q: o.append(q); q = q.next_pass
	return o
static func sky_light(c: Color) -> void:
	if absf(c.r - _fill.r) + absf(c.b - _fill.b) < 0.004: return
	_fill = c; for m in _all: m.set_shader_parameter("fill", Vector3(c.r, c.g, c.b))
## Which woods they are standing in, so their coats darken under the same trees everything else does
static func in_woods(l: Land, _plain = null) -> void:
	ground_canopy = load("res://tex/canopy_%s.png" % l.id); ground_size = l.half * 2.0; _all = _all.filter(func(m): return m != null)
	for m in _all: _tell(m)
	for h in _horned: if h.get_ref(): _tell(h.get_ref())
	_horned = _horned.filter(func(h): return h.get_ref() != null)
static var _horned: Array = []
## The two skins, plain and with the soft outer coat, for grown deer and for fawns
static var _skins := {}
static func skin_of(kind: String, hairy: bool) -> ShaderMaterial:
	var k := kind + str(hairy); if _skins.has(k): return _skins[k]
	var first := ShaderMaterial.new(); first.shader = load("res://shaders/hide.gdshader"); var last := first
	if hairy: for i in 7: var m := ShaderMaterial.new(); m.shader = load("res://shaders/hide_fur.gdshader"); m.set_shader_parameter("lay", (i + 1.0) / 7.0); last.next_pass = m; last = m
	for m in _each(first): m.set_shader_parameter("notch", Hide.body("buck3").notch)
	for m in _each(first): m.set_shader_parameter("photo", load("res://tex/coat.png")); m.set_shader_parameter("hair", load("res://tex/coat_hair.png")); m.set_shader_parameter("bumps", load("res://tex/coat_n.png")); m.set_shader_parameter("fill", Vector3(_fill.r, _fill.g, _fill.b)); _tell(m); _all.append(m)
	_skins[k] = first; return first
var under: Array[Decal] = []
static var _sm_t: GradientTexture2D
static func _smudge() -> GradientTexture2D:
	if _sm_t == null: var g_ := Gradient.new(); g_.offsets = PackedFloat32Array([0.0, 0.35, 1.0]); g_.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0)]); _sm_t = GradientTexture2D.new(); _sm_t.gradient = g_; _sm_t.fill = GradientTexture2D.FILL_RADIAL; _sm_t.fill_from = Vector2(0.5, 0.5); _sm_t.fill_to = Vector2(1.0, 0.5); _sm_t.width = 64; _sm_t.height = 64
	return _sm_t
func _shade_feet() -> void:
	for k in 4: var nm: String = LEGS[k][0]; var p: Vector3 = skel.transform * (skel.get_bone_global_pose(id[nm + "c"]) * (Vector3(0, -0.07, -0.03))); under[k].position = Vector3(p.x, p.y + 0.05, p.z); under[k].modulate.a = 0.62 * clampf(1.0 - maxf(0.0, to_global(p).y - land.height(to_global(p).x, to_global(p).z) - 0.04) / 0.16, 0.0, 1.0)
	var c: Vector3 = skel.transform * (skel.get_bone_global_pose(id.chest).origin + Vector3(0, 0, 0.15)); under[4].position = Vector3(c.x, 0.1, c.z)
var hide: MeshInstance3D; var far: MeshInstance3D; var kind := "buck3"; var kin := {}; var tall := 1.0
var sc := 1.0; var jolt := 0.0; var lie := 0.0
var horns: MeshInstance3D
## q: {look, age, doe, young, button}. young is this year's fawn. rut 0..1 and the day of the season shape a buck
func setup(l: Land, q: Dictionary, rut := 0.5, day := 10) -> void:
	land = l; kin = q; stood = absi(int(float(q.look.s) * 1000.0)) % STANCES.size(); var look: Dictionary = q.look; var age := int(q.get("age", 3)); var doe := bool(q.get("doe", false)); var young := bool(q.get("young", false)); var button := bool(q.get("button", false))
	sc = Kin.size(look, age, doe, young, button); kind = "fawn3" if young else "buck3"; tall = sc; var made := Hide.body(kind)
	add_child(skel); var skin := Skin.new()
	for i in made.bones.size():
		var e: Array = made.bones[i]; var p := Vector3(e[2][0], e[2][1], e[2][2])
		skel.add_bone(e[0]); rest[e[0]] = p; id[e[0]] = i
		var par := int(e[1])
		if par >= 0: skel.set_bone_parent(i, par)
		var off: Vector3 = p - (rest[made.bones[par][0]] if par >= 0 else Vector3.ZERO)
		skel.set_bone_rest(i, Transform3D(Basis(), off)); skel.set_bone_pose_position(i, off)
		skin.add_bind(i, Transform3D(Basis(), -p))
	hide = MeshInstance3D.new(); hide.mesh = made.mesh; hide.skin = skin; hide.layers = 2; hide.extra_cull_margin = 1.0; hide.material_override = skin_of(kind, false); skel.add_child(hide); hide.skeleton = NodePath("..")
	var mix := Kin.shape(look, age, doe, young, button, rut, day); for n in made.morphs: hide.set("blend_shapes/" + n, float(mix.get(n, 0.0)))
	var c := Kin.coat(look, age, doe, young, rut); for i in 4: hide.set_instance_shader_parameter("coat_" + "abcd"[i], c[i])
	hide.set_instance_shader_parameter("torn", float(look.get("ear", 0)))
	# a second, plain body: it is what you see past a few yards, and up close it does nothing but cast the shadow, so the hairs never have to
	far = hide.duplicate(); far.skin = skin; skel.add_child(far); far.skeleton = NodePath(".."); far.lod_bias = 0.6; for i in 4: far.set_instance_shader_parameter("coat_" + "abcd"[i], c[i])
	far.set_instance_shader_parameter("torn", float(look.get("ear", 0))); for n in made.morphs: far.set("blend_shapes/" + n, float(mix.get(n, 0.0)))
	hide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hide.visible = false; hide.material_override = skin_of(kind, true)
	for k in 5:          # the dark where he meets the ground: one under each foot, a wide faint one under the belly
		var dc := Decal.new(); dc.texture_albedo = _smudge(); dc.size = Vector3(0.34, 0.5, 0.40) if k < 4 else Vector3(1.0, 0.9, 1.7); dc.albedo_mix = 1.0; dc.modulate = Color(0, 0, 0, 0.62 if k < 4 else 0.42); dc.cull_mask = 1; dc.upper_fade = 0.6; dc.lower_fade = 0.6; dc.distance_fade_enabled = true; dc.distance_fade_begin = 45.0; dc.distance_fade_length = 15.0; add_child(dc); under.append(dc)
	skel.scale = Vector3.ONE * sc
	if not doe and not young and look.has("horn"):
		var r := Kin.rack(look, age); var at := BoneAttachment3D.new(); at.bone_name = "head"; skel.add_child(at); horns = MeshInstance3D.new(); horns.layers = 2; var m := ShaderMaterial.new(); m.shader = load("res://shaders/horn2.gdshader"); var tn := Vector3(r.tone[0], r.tone[1], r.tone[2]); m.set_shader_parameter("tone", tn.lerp(Vector3.ONE * (tn.x * 0.4 + tn.y * 0.45 + tn.z * 0.15), 0.30) * 0.60); m.set_shader_parameter("dark", float(r.dark)); _tell(m); _horned.append(weakref(m))
		horns.mesh = Horns.mesh(r, made.foot / sc * sc); horns.position = -(rest.head as Vector3); horns.material_override = m; at.add_child(horns); horns.visibility_range_end = 26.0
		var hf := MeshInstance3D.new(); hf.mesh = Horns.far(r, made.foot); hf.position = horns.position; hf.material_override = m; hf.layers = 2; hf.visibility_range_begin = 26.0; at.add_child(hf)

func _rx(bone: String, ang: float, yaw := 0.0) -> void:
	skel.set_bone_pose_rotation(id[bone], Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, ang))

## s: speed, head: "up" "walk" "down" "graze", duck: metres dropped, flag: tail up, dead 0..1
func pose(dt: float, pos: Vector3, yaw: float, s: float, head: String, look_to: float, duck: float, flag: bool, dead: float) -> void:
	clock += dt
	var fw := Vector3(-sin(yaw), 0, -cos(yaw))
	jolt = maxf(0, jolt - dt * 2.6)
	var hf := land.height(pos.x + fw.x * 0.3, pos.z + fw.z * 0.3); var hb := land.height(pos.x - fw.x * 0.5, pos.z - fw.z * 0.5)
	var gy := lerpf(hf, hb, 0.4)
	var run := smoothstep(2.6, 5.0, s)
	global_position = Vector3(pos.x, gy, pos.z); rotation = Vector3(0, yaw, 0)
	if mv > 0.9: stood = rng.randi() % STANCES.size()      # stops a different way each time
	mv = move_toward(mv, clampf(s / 0.35, 0, 1), dt * 4.0)
	var trot := smoothstep(1.7, 2.6, s); gait = move_toward(gait, trot + run, dt * 2.6)
	var stride := lerpf(lerpf(lerpf(0.55, 1.15, clampf(s / 1.2, 0, 1)), 2.1, trot), 4.6, run)
	phase = fmod(phase + s / stride * dt, 1.0)
	var arc := maxf(0, sin((phase - 0.18) * TAU)) * 0.42 * run
	var want := atan2(hf - hb, 0.8) + run * 0.20 * sin((phase + 0.02) * TAU) - 0.07 * bow_ - duck * 0.06 + 0.55 * sin(jolt * PI)      # a hard kick when he's hit
	pitch = lerpf(pitch, want, 1.0 - exp(-dt * 14.0))
	bow_ = lerpf(bow_, 1.0 if head == "graze" else (0.45 if head in ["down", "trail"] else 0.0), 1.0 - exp(-dt * 2.6))      # head to the ground: the neck stretches, the shoulder blades ride up, the front feet spread
	var bob := -0.018 * mv + 0.012 * sin(phase * 2 * TAU) * mv * (1 - run)
	var drop := maxf(duck, 0.0) + lie * 0.50
	# death: over on his side
	skel.rotation = Vector3(0, 0, dead * 1.45); skel.position = Vector3(dead * 0.62, dead * 0.10, 0) * sc
	var py: float = rest.pelvis.y + arc + bob - drop - dead * 0.1
	var pp := Vector3(0, py, rest.pelvis.z)
	skel.set_bone_pose_position(id.pelvis, pp); _rx("pelvis", pitch)
	var sway := 0.02 * sin(phase * TAU) * mv * (1 - run)
	skel.set_bone_pose_rotation(id.chest, Quaternion(Vector3.UP, sway))
	var duty := lerpf(lerpf(0.64, 0.46, trot), 0.30, run)
	for k in 4:
		var nm: String = LEGS[k][0]; var front := k < 2
		var o1: float = LEGS[k][1]; var o2: float = TROT_PH[k]; var o3: float = RUN_PH[k]; var from_ := o1 if gait < 1.0 else o2; var to_ := o2 if gait < 1.0 else o3
		var ph := fposmod(phase + from_ + (fposmod(to_ - from_ + 0.5, 1.0) - 0.5) * smoothstep(0.0, 1.0, gait if gait < 1.0 else gait - 1.0), 1.0)
		var reach := stride * duty * 0.5 * lerpf(1.0, 0.72, run)
		var ff := 0.0; var up := 0.0; var fold := 0.0; var down := ph < duty
		if down: ff = lerpf(reach, -reach, ph / duty)
		else:
			var u := (ph - duty) / (1 - duty); ff = lerpf(-reach, reach, u * u * (3 - 2 * u)); up = sin(u * PI) * lerpf(lerpf(0.075, 0.13, trot), 0.22, run); fold = sin(u * PI) * lerpf(lerpf(0.50, 0.85, trot), 1.25, run) * (1.0 if front else 0.6)
		if down and not foot_down[k] and mv > 0.4 and dead < 0.1:
			var wp := to_global(Vector3(rest[nm + "a"].x, 0, rest[nm + "c"].z - ff) * sc); wp.y = land.height(wp.x, wp.z); hind = not front; hoof.emit(wp, run)
		foot_down[k] = down
		ff *= mv; up *= mv; fold *= mv
		if dead > 0: ff = lerpf(ff, 0.22 if front else -0.15, dead); fold = lerpf(fold, 0.5, dead); up = lerpf(up, 0.12, dead)
		var home: float = -rest[nm + "c"].z + (0.0 if front else 0.035)
		var foot_f := home + ff + float(lerpf(STANCES[stood][k], SPREAD[k], bow_)) * lean_on * (1.0 - mv) * (1.0 - dead) * (1.0 - lie)
		if lie > 0: foot_f += (-0.13 if front else 0.36) * lie; up += 0.035 * lie
		var w := to_global(Vector3(rest[nm + "a"].x, 0, -foot_f) * sc)
		var foot_y := (land.height(w.x, w.z) - gy) / sc * (1 - dead) + up + arc * 0.75
		planted = down or mv < 0.05; _leg(nm, front, pp, foot_f, foot_y, fold)
	# neck and head
	var t: Array
	match head:
		"up": t = [-0.13, -0.05, 0.12]
		"walk": t = [-0.30, -0.12, 0.30]
		"nibble": t = [lerpf(-0.95, 0.05, nib), lerpf(-0.30, 0.05, nib), lerpf(0.75, 0.15, nib)]
		"down": t = [-0.85, -0.30, 0.50]
		"trail": t = [-0.74, -0.24, 0.92]                 # neck stretched out low behind a doe
		_: t = [-1.84, -0.42, 1.34]
	if run > 0.5 and head != "trail": t = [-0.45, -0.1, 0.42]
	var rate := 1.0 - exp(-dt * (9.0 if head == "up" else 2.6))
	for k in 3: neck[k] = lerpf(neck[k], t[k], rate)
	var st_ := 1.0 + (0.50 if kind == "fawn3" else 0.36) * bow_; skel.set_bone_pose_position(id.neck1, (rest.neck1 - rest.chest) + Vector3(0, -0.050, -0.035) * bow_); skel.set_bone_pose_position(id.neck2, (rest.neck2 - rest.neck1) * st_); skel.set_bone_pose_position(id.head, (rest.head - rest.neck2) * st_)
	var nod := 0.045 * sin(phase * 2 * TAU + 0.6) * mv * (1 - run)
	if head == "nibble": nod += 0.035 * sin(clock * 6.1) * (0.5 + 0.5 * sin(clock * 0.9)) + 0.06 * sin(clock * 0.43)
	if head == "graze": nod += 0.05 * sin(clock * 5.3) * (0.5 + 0.5 * sin(clock * 0.7))
	look = lerpf(look, clampf(look_to, -2.2, 2.2), 1.0 - exp(-dt * 6.0))
	_rx("neck1", neck[0] + nod - pitch * 0.7, look * 0.35); _rx("neck2", neck[1], look * 0.25); _rx("head", neck[2] - nod * 0.6, look * 0.40)
	ear_t -= dt
	if ear_t < 0: ear_t = rng.randf_range(0.3, 2.2); ear = [rng.randf_range(-0.9, 0.5), rng.randf_range(-0.5, 0.9)] if head != "up" else [rng.randf_range(-0.1, 0.35), rng.randf_range(-0.35, 0.1)]
	for q in [["earL", ear[0]], ["earR", ear[1]]]:
		var b: int = id[q[0]]; skel.set_bone_pose_rotation(b, skel.get_bone_pose_rotation(b).slerp(Quaternion(Vector3.UP, q[1]) * Quaternion(Vector3.BACK, (0.0 if horns == null else 0.20) * (1.0 if q[0] == "earL" else -1.0)), 1.0 - exp(-dt * 12)))
	if not flag and rng.randf() < dt * 0.35: flick = 0.45
	flick = maxf(0, flick - dt)
	tail = lerpf(tail, 2.5 if flag else 0.0, 1.0 - exp(-dt * 9))
	skel.set_bone_pose_scale(id.tail, Vector3(1.0 + 0.24 * tail, 1.0 + 0.08 * tail, 1.0))      # flagged, the hairs stand out and it is twice as wide
	skel.set_bone_pose_rotation(id.tail, Quaternion(Vector3.UP, (0.5 * sin(clock * 26) if flick > 0 else 0.0) + (0.3 * sin(clock * 9) if flag else 0.0)) * Quaternion(Vector3.RIGHT, -tail))
	_shade_feet()

func _leg(nm: String, front: bool, pp: Vector3, ff: float, fy: float, fold: float) -> void:
	var a: Vector3 = rest[nm + "a"]; var b: Vector3 = rest[nm + "b"]; var c: Vector3 = rest[nm + "c"]
	var off := a - (rest.pelvis as Vector3); var cp := cos(pitch); var sp := sin(pitch)
	if front: var up_ := 0.030 * bow_; off.y += up_; skel.set_bone_pose_position(id[nm + "a"], a - (rest.pelvis as Vector3) - (rest.chest - rest.pelvis if skel.get_bone_parent(id[nm + "a"]) == id.chest else Vector3.ZERO) + Vector3(0, up_, 0))
	var hy := pp.y + off.y * cp - off.z * sp; var hf := -(pp.z + off.y * sp + off.z * cp)
	var l1 := Vector2(b.y - a.y, b.z - a.z).length(); var l2 := Vector2(c.y - b.y, c.z - b.z).length(); var l3 := c.y
	var r0 := 0.0 if front else 0.08
	var lean := atan2(ff - hf, hy - fy) * (0.95 if front else 0.42) + r0 * 0.5 - fold
	var sink := maxf(0.0, a.y - (hy - fy) - 0.03)          # crouching: the lower leg tips over, knees forward and hocks back, so the joints share the bend
	if sink > 0.0 and lie <= 0.0: lean += acos(1.0 - minf((0.36 if front else 0.24) * sink / l3, 0.95)) * (-1.0 if front else 1.0)
	if lie > 0.0: lean = lerpf(lean, -1.46 if front else 1.42, smoothstep(0.0, 0.8, lie))          # bedded: shins folded flat under the chest, hocks tucked along the belly
	var th := 0.0; var D := 0.0; var ta := 0.0; var most := 1.75 if lie > 0.0 else 1.28
	for turn in 9:          # a running deer's stifle never rides up past his back: the shank tips over instead
		var dy := fy + l3 * cos(lean) - hy; var df := ff - l3 * sin(lean) - hf; D = clampf(sqrt(dy * dy + df * df), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
		th = atan2(df, -dy); var al := acos(clampf((l1 * l1 + D * D - l2 * l2) / (2 * l1 * D), -1, 1)); ta = th - al if front else th + al
		if front or ta < most: break
		lean += 0.10
	var ey := hy - l1 * cos(ta); var ef := hf + l1 * sin(ta)
	var kk := Vector2(hf + sin(th) * D, hy - cos(th) * D)
	var tb := atan2(kk.x - ef, -(kk.y - ey))
	var ra := ta - atan2(-(b.z - a.z), -(b.y - a.y)); var rb := tb - atan2(-(c.z - b.z), -(c.y - b.y)); var rc := lean - r0
	_rx(nm + "a", ra - pitch); _rx(nm + "b", rb - ra); _rx(nm + "c", rc - rb); _rx(nm + "d", (-rc * 0.92 if planted else 0.35 * fold))

## Places measured on the grown deer, moved to where they are on a fawn, and back
func young_at(p: Vector3) -> Vector3: return p if kind != "fawn3" else Vector3(p.x * 0.86, 0.80 + (p.y - 0.80) * (0.94 if p.y > 0.80 else 0.84), p.z * 0.80)
func grown_at(p: Vector3) -> Vector3: return p if kind != "fawn3" else Vector3(p.x / 0.86, 0.80 + (p.y - 0.80) / (0.94 if p.y > 0.80 else 0.84), p.z / 0.80)
func head_at(p: Vector3) -> Vector3: return p if kind != "fawn3" else Vector3(p.x, 1.088 + (p.y - 1.150) * 0.88, -0.455 + (p.z + 0.603) * 0.73)
func nose() -> Vector3: return skel.global_transform * (skel.get_bone_global_pose(id.head) * (head_at(Vector3(0, 1.030, -0.900)) - (rest.head as Vector3)))
func eyes() -> Vector3: return skel.global_transform * (skel.get_bone_global_pose(id.head) * (head_at(Vector3(0, 1.128, -0.706)) - (rest.head as Vector3)))
func heart() -> Vector3: return skel.global_transform * (skel.get_bone_global_pose(id.pelvis) * (young_at(Vector3(0, 0.70, -0.15)) - (rest.pelvis as Vector3)))

func _in_torso(p: Vector3) -> bool:
	var f := -p.z
	if f <= -0.689 or f >= 0.465: return false
	for i in range(1, LOFT.size()):
		if f <= LOFT[i][0]:
			var u: float = (f - LOFT[i - 1][0]) / (LOFT[i][0] - LOFT[i - 1][0])
			var cy := lerpf(LOFT[i - 1][1], LOFT[i][1], u); var ry := lerpf(LOFT[i - 1][2], LOFT[i][2], u); var rx := lerpf(LOFT[i - 1][3], LOFT[i][3], u)
			return pow(p.x / rx, 2) + pow((p.y - cy) / ry, 2) < 1.0
	return false

static func _ell(p: Vector3, c: Vector3, r: Vector3) -> bool: return ((p - c) / r).length_squared() < 1.0

## Follow the arrow through the body. Returns {} for a miss, else {where, pos, organs}
func strike(a: Vector3, b: Vector3) -> Dictionary:
	if Geometry3D.get_closest_point_to_segment(global_position + Vector3(0, 0.8, 0), a, b).distance_to(global_position + Vector3(0, 0.8, 0)) > 1.6: return {}
	var inv := skel.global_transform.affine_inverse(); var ti := (skel.get_bone_global_pose(id.pelvis)).affine_inverse()
	var d := (b - a).normalized(); var ext := b + d * 0.7   # keep going once inside
	var L := a.distance_to(ext); var n := int(L / 0.008) + 1
	var caps := []
	for q in [["neck1", young_at(Vector3(0, .855, -.350)), rest.neck2 - Vector3(0, .012, .006), .110, "neck"], ["neck2", rest.neck2 - Vector3(0, .012, .006), head_at(Vector3(0, 1.120, -.575)), .082, "neck"], ["head", head_at(Vector3(0, 1.135, -.630)), head_at(Vector3(0, 1.055, -.860)), .058, "head"]]:
		var g := skel.get_bone_global_pose(id[q[0]]); caps.append([g * (q[1] - rest[q[0]]), g * (q[2] - rest[q[0]]), q[3], q[4]])
	for nm in ["fl", "fr", "hl", "hr"]:
		var ga := skel.get_bone_global_pose(id[nm + "a"]).origin; var gb := skel.get_bone_global_pose(id[nm + "b"]).origin; var gc := skel.get_bone_global_pose(id[nm + "c"]); var foot := gc * Vector3(0, -(rest[nm + "c"] as Vector3).y, 0)
		caps.append([ga, gb, 0.05 if nm[0] == "f" else 0.09, "leg" if nm[0] == "f" else "ham"]); caps.append([gb, gc.origin, 0.035, "leg"]); caps.append([gc.origin, foot, 0.022, "leg"])
	var first := {}; var org := {}
	for i in n:
		var t := float(i) / n; var w := a.lerp(ext, t); var p := inv * w; var where := ""
		var r: Vector3 = grown_at(ti * p + (rest.pelvis as Vector3))
		if _in_torso(r):
			where = "body"
			var f := -r.z
			for s in [-1.0, 1.0]:
				if _ell(r, Vector3(s * 0.062, 0.750, -0.115), Vector3(0.062, 0.140, 0.175)): org["lungR" if s > 0 else "lungL"] = true
				if Geometry3D.get_closest_point_to_segment(r, Vector3(s * .105, .82, -.268), Vector3(s * .105, .60, -.205)).distance_to(r) < .032: org["shoulder"] = org.get("shoulder", 0) + 1; if first.is_empty(): first["bone"] = true
			if _ell(r, Vector3(-0.01, 0.640, -0.175), Vector3(.055, .075, .080)): org["heart"] = true
			if _ell(r, Vector3(0.02, 0.72, 0.075), Vector3(.12, .12, .062)): org["liver"] = true
			if f < -0.12 and f > -0.40 and r.y < 0.86: org["gut"] = true
			if absf(r.x) < 0.034 and absf(r.y - 0.893) < 0.036 and f > -0.50: org["spine"] = true
			if f <= -0.41: org["ham"] = true
		else:
			for c in caps:
				var off := Geometry3D.get_closest_point_to_segment(p, c[0], c[1]).distance_to(p)
				if off < c[2]:
					where = c[3]; org[c[3]] = true
					if where == "neck" and off < 0.036: org["spine"] = true      # the spine runs on up the neck
					elif where == "head" and p.distance_to((c[0] as Vector3).lerp(c[1], 0.30)) < 0.052: org["spine"] = true      # the brain: the same thing happens
					break
		if where != "" and not first.has("pos"):
			if t * L > a.distance_to(b): return {}
			first["pos"] = w; first["where"] = where
	if not first.has("pos"): return {}
	first["organs"] = org
	return first

## Close enough to make out his coat? Then dress him in it. Farther off the plain skin looks the same and costs less.
static var _plain: StandardMaterial3D
func dress(near: bool, hairy := true) -> void:
	near = near and hairy; if _plain == null: _plain = StandardMaterial3D.new()
	if hide.visible == near: return
	hide.visible = near; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if near else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; far.material_override = _plain if near else skin_of(kind, false); far.lod_bias = 0.25 if near else 0.8
