extends Node3D
## The whitetail. The game says where he goes and what he does; everything you see of him is worked out here.
## setup() makes him, pose() moves him once a frame, drive() asks his legs how fast he is really going, dress() puts his hair on up close
## and strike() says what an arrow meets. He faces -Z.
signal hoof(pos: Vector3, hard: float)            # a foot came down: 0 a walking step .. 1 a bound. hind says which end of him
const Move := preload("res://deer/move.gd"); const Hide := preload("res://deer/hide.gd"); const Breed := preload("res://deer/breed.gd"); const Fit := preload("res://deer/fit.gd"); const Kin := preload("res://deer/kin.gd"); const Horns := preload("res://deer/horns.gd"); const Antler := preload("res://deer/antler.gd")
const SKIN_SHADER := preload("res://deer/skin.gdshader"); const TORN_SHADER := preload("res://deer/skin_torn.gdshader"); const HAIR_SHADER := preload("res://deer/hair.gdshader"); const HORN_SHADER := preload("res://deer/horn.gdshader")

# ------------------------------------------------------------------ the light they all stand in, set by the game
static var ground_canopy: Texture2D; static var ground_size := 512.0; static var shade_from := 1e5
static var shade_tex: Texture2D:                   # where the sun gets through the trees, for deer too far out for real shadows
	set(x):
		shade_tex = x; if x != null: for m in _live(): m.set_shader_parameter("shade_map", x)
static var _fill := Color(0.2, 0.2, 0.2); static var _all: Array = []      # every deer's materials, held weakly
static func _live() -> Array:
	var o := []; var keep := []
	for w: WeakRef in _all: var m = w.get_ref(); if m != null: o.append(m); keep.append(w)
	_all = keep; return o
static func _tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("canopy", ground_canopy); m.set_shader_parameter("land_size", ground_size); m.set_shader_parameter("shade_from", shade_from); m.set_shader_parameter("fill", Vector3(_fill.r, _fill.g, _fill.b))
	if shade_tex != null: m.set_shader_parameter("shade_map", shade_tex)
## Which woods they are standing in, so their coats darken under the same trees everything else does
static func in_woods(l, _plain = null) -> void:
	ground_canopy = load("res://tex/canopy_%s.png" % l.id); ground_size = l.half * 2.0; for m in _live(): _tell(m)
## Light from the whole sky, so a deer in a tree's shadow goes dim instead of black
static func sky_light(c: Color) -> void:
	if absf(c.r - _fill.r) + absf(c.b - _fill.b) < 0.004: return
	_fill = c; for m in _live(): m.set_shader_parameter("fill", Vector3(c.r, c.g, c.b))
## How far out the sun's own shadows reach; past that the shade map says where the light gets through
static func sun_reach(d: float) -> void: shade_from = d; for m in _live(): m.set_shader_parameter("shade_from", d)

# ------------------------------------------------------------------ this one
var land; var kin := {}; var kind := ""; var sc := 1.0; var tall := 1.0; var rng := RandomNumberGenerator.new()
var look := 0.0                                   # which way his face really points from his body, radians, left is +. The game decides what he can see by it
var nib := 0.5                                    # how high he reaches when nibbling, 0 low .. 1 high
var jolt := 0.0                                   # an arrow just hit him, 1 .. 0
var lie := 0.0                                    # wants to be bedded down. He takes his own time over it
var hurt := false                                 # hit in the paunch: he hunches up and clamps his tail down
var hind := false                                 # the foot that just came down was a hind one
var phase: float:
	get: return mover.phase if mover != null else _phase
	set(x): _phase = x; if mover != null: mover.phase = x
var _phase := 0.0
var mover: Move.Mover; var deer := {}; var body_fit := {}
var frame := Node3D.new(); var hide: MeshInstance3D; var far: MeshInstance3D; var horns: MeshInstance3D; var hair: Array[MultiMeshInstance3D] = []; var head_at := Node3D.new(); var under: Array[Decal] = []
var skin_mat: ShaderMaterial; var hair_mat: ShaderMaterial; var horn_mat: ShaderMaterial; var rows := PackedVector4Array(); var _flesh: Array[Transform3D] = []; var _furry := 0.0; var _sway := Vector3.ZERO

