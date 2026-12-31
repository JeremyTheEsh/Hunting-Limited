extends RefCounted
## The skin of a deer, from data/: one grown deer and one fawn, each able to be fattened, thinned, aged and put in rut.
## Both were made over from "Realistic Whitetailed deer" by avatarka (CC BY 4.0): see credits.txt.
static var _made := {}
static func body(kind: String) -> Dictionary:
	if _made.has(kind): return _made[kind]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % kind)); var b := FileAccess.get_file_as_bytes("res://data/%s.bin" % kind); var nv := int(j.nv)
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := b.slice(j.v, j.v + nv * 12).to_vector3_array(); var n := b.slice(j.n, j.n + nv * 12).to_vector3_array()
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = b.slice(j.t, j.t + nv * 8).to_vector2_array(); a[Mesh.ARRAY_COLOR] = b.slice(j.c, j.c + nv * 16).to_color_array()
	a[Mesh.ARRAY_BONES] = b.slice(j.b, j.b + nv * 16).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = b.slice(j.w, j.w + nv * 16).to_float32_array(); a[Mesh.ARRAY_INDEX] = b.slice(j.i, j.i + int(j.ni) * 4).to_int32_array()
	a[Mesh.ARRAY_TANGENT] = b.slice(j.g, j.g + nv * 16).to_float32_array(); a[Mesh.ARRAY_CUSTOM0] = b.slice(j.r, j.r + nv * 12).to_float32_array(); a[Mesh.ARRAY_CUSTOM1] = b.slice(j.f, j.f + nv * 12).to_float32_array()
	var m := ArrayMesh.new(); m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED; var shapes := []
	for s: String in j.morphs:
		m.add_blend_shape(s); var dv := b.slice(j["m_" + s], j["m_" + s] + nv * 12).to_vector3_array(); var dn := b.slice(j["k_" + s], j["k_" + s] + nv * 12).to_vector3_array(); var q := []; q.resize(Mesh.ARRAY_MAX)
		for i in nv: dv[i] += v[i]; dn[i] = (dn[i] + n[i]).normalized()
		q[Mesh.ARRAY_VERTEX] = dv; q[Mesh.ARRAY_NORMAL] = dn; q[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]; shapes.append(q)
	var lods := {}; for i in j.lod.size(): var o: int = j.lod[i][0]; lods[[0.004, 0.012, 0.035][i]] = b.slice(o, o + int(j.lod[i][1]) * 4).to_int32_array()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes, lods, (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	_made[kind] = {"mesh": m, "bones": j.bones, "morphs": j.morphs, "notch": Vector3(j.notch[0], j.notch[1], j.notch[2]), "foot": Vector3(j.foot[0], j.foot[1], j.foot[2])}; return _made[kind]
