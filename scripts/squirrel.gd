class_name Squirrel
extends Node3D
## Loud, busy and not a deer.
static var count := 0            # for testing
var land: Land; var ears: Ears; var rng := RandomNumberGenerator.new()
var home := Vector2.ZERO; var am := false; var p := Vector2.ZERO; var yaw := 0.0; var hops := 0; var t := 0.0; var hop := 0.0; var quiet := 0.0; var wet := false; var busy := 0.0
func setup(l: Land, e: Ears, w: bool, sd: int) -> void:
	land = l; ears = e; wet = w; rng.seed = sd
	var g := Color(0.33, 0.30, 0.27)
	add_child(Bow.mesh_of([[[Vector3(0, .05, .10), Vector3(0, .075, .03), Vector3(0, .075, -.06), Vector3(0, .10, -.11), Vector3(0, .095, -.155)], [.02, .045, .036, .028, .006], 8], [[Vector3(0, .05, .10), Vector3(0, .10, .16), Vector3(0, .19, .15), Vector3(0, .24, .19)], [.014, .035, .04, .006], 8]], g, 1.0))
	_place(); quiet = rng.randf_range(10, 100)
func _place() -> void:
	for k in 60:
		var a := rng.randf() * TAU; var r := rng.randf_range(7, 42); p = home + Vector2(cos(a), sin(a)) * r
		if land.openness(p.x, p.y) < 0.1 and land.depth(p.x, p.y) < 0.02: break
func scare() -> void: quiet = rng.randf_range(20, 70); hops = 0
func step(dt: float, dusk: float) -> void:
	visible = quiet <= 0
	if quiet > 0:
		quiet -= dt
		if dusk > 0.72: quiet = 9999 if not am else maxf(quiet, 25.0)
		if quiet <= 0: _place(); busy = rng.randf_range(25, 70)
		return
	t -= dt; busy -= dt
	if hop > 0:
		hop -= dt; var f := Vector2(-sin(yaw), -cos(yaw)); p += f * dt * 2.2
	if t <= 0:
		if hops > 0:
			count += 1; hops -= 1; hop = 0.15; t = rng.randf_range(0.17, 0.26)
			if land.openness(p.x, p.y) > 0.4: yaw += PI
			if ears: ears.at("hopwet" if wet else "hop", Vector3(p.x, land.height(p.x, p.y), p.y), (-11.5 if not wet else -18.0))
		else:
			if busy <= 0: quiet = rng.randf_range(35, 140)     # up a tree for a while
			hops = rng.randi_range(2, 7); yaw += rng.randfn() * 1.2; t = rng.randf_range(0.8, 6.0)
			if rng.randf() < 0.3: hops = 3; t = 0.35
	position = Vector3(p.x, land.height(p.x, p.y) + maxf(0, sin(hop / 0.15 * PI)) * 0.09, p.y); rotation.y = yaw