## q: {look, age, doe, young, button}. young is this year's fawn. rut and the day of the season are kept for the old body's sake
func setup(l, q: Dictionary, _rut := 0.5, _day := 10) -> void:
	Hide.ready_(); land = l; kin = q; var age := int(q.get("age", 3)); var doe := bool(q.get("doe", false)); var young := bool(q.get("young", false)); var button := bool(q.get("button", false)); kind = "fawn" if young or button else ("doe" if doe else "buck")
	deer = Kin.deer(q.look, age, doe, young, button); var B: Dictionary = deer.build; sc = B.s; tall = sc; body_fit = Fit.fit(Hide.joints, B, Hide.meta); mover = Move.Mover.new(body_fit.joints, body_fit.lips, body_fit.low); mover.land = l; mover.sc = sc; mover.seed = 1 + rng.randi() % 2147483645; mover.odd = float(int(deer.seed) % 7); mover.phase = _phase
	for i in Move.BONES: var M: Basis = body_fit.flesh[i]; _flesh.append(Transform3D(M, -(M * Hide.joints[i])))
	rows.resize(Move.BONES * 3); add_child(frame); frame.transform = Transform3D(Basis(Vector3.UP, PI) * sc, Vector3(0, 0, Move.PIV * sc))
	skin_mat = _material(TORN_SHADER if int(deer.get("torn", 0)) > 0 else SKIN_SHADER, []); _describe(skin_mat); skin_mat.set_shader_parameter("eye_at", body_fit.eye)
	hide = MeshInstance3D.new(); hide.mesh = Hide.mesh; hide.material_override = skin_mat; hide.layers = 2; hide.custom_aabb = AABB(Vector3(-1.3, -0.4, -1.6), Vector3(2.6, 2.6, 3.2)); frame.add_child(hide); far = hide; frame.add_child(head_at)
	if not doe and not young and not button and age > 0:
		var r: Dictionary = Kin.rack(q.look, age); var foot: Vector3 = body_fit.ped - (body_fit.joints as PackedVector3Array)[Move.HEAD]; horn_mat = _material(HORN_SHADER, []); mover.points = Antler.points(r, foot, 1.0 / sc)
		horns = MeshInstance3D.new(); horns.mesh = Antler.mesh(r, foot, 1.0 / sc); var hf := MeshInstance3D.new(); hf.mesh = Antler.mesh(r, foot, 1.0 / sc, false); horns.visibility_range_end = 22.0; hf.visibility_range_begin = 22.0
		for h in [horns, hf]: h.layers = 2; h.material_override = horn_mat; head_at.add_child(h)
	_grow_hair()
	for k in 5:          # the dark where he meets the ground: one under each foot, a wide faint one under the belly
		var dc := Decal.new(); dc.texture_albedo = _smudge(); dc.size = Vector3(0.34, 0.5, 0.40) * sc if k < 4 else Vector3(1.0, 0.9, 1.7) * sc; dc.albedo_mix = 1.0; dc.modulate = Color(0, 0, 0, 0.62 if k < 4 else 0.42); dc.cull_mask = 1; dc.upper_fade = 0.6; dc.lower_fade = 0.6; dc.distance_fade_enabled = true; dc.distance_fade_begin = 45.0; dc.distance_fade_length = 15.0; add_child(dc); under.append(dc)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and mover != null: mover.let_go()      # taken away for good, or the game is closing. move.gd says why

