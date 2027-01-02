extends Node3D
## What is in your hands. The bow hangs on a hook in the trunk until you take it down.
## With the bow in one hand the other can work the grunt tube or the rangefinder, nothing else.
## (No class_name here on purpose: this file arrives in an update, after the engine has read its class list.)
var g                                   # main
var has_bow := false
var tool := ""                          # "", grunt, bleat, rattle, range, binos, powder, compass
var tasks: Array = []                   # what the hands do next: [taking?, item]
var cur: Array = []; var cur_t := 0.0; var cur_len := 1.0; var quiet := false
var use := 0.0                          # 0 at your side .. 1 up to the eye or mouth
var blow_t := -1.0
var models := {}; var shown := {}
var hung: Bow; var hook: Node3D; var card: Node3D; var card_v := 0.0; var card_on := false
const Stands := preload("res://scripts/stands.gd")
const TIMES := {"bow": [1.9, 1.7], "grunt": [1.0, 0.7], "range": [1.1, 0.8], "binos": [1.3, 1.0], "powder": [0.9, 0.6], "compass": [1.0, 0.7], "bleat": [1.0, 0.7], "rattle": [1.6, 1.3]}
const TWO_HANDS := ["binos", "powder", "rattle"]
const BLOW := {"grunt": [1.15, 0.75, "call", 78.0], "bleat": [1.45, 1.10, "bleat", 76.0], "rattle": [3.5, 3.2, "rattle", 90.0]}      # how long it keeps your hands, when in that the sound starts, which sound, how loud to a deer

func setup(main) -> void:
	g = main
	# the bow's own glove and sleeve wear the same cloth as the rest
	for q in [["camo", {"scale": 3.4, "weave": 17.0, "bump": 0.55, "camo_gain": 1.05}], ["glove", {"camo": 0.0, "plain": Color(0.200, 0.185, 0.140), "weave": 26.0, "bump": 0.75}]]:
		var m := Bow.stuff(q[0]) as ShaderMaterial; m.shader = load("res://shaders/prop_cloth.gdshader"); m.set_shader_parameter("print_t", load("res://tex/prop_camo.png")); m.set_shader_parameter("weave_t", load("res://tex/prop_weave.png")); m.set_shader_parameter("baked", 0.0)
		for k in q[1]: m.set_shader_parameter(k, q[1][k])
	for q in [["grunt", "grunt2"], ["range", "range2"], ["powder", ""]]:
		var n := Node3D.new(); var k: String = q[0]
		n.add_child(Stands.prop(q[1], false, {"glass": "lens"}) if q[1] != "" else Bow.prop("powder", Bow.stuff("bottle"))); n.add_child(Stands.prop("hand_" + k))
		models[k] = n
	models["bleat"] = _can(); models["rattle"] = _sheds()
	models["binos"] = Stands.binos(); models["compass"] = Stands.compass(); card = models["compass"].get_node("card")
	for k in models: add_child(models[k]); models[k].visible = false; shown[k] = 0.0
	shown["bow"] = 0.0
	# the hanger strapped to the trunk, and the bow that hangs from it
	hung = Bow.new(); hung.hung = true; var tr := Scenery.STAND_TREE
	mount(Vector3(tr.x, g.land.height(0, 0) + 6.72, tr.y), 0.178, 0.0)

## The bleat can: turn it over and it calls
func _can() -> Node3D:
	var n := Node3D.new(); var can := Node3D.new(); can.name = "can"; n.add_child(can); var add := func(r: float, r2: float, h: float, y: float, mat: Material) -> void:
		var c := CylinderMesh.new(); c.bottom_radius = r; c.top_radius = r2; c.height = h; c.radial_segments = 40; var m := MeshInstance3D.new(); m.mesh = c; m.material_override = mat; m.position.y = y; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; can.add_child(m)
	var body_ := StandardMaterial3D.new(); body_.albedo_color = Color(0.085, 0.080, 0.045); body_.roughness = 0.55; body_.set_meta("full", body_.albedo_color); var band := StandardMaterial3D.new(); band.albedo_color = Color(0.30, 0.25, 0.14); band.roughness = 0.7; band.set_meta("full", band.albedo_color)
	add.call(0.0235, 0.0235, 0.060, 0.0, body_); add.call(0.0238, 0.0238, 0.026, 0.004, band); add.call(0.0235, 0.0215, 0.003, 0.0315, Stands.stuff("black")); add.call(0.0215, 0.0235, 0.003, -0.0315, Stands.stuff("black"))
	for i in 7: add.call(0.0022, 0.0022, 0.0006, 0.0334, Stands.stuff("rubber")); var h: Node3D = can.get_child(-1); h.position += Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * (0.011 if i < 6 else 0.0)
	n.add_child(Stands.prop("hand_powder")); return n
