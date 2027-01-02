extends Node3D
## Cat eyes: little reflector tacks pushed into a trunk, to find your way by in the dark. They make no light of their own.
## They only send back what your headlamp throws at them, so without a lamp there is nothing to see.
## Each one is kept as [across, height above the ground, down, which way it faces]
const MOST := 60
var g; var mm := MultiMeshInstance3D.new()
static var _paint: ShaderMaterial
static func paint() -> ShaderMaterial:
	if _paint == null: _paint = ShaderMaterial.new(); _paint.shader = load("res://shaders/tack.gdshader")
	return _paint
func setup(main) -> void:
	g = main; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 14          # a shallow dome on a short pin
	for i in n:
		var a := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0); var b := Vector3(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n), 0)
		for q in [[Vector3(0, 0, 0.0075), Vector3.BACK], [b * 0.0115 + Vector3(0, 0, 0.005), (b + Vector3.BACK * 1.4).normalized()], [a * 0.0115 + Vector3(0, 0, 0.005), (a + Vector3.BACK * 1.4).normalized()], [a * 0.0115 + Vector3(0, 0, 0.005), a], [b * 0.0115 + Vector3(0, 0, 0.005), b], [b * 0.0125, b], [a * 0.0115 + Vector3(0, 0, 0.005), a], [b * 0.0125, b], [a * 0.0125, a]]: st.set_normal(q[1]); st.add_vertex(q[0])
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = st.commit(); mm.multimesh = m; mm.material_override = paint(); mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mm.extra_cull_margin = 2.0; add_child(mm)
func list() -> Array: return g.season.tacks
func show_all() -> void:
	var m := mm.multimesh; m.instance_count = list().size()
	for i in list().size(): var q: Array = list()[i]; m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], g.land.height(q[0], q[2]) + q[1], q[2])))
## The one on this side of this trunk, or -1
func on(tree: Vector3, feet: Vector2) -> int:
	for i in list().size():
		var q: Array = list()[i]; var p := Vector2(q[0], q[2]); var c := Vector2(tree.x, tree.y)
		if p.distance_to(c) < tree.z + 0.35 and absf(angle_difference((p - c).angle(), (feet - c).angle())) < 0.9: return i
	return -1
func put(at: Vector3, out: Vector2) -> void:
	list().append([snappedf(at.x, 0.001), snappedf(at.y - g.land.height(at.x, at.z), 0.001), snappedf(at.z, 0.001), snappedf(atan2(out.x, out.y), 0.001)]); g.season.save(); show_all()
func pull(i: int) -> void: list().remove_at(i); g.season.save(); show_all()