func _material(s: Shader, maps: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = s; for k in maps: m.set_shader_parameter(k, Hide.maps[k])
	_tell(m); _all.append(weakref(m)); return m
# whose body and coat the shader is to give him
func _describe(m: ShaderMaterial) -> void:
	var B: Dictionary = deer.build; var L: Dictionary = deer.look; m.set_shader_parameter("bend", Hide.bend); m.set_shader_parameter("build_a", Vector4(B.slim, B.stump, B.dome, 1.0 - B.nose)); m.set_shader_parameter("build_b", Vector4(B.eye - 1.0, B.belly, B.sway, B.tuck))
	var k: float = (1.0 if L.red > 0 else .45) * .7; m.set_shader_parameter("look_a", Vector4((1 + .045 * L.red * k) * L.light, (1 - .006 * L.red * k) * L.light, (1 - .060 * L.red * k) * L.light, L.brow)); var P: PackedVector4Array = deer.get("patches", PackedVector4Array()); m.set_shader_parameter("look_b", Vector4(L.grey, L.musk, float(deer.get("torn", 0)), 1.0 if not P.is_empty() else 0.0))
	if not P.is_empty(): P = P.duplicate(); P.resize(46); m.set_shader_parameter("patches", P)

## Everything he is told, once a frame. s: speed, head: one of up peer walk nibble graze down trail, look_to: where to look (radians from
## straight ahead, left is +), duck: metres dropped at the shot, flag: tail up, dead: 0 .. 1
func pose(dt: float, pos: Vector3, yaw: float, s: float, head: String, look_to: float, duck: float, flag: bool, dead: float) -> void:
	var m := mover; var q := sqrt(sc); if _since > 0.3: m.fresh = true      # back in sight: set him down where he is now
	_since = 0.0; m.lie = lie; m.nib = nib; m.hurt = hurt; if jolt > m.jolt + 0.02: m.jolt = jolt
	m.go(dt / q, pos.x / sc, pos.z / sc, yaw + PI, s / q, Move.WORDS.get(head, Move.UP), look_to, duck / sc, flag, dead); jolt = m.jolt; look = m.look
	global_position = Vector3(pos.x, m.base * sc, pos.z); rotation = Vector3(0, yaw, 0); _show(dt)
	if not m.hits.is_empty():
		for h in m.hits: hind = h.x > 1.5; var x := h.y * sc; var z := h.z * sc; hoof.emit(Vector3(x, land.height(x, z), z), h.w)
		m.hits.clear()

## Hand the bones to the graphics card
func _show(dt: float) -> void:
	var m := mover; var R := rows
	for i in Move.BONES:
		var t := m.G[i] * _flesh[i]; var b := t.basis; var o := t.origin; R[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, o.x); R[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, o.y); R[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, o.z)
	skin_mat.set_shader_parameter("bones", R); skin_mat.set_shader_parameter("lid", m.lid); skin_mat.set_shader_parameter("breath", m.breath_amp); skin_mat.set_shader_parameter("flare", m.flare); head_at.transform = m.G[Move.HEAD]
	if _furry > 0.0:
		_sway = _sway.lerp(Vector3(0, m.run.vy if m.run != null else 0.0, m.v), minf(1, dt * 6)); _comb()
	_shade_feet()

## and the hair with them
func _comb() -> void: hair_mat.set_shader_parameter("bones", rows); hair_mat.set_shader_parameter("breath", mover.breath_amp); hair_mat.set_shader_parameter("flare", mover.flare); hair_mat.set_shader_parameter("motion", _sway * .16)

static var _sm_t: GradientTexture2D
static func _smudge() -> GradientTexture2D:
	if _sm_t == null: var g_ := Gradient.new(); g_.offsets = PackedFloat32Array([0.0, 0.35, 1.0]); g_.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0)]); _sm_t = GradientTexture2D.new(); _sm_t.gradient = g_; _sm_t.fill = GradientTexture2D.FILL_RADIAL; _sm_t.fill_from = Vector2(0.5, 0.5); _sm_t.fill_to = Vector2(1.0, 0.5); _sm_t.width = 64; _sm_t.height = 64
	return _sm_t
func _shade_feet() -> void:
	var m := mover; var T := frame.transform
	for k in 4: var p := T * (m.G[Move.HOFF_L + [0, 6, 11, 16][k]] * Vector3(0, -0.03, 0.02)); under[k].position = Vector3(p.x, p.y + 0.05, p.z); under[k].modulate.a = 0.62 * clampf(1.0 - maxf(0.0, p.y - 0.03 * sc - m.gl(m.legs[k].p3.x, m.legs[k].p3.z) * sc) / 0.16, 0.0, 1.0)
	var c := T * ((m.G[Move.CHEST].origin + m.G[Move.PELVIS].origin) / 2.0); under[4].position = Vector3(c.x, 0.1, c.z); under[4].modulate.a = lerpf(0.42, 0.75, maxf(m.bed, clampf(m.f_t, 0, 1) if m.fell else 0.0))