## A pair of sheds off a decent eight, sawn off at the burr, one in each hand
func _sheds() -> Node3D:
	var n := Node3D.new(); var Antler := preload("res://deer/antler.gd"); var p: Dictionary = g.season.Kin.rack(g.season.Kin.like("eight", 4, 77), 4); var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/horn_hand.gdshader")
	for k in 2:
		var o := Antler.Build.new(); o.flip = 1.0 if k == 0 else -1.0; o.off = 200.0 * k; var r := RandomNumberGenerator.new(); r.seed = 5; Antler._side_mesh(o, Antler.limbs(p)[k], r, true)
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = o.v; arr[Mesh.ARRAY_NORMAL] = o.n; arr[Mesh.ARRAY_COLOR] = o.c; arr[Mesh.ARRAY_CUSTOM0] = o.at; arr[Mesh.ARRAY_INDEX] = o.ix
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var side := Node3D.new(); side.name = ["right", "left"][k]; var mi := MeshInstance3D.new(); mi.name = "horn"; mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; side.add_child(mi); var hand := Stands.prop("hand_powder"); hand.name = "hand"; if k == 1: hand.scale.x = -1.0
		side.add_child(hand); n.add_child(side)
	return n

## Strap the bow hanger to a trunk. pos: trunk centre in the world, y = height of the hook. face: yaw the stand faces, radians, 0 = +x, positive turns toward -z
## outline: the trunk's cross-section from Stands.trunk_at()[2], if you have it, so the strap lies on the bark
func mount(pos: Vector3, trunk_r: float, face: float, outline := PackedVector2Array()) -> void:
	if hung.get_parent(): hung.get_parent().remove_child(hung)
	if hook: hook.queue_free()
	hook = Stands.hook(trunk_r, outline, face); g.add_child(hook); hook.position = pos; hook.rotation.y = face
	hook.get_node("arm/hang").add_child(hung); hung.scale = Vector3.ONE; hung.transform = Stands.hang_bow(); hung.hand.visible = false

## In a blind there is no trunk: the bow hangs from a little hook in the corner behind you
func mount_in(pos: Vector3, face: float, drop: float) -> void:
	if hung.get_parent(): hung.get_parent().remove_child(hung)
	if hook: hook.queue_free()
	hook = Node3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.012, 0.012, 0.16); var mi := MeshInstance3D.new(); mi.mesh = b; mi.material_override = Stands.stuff("black"); hook.add_child(mi); var s := BoxMesh.new(); s.size = Vector3(0.010, drop, 0.022); var si := MeshInstance3D.new(); si.mesh = s; si.position = Vector3(0, drop * 0.5, -0.07); si.material_override = Stands.stuff("black"); hook.add_child(si); g.add_child(hook); hook.position = pos; hook.rotation.y = face
	hook.add_child(hung); hung.scale = Vector3.ONE; hung.transform = Stands.hang_bow(); hung.hand.visible = false

## The compass card floats: it lags, swings past and settles on north
func _needle(dt: float) -> void:
	if shown["compass"] < 0.02: card_on = false; return
	var w: Node3D = models["compass"].get_node("watch"); var m: float = g.minute()
	w.get_node("hour").rotation.y = -m / 720.0 * TAU; w.get_node("minute").rotation.y = -fposmod(m, 60.0) / 60.0 * TAU; w.get_node("thermo/red").scale.z = maxf(0.0530 * (0.78 * clampf(g.temp, 0.0, 100.0) / 100.0), 0.0005)
	var rt := global_basis.x; var want := -atan2(-rt.z, rt.x)             # north is -z whichever way you face
	if not card_on: card_on = true; card.rotation.y = want + randf_range(-0.7, 0.7); card_v = 0.0
	var left := minf(dt, 0.1)
	while left > 0.0: var h := minf(left, 0.008); left -= h; card_v += (angle_difference(card.rotation.y, want) * 24.0 - card_v * 3.4) * h; card.rotation.y = wrapf(card.rotation.y + card_v * h, -PI, PI)

