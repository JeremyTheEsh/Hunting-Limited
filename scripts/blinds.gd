extends RefCounted
## The two blinds, built here out of plain shapes: a box blind up on legs, and a pop-up one that sits on the ground.
## Origin: the ground in the middle. +x is the way it faces, and the door is at the back. A child called "door" is the back wall, which is out of the way while you go in
## (No class_name on purpose: this file arrives in an update)
const Stands := preload("res://scripts/stands.gd")
const FLOOR := 3.0; const HALF := 1.0                       # the tower's floor is ten feet up. Both are about six and a half feet square
const TOWER := {"u": 0.86, "lo": FLOOR + 0.92, "hi": FLOOR + 1.84, "top": FLOOR + 2.10, "base": FLOOR, "back": true}      # where the windows are: how far to each side, sill and head
const GROUND := {"u": 0.86, "lo": 0.74, "hi": 1.48, "top": 1.62, "base": 0.0, "back": false}
static var _mats := {}
static func stuff(kind: String) -> Material:
	if _mats.has(kind): return _mats[kind]
	var m: ShaderMaterial
	match kind:
		"panel": m = Stands.stuff("body").duplicate(); m.set_shader_parameter("paint", Color(0.072, 0.074, 0.046)); m.set_shader_parameter("scale", 1.3); m.set_shader_parameter("gloss", 0.78); m.set_shader_parameter("wear", 0.34); m.set_shader_parameter("dirty", 0.62)
		"frame": m = Stands.stuff("steel").duplicate()
		"trim": m = Stands.stuff("plastic").duplicate()
		"liner": m = Stands.stuff("foam").duplicate(); m.set_shader_parameter("plain", Color(0.105, 0.103, 0.092))
		"camo": m = Stands.stuff("pad").duplicate(); m.set_shader_parameter("scale", 1.15); m.set_shader_parameter("weave", 9.0); m.set_shader_parameter("camo_gain", 0.92)
	m.set_shader_parameter("baked", 0.0); _mats[kind] = m; return m
static func _add(par: Node3D, mesh: Mesh, kind: String) -> void: var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = stuff(kind); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED; par.add_child(mi)
## Boxes of one material as one thing. Each is [middle, size], or [one end, other end, thickness] for a bar
static func _boxes(par: Node3D, kind: String, l: Array) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in l:
		var b := BoxMesh.new(); var x := Transform3D(Basis(), q[0])
		if q.size() > 2: var d: Vector3 = q[1] - q[0]; b.size = Vector3(q[2], d.length(), q[2]); var up := d.normalized(); var s := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized(); x = Transform3D(Basis(s, up, s.cross(up)), (q[0] + q[1]) * 0.5)
		else: b.size = q[1]
		st.append_from(b, 0, x)
	_add(par, st.commit(), kind)

static func tower() -> Node3D:
	var n := Node3D.new(); n.name = "tower"; var F := FLOOR; var legs := []; var thin := []; var H := HALF
	for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]: legs.append([Vector3(sx * 1.34, -0.8, sz * 1.34), Vector3(sx * 0.90, F - 0.05, sz * 0.90), 0.085])
	var at := func(sx: float, sz: float, y: float) -> Vector3: var k := (y + 0.8) / (F + 0.75); return Vector3(sx * lerpf(1.34, 0.90, k), y, sz * lerpf(1.34, 0.90, k))
	for q: Array in [[1, 1, 1, -1], [-1, 1, -1, -1], [1, 1, -1, 1], [1, -1, -1, -1]]:
		thin.append([at.call(q[0], q[1], 0.35), at.call(q[2], q[3], 2.45), 0.035]); thin.append([at.call(q[2], q[3], 0.35), at.call(q[0], q[1], 2.45), 0.035]); thin.append([at.call(q[0], q[1], 2.5), at.call(q[2], q[3], 2.5), 0.045])
	_boxes(n, "frame", legs + thin + [[Vector3(0, F - 0.10, 0.5), Vector3(2.0, 0.09, 0.05)], [Vector3(0, F - 0.10, -0.5), Vector3(2.0, 0.09, 0.05)]])
	_boxes(n, "panel", [[Vector3(0, F - 0.03, 0), Vector3(2.08, 0.05, 2.08)], [Vector3(0, F + 2.16, 0), Vector3(2.34, 0.05, 2.34)], [Vector3(0, F + 2.20, 0), Vector3(2.02, 0.04, 2.02)]])
	_boxes(n, "liner", [[Vector3(0, F + 0.004, 0), Vector3(1.96, 0.012, 1.96)], [Vector3(0, F + 2.122, 0), Vector3(1.98, 0.02, 1.98)]])
	var door := Node3D.new(); door.name = "door"; n.add_child(door)
	for i in 4:                                              # front, one side, the back with the door in it, the other side
		var w := door if i == 2 else n; var r := Basis(Vector3.UP, -PI / 2 * i); var t: Dictionary = TOWER; var out := []; var ins := []; var tr := []
		for q: Array in [[Vector3(0, (F + t.lo) / 2, 0), Vector3(0, t.lo - F, 2 * H)], [Vector3(0, (t.hi + t.top) / 2, 0), Vector3(0, t.top - t.hi, 2 * H)], [Vector3(0, (t.lo + t.hi) / 2, (H + t.u) / 2), Vector3(0, t.hi - t.lo, H - t.u)], [Vector3(0, (t.lo + t.hi) / 2, -(H + t.u) / 2), Vector3(0, t.hi - t.lo, H - t.u)]]:
			out.append([q[0] + Vector3(H, 0, 0), q[1] + Vector3(0.030, 0, 0.030)]); ins.append([q[0] + Vector3(H - 0.024, 0, 0), q[1] + Vector3(0.016, 0, -0.02)])
		for y: float in [t.lo, t.hi]: tr.append([Vector3(H - 0.004, y, 0), Vector3(0.062, 0.030, 2 * t.u + 0.03)])
		for z: float in [-t.u, t.u]: tr.append([Vector3(H - 0.004, (t.lo + t.hi) / 2, z), Vector3(0.062, t.hi - t.lo, 0.030)])
		if i == 2: for z: float in [-0.44, 0.44]: tr.append([Vector3(H + 0.017, F + 0.47, z), Vector3(0.006, 0.92, 0.012)])
		if i == 2: tr.append([Vector3(H + 0.035, F + 0.80, 0.34), Vector3(0.04, 0.10, 0.022)])
		var turn := func(l: Array) -> Node3D: var k := Node3D.new(); k.basis = r; w.add_child(k); return k
		var k2: Node3D = turn.call([]); _boxes(k2, "panel", out); _boxes(k2, "liner", ins); _boxes(k2, "trim", tr)
	var lad := []                                            # the ladder up the back, and something to hold on to at the top
	for z: float in [-0.23, 0.23]: lad.append([Vector3(-1.72, -0.5, z), Vector3(-1.10, F, z), 0.040]); lad.append([Vector3(-1.10, F, z), Vector3(-1.06, F + 0.9, z * 2.3), 0.028])
	for i in 10: var y := 0.28 + i * 0.285; var x := lerpf(-1.72, -1.10, (y + 0.5) / (F + 0.5)); lad.append([Vector3(x, y, -0.23), Vector3(x, y, 0.23), 0.030])
	_boxes(n, "frame", lad); return n

