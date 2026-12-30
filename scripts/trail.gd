extends Node3D
## Sign on the ground after a hit. Drops are small and spread out: you have to look for them.
var land: Land
var mm := MultiMesh.new(); var n := 0
const MAX := 2400
func setup(l: Land) -> void:
	land = l; var q := QuadMesh.new(); q.size = Vector2.ONE; q.orientation = PlaneMesh.FACE_Y
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = q; mm.instance_count = MAX; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 120, 1200))
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/blood.gdshader"); mi.material_override = m; add_child(mi)
func clear() -> void: n = 0; mm.visible_instance_count = 0
func drop(p: Vector3, size: float, col: Color) -> void:
	_one(p, size * 1.8, col, 0.10)
	for i in randi_range(2, 6): _one(p, size * randf_range(0.3, 0.7), col, 0.28)
func _one(p: Vector3, size: float, col: Color, spread: float) -> void:
	if n >= MAX: return
	var x := p.x + randfn(0, spread); var z := p.z + randfn(0, spread); var g := land.slope(x, z)
	var b := Basis(Quaternion(Vector3.UP, Vector3(-g.x, 1, -g.y).normalized())) * Basis(Vector3.UP, randf() * TAU).scaled(Vector3(size * randf_range(0.7, 1.4), 1, size))
	mm.set_instance_transform(n, Transform3D(b, Vector3(x, land.height(x, z) + 0.045 + randf() * 0.02, z))); mm.set_instance_color(n, Color(col.r * 0.36, col.g * 0.25, col.b * 0.22, randf())); n += 1; mm.visible_instance_count = n