## Whatever you hold is drawn in front of the tree you are standing against, instead of poking into it. The things
## themselves share materials with what hangs on the trunk, so your hands get copies
static var held := {}
static func in_hand(n: Node) -> void:
	if n is GeometryInstance3D and not n is Label3D:
		if n.material_override != null: n.material_override = _near(n.material_override)
		elif n is MeshInstance3D and n.mesh != null:
			for i in n.mesh.get_surface_count(): var m: Material = n.get_active_material(i); if m != null: n.set_surface_override_material(i, _near(m))
	for c in n.get_children(): in_hand(c)
static var _near_sh := {}
static func _near(m: Material) -> Material:
	if m in held.values(): return m
	if held.has(m): return held[m]
	var c: Material = m.duplicate()
	if c is BaseMaterial3D: c.use_z_clip_scale = true; c.z_clip_scale = 0.10
	elif c is ShaderMaterial:
		var sh: Shader = c.shader
		if not _near_sh.has(sh):
			var s := Shader.new(); var code := sh.code; s.code = code.replace("void vertex(){", "void vertex(){ Z_CLIP_SCALE = 0.10;") if code.contains("void vertex(){") else code + "\nvoid vertex(){ Z_CLIP_SCALE = 0.10; }\n"; _near_sh[sh] = s
		c.shader = _near_sh[sh]
	held[m] = c; return c
func reset(holding := false) -> void:
	has_bow = holding; tool = ""; tasks.clear(); cur = []; use = 0; blow_t = -1
	for k in shown: shown[k] = 0.0
	if holding: shown.bow = 1.0

func busy() -> bool: return not cur.is_empty() or not tasks.is_empty()

## Ask for an item. Asking for what you already hold puts it away.
func ask(item: String) -> void:
	if g.bow.pull > 0.0 or g.drawing or blow_t > 0: return
	if g.mode == "ride": g.tell("You need both hands on the bars. %s gets you off the bike." % g.K.nm("act")); return
	if g.mode in ["climb", "rig", "hoist"]: g.tell("You need both hands to climb." if g.mode != "hoist" else "You need both hands on the rope."); return
	tasks.clear()
	var hb := has_bow; var tl := tool
	if not cur.is_empty():                          # finish what the hands have started, then carry on from there
		if cur[1] == "bow": hb = cur[0]
		else: tl = cur[1] if cur[0] else ""
	if item == "bow":
		if hb: tasks.append([false, "bow"])
		else:
			if tl in TWO_HANDS: tasks.append([false, tl])
			tasks.append([true, "bow"])
	elif tl == item: tasks.append([false, item])
	else:
		if tl != "": tasks.append([false, tl])
		if hb and item in TWO_HANDS: tasks.append([false, "bow"])
		tasks.append([true, item])

## Both hands empty, for climbing. Whatever they have already started gets finished first
func stow() -> void:
	var hb := has_bow; var tl := tool
	if not cur.is_empty():
		if cur[1] == "bow": hb = cur[0]
		else: tl = cur[1] if cur[0] else ""
	tasks.clear()
	if tl != "": tasks.append([false, tl])
	if hb: tasks.append([false, "bow"])

func ready_to_draw() -> bool: return has_bow and tool == "" and not busy()

## Runs every frame. Returns how much movement the hands are making.
func step(dt: float, slow: bool, trigger: bool) -> float:
	var move := 0.0
	if cur.is_empty() and not tasks.is_empty() and use < 0.05:
		cur = tasks.pop_front(); quiet = slow; cur_t = 0; cur_len = TIMES[cur[1]][0 if cur[0] else 1] * (1.8 if slow else 1.0)
		if not slow: g.ears.mine("cloth%d" % (randi() % 3), -20)
	if not cur.is_empty():
		cur_t += dt; var k := clampf(cur_t / cur_len, 0, 1); var it: String = cur[1]
		shown[it] = smoothstep(0.5, 1.0, k) if cur[0] else 1.0 - smoothstep(0.0, 0.5, k)
		move += (0.65 if it == "bow" else 0.42) * (0.35 if quiet else 1.0)
		if it == "bow" and k >= 0.5 and has_bow != cur[0]:
			has_bow = cur[0]; if g.mode == "stand": g.ears.mine("nock", -20 if quiet else -13, 0.62)
			g.make_noise((41 if quiet else 50) if g.mode == "stand" else 40, "bow on the hook" if g.mode == "stand" else "slinging the bow")
		if k >= 1.0:
			if it != "bow":
				tool = it if cur[0] else ""
				if not quiet: g.make_noise(43, "gear")
			cur = []
	_needle(dt)
	var up: bool = trigger and tool in ["binos", "range", "compass"] and cur.is_empty() and tasks.is_empty()
	if blow_t > 0:
		var was := blow_t; blow_t -= dt; up = blow_t > 0.35
		var b: Array = BLOW.get(tool, BLOW.grunt); if was > b[1] and blow_t <= b[1]: g._call(b[2], tool, b[3])
		if tool == "rattle": move += 0.95                 # there's no way to do this without waving your arms about
	var u0 := use; use = move_toward(use, 1.0 if up else 0.0, dt * 2.6); move += absf(use - u0) / maxf(dt, 0.001) * 0.17 * (0.4 if slow else 1.0)
	return move