## One side of the pop-up blind: cloth pushed out a little in the middle, with a slot to look and shoot through
static func _wall(par: Node3D, window: bool) -> void:
	var t: Dictionary = GROUND; var us := []; var vs := []
	for i in 21: us.append(lerpf(-1.0, 1.0, i / 20.0))
	us.append_array([-t.u, t.u]); us.sort(); for i in 15: vs.append(lerpf(-0.35, t.top, i / 14.0))
	vs.append_array([t.lo, t.hi]); vs.sort()
	var at := func(u: float, v: float, o: float) -> Vector3: var b := (1.0 - u * u) * (1.0 - pow(clampf((v - 0.8) / 0.95, -1, 1), 2.0)); return Vector3(HALF + 0.11 * b - o + 0.006 * sin(u * 17.0 + v * 6.0) * b, v, u * HALF)
	for side: Array in [["camo", 0.0], ["liner", 0.012]]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in us.size() - 1:
			for j in vs.size() - 1:
				var um: float = (us[i] + us[i + 1]) / 2; var vm: float = (vs[j] + vs[j + 1]) / 2
				if window and absf(um) < t.u and vm > t.lo and vm < t.hi: continue
				for q: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]: st.add_vertex(at.call(us[q[0]], vs[q[1]], side[1]))
		st.index(); st.generate_normals(); _add(par, st.commit(), side[0])
	var edge := []
	if window:
		for y: float in [t.lo, t.hi]: for i in 12: edge.append([at.call(lerpf(-t.u, t.u, i / 12.0), y, 0.006), at.call(lerpf(-t.u, t.u, (i + 1) / 12.0), y, 0.006), 0.024])
		for u: float in [-t.u, t.u]: edge.append([at.call(u, t.lo, 0.006), at.call(u, t.hi, 0.006), 0.024])
	else:                                                    # the zip: up one side of the door, over and down
		var z := []; for i in 13: z.append(at.call(-0.5, lerpf(0.02, 1.25, i / 12.0), -0.002))
		for i in 9: z.append(at.call(lerpf(-0.5, 0.5, i / 8.0), 1.25 + 0.14 * sin(PI * i / 8.0), -0.002))
		for i in 13: z.append(at.call(0.5, lerpf(1.25, 0.02, i / 12.0), -0.002))
		for i in z.size() - 1: if z[i].distance_to(z[i + 1]) > 0.002: edge.append([z[i], z[i + 1], 0.010])
	_boxes(par, "trim", edge)
static func ground() -> Node3D:
	var n := Node3D.new(); n.name = "ground"; var top: float = GROUND.top; var door := Node3D.new(); door.name = "door"; n.add_child(door)
	for i in 4: var k := Node3D.new(); k.basis = Basis(Vector3.UP, -PI / 2 * i); (door if i == 2 else n).add_child(k); _wall(k, i != 2)
	for side: Array in [["camo", 0.0], ["liner", 0.014]]:    # the roof, held up in the middle
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 12
		var at := func(i: int, j: int) -> Vector3: var x := lerpf(-1, 1, i / float(N)); var z := lerpf(-1, 1, j / float(N)); var e := 1.0 - maxf(absf(x), absf(z)); return Vector3(x * 1.012, top + 0.27 * pow(e, 0.8) - side[1], z * 1.012)
		for i in N: for j in N: for q: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]: st.add_vertex(at.call(q[0], q[1]))
		st.index(); st.generate_normals(); _add(n, st.commit(), side[0])
	var rods := []
	for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]: rods.append([Vector3(sx * 0.975, -0.2, sz * 0.975), Vector3(sx * 0.975, top, sz * 0.975), 0.013]); rods.append([Vector3(sx * 0.975, top - 0.01, sz * 0.975), Vector3(0, top + 0.235, 0), 0.011])
	_boxes(n, "trim", rods); return n