func nose() -> Vector3: return frame.global_transform * (mover.G[Move.HEAD] * mover.lips)
func eyes() -> Vector3: return frame.global_transform * (mover.G[Move.HEAD] * Vector3(0, 0.030, 0.118))
func heart() -> Vector3: return frame.global_transform * (mover.G[Move.CHEST] * Vector3(0, -0.175, 0.080))

## His legs have the last word on how fast he really goes. speed and yaw: what he is doing now; want and to: the speed and heading the game would
## like; quick: how fast he may turn. Gives back the speed and heading for this frame. Move him by those, then call pose()
func drive(dt: float, speed: float, yaw: float, want: float, to: float, quick := 1.7) -> Vector2:
	_since += dt
	if _since > 0.3 or mover == null or mover.fresh:      # nobody has posed him lately: too far off to be seen, so there are no legs to ask
		return Vector2(move_toward(speed, want, dt * (14.0 if want > 4.7 else (8.0 if want > 2.2 or speed > 2.2 else 1.6))), rotate_toward(yaw, to, dt * quick))
	var q := sqrt(sc); var r := mover.drive(dt / q, speed / q, yaw + PI, want / q, to + PI, quick * q); return Vector2(r.x * q, wrapf(r.y - PI, -PI, PI))
var _since := 0.0
## Folding his legs under him or getting them back: he can't walk yet
func busy() -> bool: return mover.busy()
## Stamp a forefoot
func stamp(quick := true) -> void: mover.stamp(quick)
## Told to "peer" he looks a thing over in his own way, never twice the same. This asks for one piece of it now: tall (stock still, staring),
## dip, bob, weave (side to side), reach (neck out, trying the air), away (a quick look behind), feign (makes as if to feed), tilt, paw (one foot up)
func act(piece: String) -> void: mover.neck.ask(piece)

## Close enough to make out his coat? Then he is given hairs, as many as it takes at that distance
func dress(near: bool, hairy := true) -> void: _near = near and hairy
var _near := false
var _shown := 0      # pictures drawn since he was made. For the first few he wears a single tuft, so the hair shader is ready before anyone is close enough to need it
func _process(dt: float) -> void:
	if is_visible_in_tree(): _pick()
	if _shown < 6:
		_shown += 1; if _shown == 6 and not _near: for h in hair: h.visible = false
	if _near or _furry > 0.0: _coat(dt)
# how much of him one dot of the picture covers, in metres
func _dot(real: bool) -> float:
	var view := get_viewport(); var cam := view.get_camera_3d() if view != null else null; if cam == null: return 0.004
	var tall_ := view.get_visible_rect().size.y; if real and view is Window: tall_ = maxf(tall_, (view as Window).size.y)
	return 2.0 * tan(deg_to_rad(cam.fov) / 2.0) * maxf(cam.global_position.distance_to(global_position + Vector3(0, 0.7 * sc, 0)) - 0.6, 0.15) / maxf(1.0, tall_)
var level := 0; var fixed := -1      # which version of his skin he wears; fixed keeps him in one, for a camera that isn't the player's
static var whole := false            # for testing: always the full skin, however far off
## The lightest skin that looks no different from here. It has to be a good deal better or worse before he changes, so he never flips back and forth
func _pick() -> void:
	if hide == null: return
	var want := 0
	if fixed >= 0: want = fixed
	elif not whole:
		var px := _dot(true) / sc; for i in range(1, Hide.levels.size()): if Hide.rough_by[i] < px * (0.9 if i <= level else 0.6): want = i
	if want != level: level = want; hide.mesh = Hide.levels[level]