func press() -> void:
	if busy(): return
	if BLOW.has(tool) and blow_t <= 0 and g.call_cd <= 0: blow_t = BLOW[tool][0]
	elif tool == "powder": g._puff()

func draw_models() -> void:
	hook.visible = not g.perch.get("gone", false); hung.visible = not has_bow and g.mode == "stand"; hung.nocked = g.bow.nocked
	for k in models:
		var n: Node3D = models[k]; var s: float = shown[k]; var u := use * use * (3 - 2 * use)
		n.visible = s > 0.02 and not (u > 0.62 and k in ["binos", "range"])
		var low: Vector3 = LOW.get(k, Vector3(0.17, -0.17, -0.42)); var high: Vector3 = HIGH.get(k, Vector3(0.0, -0.045, -0.15))
		var low_r: Vector3 = LOW_R.get(k, Vector3(0.12, 0.20, 0)); var high_r: Vector3 = HIGH_R.get(k, Vector3.ZERO)
		if k == "bleat": (n.get_node("can") as Node3D).rotation.x = lerpf(0.0, PI, smoothstep(1.35, 0.95, blow_t) * smoothstep(0.0, 0.3, blow_t)) if tool == "bleat" and blow_t > 0 else 0.0
		if k == "rattle": _knock(n)
		n.position = low.lerp(high, u) + Vector3(0.10 if k != "binos" else 0.0, -0.42, 0.12) * (1.0 - s); n.rotation = low_r.lerp(high_r, u) + Vector3(-0.8, 0, 0) * (1.0 - s)
## The two sheds held apart, and how they come together and twist
func _knock(n: Node3D) -> void:
	var on := smoothstep(0.0, 0.25, blow_t) * smoothstep(3.5, 3.25, blow_t) if tool == "rattle" and blow_t > 0 else 0.0; var c := blow_t * 9.5; var hit := absf(sin(c)) * (0.6 + 0.4 * sin(c * 0.37)); var tw := sin(c * 1.7)
	for k in 2:
		var s: Node3D = n.get_child(k); var f := 1.0 if k == 0 else -1.0
		s.position = Vector3(f * lerpf(0.17, 0.085 + 0.055 * hit, on), (0.018 * tw * f + 0.02) * on, 0.02 * f * on); s.rotation = Vector3(-0.35 + 0.16 * tw * f * on, 0.0, f * lerpf(-0.10, 0.62 - 0.26 * hit, on))
# where each thing is held, low and raised, in front of the eye. Binoculars take both hands, so they stay on the centre line.
const LOW := {"rattle": Vector3(0.0, -0.27, -0.46), "bleat": Vector3(0.13, -0.13, -0.42), "powder": Vector3(0.12, -0.10, -0.45), "binos": Vector3(0.0, -0.185, -0.36), "compass": Vector3(0.12, -0.20, -0.36)}
const HIGH := {"rattle": Vector3(0.0, -0.21, -0.44), "bleat": Vector3(0.10, -0.085, -0.36), "grunt": Vector3(0.01, -0.11, -0.17), "binos": Vector3(0.0, -0.035, -0.15), "compass": Vector3(0.0, -0.058, -0.180)}
const LOW_R := {"rattle": Vector3.ZERO, "binos": Vector3(0.30, 0.0, 0.0), "compass": Vector3(0.45, 0.12, 0.0)}
const HIGH_R := {"compass": Vector3(0.86, 0.0, 0.0)}