func _coat(dt: float) -> void:
	if skin_mat == null: return
	var px := _dot(false)
	var full := maxf(1.0 - smoothstep(0.0095, 0.0165, px), 0.02) if _near else 0.0; var was := _furry
	# the hairs come and go over half a second, unless he is suddenly right in front of the camera or out of sight
	var now := full if (_near and (px < 0.0055 or _shown < 6)) or not is_visible_in_tree() else move_toward(was, full, dt * 2.5)
	if now <= 0.0:
		if was > 0.0: _furry = 0.0; skin_mat.set_shader_parameter("furry", 0.0); for h in hair: h.visible = false
		return
	if was <= 0.0 or absf(now - was) > 0.01 or now == full and now != was: _furry = now; skin_mat.set_shader_parameter("furry", now); hair_mat.set_shader_parameter("grown", smoothstep(0.0, 0.7, now))
	if was <= 0.0: _comb()
	var n := clampi(ceili(Hide.LONG / Hide.TUFT * clampf(0.0011 / px, 0.035, 1.0)), 64, Hide.LONG / Hide.TUFT)
	for h in hair: h.visible = true; if absi(h.multimesh.visible_instance_count - n) > n / 24: h.multimesh.visible_instance_count = n
func _grow_hair() -> void:
	hair_mat = _material(HAIR_SHADER, ["t_pos", "t_nd", "t_nd2", "t_col", "t_par", "t_doe", "t_bone", "t_wgt", "t_hair", "t_tri", "t_extra"]); _describe(hair_mat); hair_mat.set_shader_parameter("hair_long", deer.look.len); hair_mat.set_shader_parameter("wide", pow(sc, -0.3))
	for k in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Hide.tuft_long if k == 0 else Hide.tuft_short; mm.instance_count = Hide.LONG / Hide.TUFT; mm.buffer = Hide.plain_rows(); mm.visible_instance_count = 1; var h := MultiMeshInstance3D.new(); h.multimesh = mm; h.material_override = hair_mat; h.layers = 2; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; h.custom_aabb = hide.custom_aabb; h.set_instance_shader_parameter("long_", 1.0 - k); frame.add_child(h); hair.append(h)

# ------------------------------------------------------------------ what an arrow meets
# Where things lie inside him, in the sculpture's own measure, each carried by a bone so it moves as he does: [bone, middle, half size]
const LUNGS := [[Move.CHEST, Vector3(0.060, 0.738, -0.095), Vector3(0.060, 0.135, 0.172), "lungL"], [Move.CHEST, Vector3(-0.060, 0.738, -0.095), Vector3(0.060, 0.135, 0.172), "lungR"], [Move.CHEST, Vector3(0.010, 0.640, -0.035), Vector3(0.052, 0.072, 0.078), "heart"], [Move.SPINE, Vector3(-0.020, 0.720, -0.285), Vector3(0.115, 0.115, 0.060), "liver"], [Move.SPINE, Vector3(0, 0.725, -0.435), Vector3(0.145, 0.140, 0.125), "gut"], [Move.PELVIS, Vector3(0, 0.810, -0.610), Vector3(0.120, 0.110, 0.115), "ham"]]
# and the bones worth knowing about: [bone that carries it, from joint, to joint, how thick, what it counts as]
const STAVES := [[Move.PELVIS, Vector3(0, 0.841, -0.69), Vector3(0, 0.880, -0.44), 0.034, "spine"], [Move.PELVIS, Vector3(0, 0.880, -0.44), Vector3(0, 0.885, -0.30), 0.034, "spine"], [Move.SPINE, Vector3(0, 0.885, -0.30), Vector3(0, 0.875, -0.14), 0.034, "spine"], [Move.CHEST, Vector3(0, 0.875, -0.14), Vector3(0, 0.755, 0.085), 0.034, "spine"], [Move.NECK1, Vector3(0, 0.755, 0.085), Vector3(0, 0.850, 0.152), 0.034, "spine"], [Move.NECK2, Vector3(0, 0.850, 0.152), Vector3(0, 0.942, 0.208), 0.034, "spine"], [Move.NECK3, Vector3(0, 0.942, 0.208), Vector3(0, 1.030, 0.260), 0.034, "spine"], [Move.NECK4, Vector3(0, 1.030, 0.260), Vector3(0, 1.105, 0.298), 0.036, "spine"], [Move.HEAD, Vector3(0, 1.150, 0.330), Vector3(0, 1.160, 0.365), 0.042, "spine"],
	[Move.NECK1, Vector3(0, 0.790, 0.110), Vector3(0, 0.850, 0.152), 0.105, "neck"], [Move.NECK2, Vector3(0, 0.850, 0.152), Vector3(0, 0.942, 0.208), 0.090, "neck"], [Move.NECK3, Vector3(0, 0.942, 0.208), Vector3(0, 1.060, 0.280), 0.075, "neck"], [Move.HEAD, Vector3(0, 1.120, 0.330), Vector3(0, 1.050, 0.540), 0.055, "head"],
	[Move.FEM_L, Vector3(0.075, 0.800, -0.560), Vector3(0.096, 0.645, -0.480), 0.075, "ham"], [Move.FEM_R, Vector3(-0.075, 0.800, -0.560), Vector3(-0.096, 0.645, -0.480), 0.075, "ham"], [Move.RAD_L, Vector3(0.085, 0.560, -0.004), Vector3(0.0685, 0.325, 0.0125), 0.032, "leg"], [Move.RAD_R, Vector3(-0.085, 0.560, -0.004), Vector3(-0.0685, 0.325, 0.0125), 0.032, "leg"], [Move.CAN_L, Vector3(0.0685, 0.325, 0.0125), Vector3(0.0642, 0.106, 0), 0.022, "leg"], [Move.CAN_R, Vector3(-0.0685, 0.325, 0.0125), Vector3(-0.0642, 0.106, 0), 0.022, "leg"],
	[Move.TIB_L, Vector3(0.096, 0.620, -0.480), Vector3(0.070, 0.415, -0.652), 0.040, "leg"], [Move.TIB_R, Vector3(-0.096, 0.620, -0.480), Vector3(-0.070, 0.415, -0.652), 0.040, "leg"], [Move.MET_L, Vector3(0.070, 0.415, -0.652), Vector3(0.0665, 0.106, -0.616), 0.024, "leg"], [Move.MET_R, Vector3(-0.070, 0.415, -0.652), Vector3(-0.0665, 0.106, -0.616), 0.024, "leg"]]
# shoulder blade and upper arm: the heavy bone that stops an arrow
const HEAVY := [[Move.SCAP_L, Vector3(0.078, 0.800, 0.045), Vector3(0.092, 0.695, 0.110)], [Move.SCAP_R, Vector3(-0.078, 0.800, 0.045), Vector3(-0.092, 0.695, 0.110)], [Move.HUM_L, Vector3(0.092, 0.695, 0.110), Vector3(0.085, 0.585, -0.005)], [Move.HUM_R, Vector3(-0.092, 0.695, 0.110), Vector3(-0.085, 0.585, -0.005)]]
var _shaped := {}      # corners of the light skin with his own build on them, kept once worked out
func _corner(i: int, S: Array[Transform3D], done: Dictionary) -> Vector3:
	if done.has(i): return done[i]
	if not _shaped.has(i):
		var p := Hide.spots[i]; var h := 0.0; var t := 0.0
		for e in 4: var w := Hide.pulls[i * 4 + e] / 255.0; var b := Hide.binds[i * 4 + e]; if b > 7 and b < 14: h += w
		var k := lerpf(deer.build.slim, deer.build.stump, h) * Hide.bend / 127.0; _shaped[i] = p + Vector3(Hide.slims[i * 4] - 127.5, Hide.slims[i * 4 + 1] - 127.5, Hide.slims[i * 4 + 2] - 127.5) * k
	var q: Vector3 = _shaped[i]; var o := Vector3.ZERO
	for e in 4: var w := Hide.pulls[i * 4 + e]; if w > 0: o += (S[Hide.binds[i * 4 + e]] * q) * (w / 255.0)
	done[i] = o; return o
## Follow the arrow from a to b, and on through him. {} for a miss, else {where, pos, organs}: pos is where it went in, organs what it went through
func strike(a: Vector3, b: Vector3) -> Dictionary:
	var mid := global_position + Vector3(0, 0.75 * sc, 0); if Geometry3D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > 1.6: return {}
	var inv := frame.global_transform.affine_inverse(); var A := inv * a; var B := inv * b; var L := A.distance_to(B); if L < 1e-5: return {}
	var S: Array[Transform3D] = []; S.resize(Move.BONES); for i in Move.BONES: S[i] = mover.G[i] * _flesh[i]
	var first := 1e9; var bone := -1; var done := {}
	for i: int in Hide.rough:
		var si := S[i].affine_inverse(); if (Hide.boxes[i] as AABB).intersects_segment(si * A, si * B) == null: continue
		var T: PackedInt32Array = Hide.rough[i]
		for t in range(0, T.size(), 3): var h = Geometry3D.segment_intersects_triangle(A, B, _corner(T[t], S, done), _corner(T[t + 1], S, done), _corner(T[t + 2], S, done)); if h != null: var u := A.distance_to(h); if u < first: first = u; bone = i
	if bone < 0: return {}
	# in he goes: what lies between there and the far side
	var d := (B - A) / L; var from := A + d * first; var to := B + d * (0.7 / sc); var org := {}; var solid := 0.0
	for q: Array in LUNGS: var si := S[q[0]].affine_inverse(); var r: Vector3 = q[2]; var p: Vector3 = (si * from - q[1]) / r; var e: Vector3 = (si * to - q[1]) / r; if Geometry3D.get_closest_point_to_segment(Vector3.ZERO, p, e).length_squared() < 1.0: org[q[3]] = true
	for q: Array in STAVES: var si := S[q[0]].affine_inverse(); var c := Geometry3D.get_closest_points_between_segments(si * from, si * to, q[1], q[2]); if c[0].distance_to(c[1]) < q[3]: org[q[4]] = true
	for q: Array in HEAVY:
		var si := S[q[0]].affine_inverse(); var p := si * from; var e := si * to; var c := Geometry3D.get_closest_points_between_segments(p, e, q[1], q[2]); var off := c[0].distance_to(c[1])
		if off < 0.031: solid += 2.0 * sqrt(0.031 * 0.031 - off * off) / maxf(0.35, (e - p).normalized().cross(((q[2] as Vector3) - q[1]).normalized()).length())
	if solid > 0.0: org["shoulder"] = maxi(1, int(solid / 0.008))
	var where := "body"
	if bone >= Move.NECK1 and bone <= Move.NECK4: where = "neck"; org["neck"] = true
	elif bone == Move.HEAD or bone == Move.JAW: where = "head"; org["head"] = true
	elif bone in [Move.FEM_L, Move.FEM_R]: where = "ham"; org["ham"] = true
	elif bone >= Move.RAD_L and bone not in [Move.SCAP_R, Move.HUM_R, Move.FEM_L, Move.FEM_R]: where = "leg"; org["leg"] = true
	hurt = (org.has("liver") or org.has("gut")) and not org.has("heart") and not (org.has("lungL") and org.has("lungR")); var out := {"pos": frame.global_transform * from, "where": where, "organs": org}
	if solid > 0.0: out["bone"] = true
	return out

# ------------------------------------------------------------------ for older tests
var tail := 0.0; var neck := [0.0, 0.0, 0.0]; var mv := 0.0      # the old body's own numbers, which some picture tests set. They do nothing here
var id := {}; var rest := {}; var _old: Skeleton3D
## The bones as a plain Skeleton3D, facing -Z, for tests that ask where one is. Nothing is drawn with it
var skel: Skeleton3D:
	get:
		if _old == null: _old = Skeleton3D.new(); add_child(_old); for i in Move.BONES: var n: String = Hide.meta.bones[i][0]; _old.add_bone(n); id[n] = i; rest[n] = _around((body_fit.joints as PackedVector3Array)[i])
		_old.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3.ZERO); var turn := Basis(Vector3.UP, PI)
		for i in Move.BONES: var g := mover.G[i]; _old.set_bone_global_pose(i, Transform3D(turn * g.basis * turn, _around(g.origin)))
		return _old
static func _around(p: Vector3) -> Vector3: return Vector3(-p.x, p.y, -(p.z - Move.PIV))
