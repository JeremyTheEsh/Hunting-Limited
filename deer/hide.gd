extends RefCounted
## What every deer shares: one skin with hooves and eyes, seven lighter versions of it for farther off, and the pattern the hairs grow in.
## Each corner of the skin has its numbers in a few small textures that both the skin and the hair shader read. Nothing here is made per
## animal: his build, colours and pose are handed to the shaders as numbers.
const SKIN := 60063                               # corners, hooves and eyes included
const LONG := 262144; const SHORT := 262144       # hairs of each kind on a deer with all of them showing
const TUFT := 64                                  # hairs drawn at a time
static var meta := {}; static var joints := PackedVector3Array(); static var mesh: ArrayMesh; static var levels: Array[ArrayMesh] = []; static var rough_by := PackedFloat32Array(); static var tuft_long: ArrayMesh; static var tuft_short: ArrayMesh; static var maps := {}
static var rough := {}                            # a light version's triangles by the bone that carries them, and the box each lot sits in: for finding where an arrow goes in
static var boxes := {}
static var spots: PackedVector3Array              # where each corner is in the sculpture
static var binds := PackedByteArray(); static var pulls := PackedByteArray(); static var slims := PackedByteArray(); static var bend := 0.0
static var _lock := Mutex.new()

static func _u16(b: PackedByteArray) -> PackedInt32Array:
	var o := PackedInt32Array(); o.resize(b.size() / 2); for i in o.size(): o[i] = b.decode_u16(i * 2)
	return o
static func _map(b: PackedByteArray, w: int, f: Image.Format, each: int) -> ImageTexture:
	var h := ceili(float(b.size()) / each / w); b.resize(w * h * each); return ImageTexture.create_from_image(Image.create_from_data(w, h, false, f, b))

## Reads the data file once. Takes a tenth of a second or so; safe to call from any thread
static func ready_() -> void:
	if mesh != null: return
	_lock.lock()
	if mesh == null: _load()
	_lock.unlock()
static func _load() -> void:
	var r: Resource = load("res://deer/deer.tres"); var map: Dictionary = r.get_meta("map"); var raw: PackedByteArray = (r.get_meta("zip") as PackedByteArray).decompress(int(map.size), FileAccess.COMPRESSION_ZSTD); var cut := func(k: String) -> PackedByteArray: return raw.slice(int(map[k][0]), int(map[k][0]) + int(map[k][1]))
	meta = map.meta; bend = float(meta.doe); for b in meta.bones: joints.append(Vector3(b[2][0], b[2][1], b[2][2]))
	spots = cut.call("pos").to_vector3_array(); binds = cut.call("bone"); pulls = cut.call("wgt"); slims = cut.call("doe"); var o := {}
	o["t_pos"] = _map(cut.call("pos"), 256, Image.FORMAT_RGBF, 12); for q in [["t_nd", "nd"], ["t_col", "col"], ["t_par", "par"], ["t_doe", "doe"], ["t_nd2", "nd2"], ["t_bone", "bone"], ["t_wgt", "wgt"]]: o[q[0]] = _map(cut.call(q[1]), 256, Image.FORMAT_RGBA8, 4)
	# the triangles once for drawing and once as a texture, so a hair can find the three corners it grows between
	var ix := _u16(cut.call("idx")); var tris := int(meta.tris); var tb := PackedByteArray(); tb.resize(tris * 8); for i in tris: tb.encode_u16(i * 8, ix[i * 3]); tb.encode_u16(i * 8 + 2, ix[i * 3 + 1]); tb.encode_u16(i * 8 + 4, ix[i * 3 + 2])
	o["t_tri"] = _map(tb, 512, Image.FORMAT_RGBA8, 4); o["t_extra"] = _map(cut.call("extra"), 4, Image.FORMAT_RGBAF, 16)
	var hair := PackedInt32Array(); hair.resize(LONG + SHORT); var n := 0
	for k in ["long", "short"]:
		var cnt: PackedByteArray = cut.call(k)
		for i in tris: for j in cnt[i]: hair[n] = i; n += 1
	o["t_hair"] = _map(hair.to_byte_array(), 1024, Image.FORMAT_RGBA8, 4); maps = o
	var lods := {}; for i in (map.lods as Array).size(): lods[float(map.lods[i])] = _u16(cut.call("lod%d" % i))
	_sort_out(lods.values()[4]); tuft_long = _tuft(4); tuft_short = _tuft(2)
	# every version of him is a whole mesh of its own, with its numbers on its own corners, and body.gd picks between them. Handing the lighter ones
	# to the engine as levels of one mesh, as the deer before this one did too, left his skin with pieces missing on a real graphics card
	var nd: PackedByteArray = cut.call("nd"); var nd2: PackedByteArray = cut.call("nd2"); var col: PackedByteArray = cut.call("col"); var par: PackedByteArray = cut.call("par")
	levels = [_own(ix, nd, nd2, col, par)]; rough_by = PackedFloat32Array([0.0]); for k: float in lods: levels.append(_own(lods[k], nd, nd2, col, par)); rough_by.append(k)
	mesh = levels[0]
## A mesh with only the corners these triangles use, and everything the skin shader wants to know written on them
static func _own(ix: PackedInt32Array, nd: PackedByteArray, nd2: PackedByteArray, col: PackedByteArray, par: PackedByteArray) -> ArrayMesh:
	var new_ := PackedInt32Array(); new_.resize(spots.size()); new_.fill(-1); var who := PackedInt32Array(); var jx := PackedInt32Array(); jx.resize(ix.size())
	for i in ix.size():
		var v := ix[i]; if new_[v] < 0: new_[v] = who.size(); who.append(v)
		jx[i] = new_[v]
	var n := who.size(); var P := PackedVector3Array(); P.resize(n); var C := PackedColorArray(); C.resize(n); var U := PackedVector2Array(); U.resize(n); var W := PackedVector2Array(); W.resize(n)
	var a := PackedByteArray(); a.resize(n * 4); var b := a.duplicate(); var c := a.duplicate(); var d := a.duplicate()
	for i in n:
		var v := who[i]; var o := v * 4; var q := i * 4; P[i] = spots[v]; C[i] = Color8(col[o], col[o + 1], col[o + 2], col[o + 3]); U[i] = Vector2(pulls[o], pulls[o + 1]) / 255.0; W[i] = Vector2(pulls[o + 2], pulls[o + 3]) / 255.0
		a.encode_u32(q, nd.decode_u32(o)); c.encode_u32(q, slims.decode_u32(o)); d.encode_u32(q, binds.decode_u32(o)); b[q] = nd2[o]; b[q + 1] = nd2[o + 1]; b[q + 2] = par[o]; b[q + 3] = par[o + 3]
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TEX_UV2] = W; arr[Mesh.ARRAY_CUSTOM0] = a; arr[Mesh.ARRAY_CUSTOM1] = b; arr[Mesh.ARRAY_CUSTOM2] = c; arr[Mesh.ARRAY_CUSTOM3] = d; arr[Mesh.ARRAY_INDEX] = jx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m      # CUSTOM0 to 3 are bytes, 0 to 1, unless told otherwise
# which bone carries each triangle most. Ears, tail and eyes are left out: an arrow through those is a miss
static func _sort_out(ix: PackedInt32Array) -> void:
	for t in range(0, ix.size(), 3):
		if slims[ix[t] * 4 + 3] != 0: continue
		var sum := {}; for k in 3: var v := ix[t + k] * 4; for e in 4: if pulls[v + e] > 0: sum[binds[v + e]] = sum.get(binds[v + e], 0) + pulls[v + e]
		var best := -1; for b in sum: if best < 0 or sum[b] > sum[best]: best = b
		if best in [10, 11, 12, 13, 14, 15, 16]: continue
		if not rough.has(best): rough[best] = PackedInt32Array(); boxes[best] = AABB(spots[ix[t]], Vector3.ZERO)
		for k in 3: rough[best].append(ix[t + k]); boxes[best] = (boxes[best] as AABB).expand(spots[ix[t + k]])
	for b in boxes: boxes[b] = (boxes[b] as AABB).grow(0.05)
# a tuft of hairs, each a ribbon of so many pieces drawn to a point: x along it, y which edge, z which hair of the tuft
static func _tuft(seg: int) -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for h in TUFT:
		var o := v.size(); for i in seg: v.append(Vector3(float(i) / seg, -1, h)); v.append(Vector3(float(i) / seg, 1, h))
		v.append(Vector3(1, 0, h)); for i in seg - 1: var a := o + i * 2; ix.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
		var a := o + (seg - 1) * 2; ix.append_array([a, a + 2, a + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
static var _plain := PackedFloat32Array()
## A tuft's place is worked out in the shader, so every one of them is put down at the same spot
static func plain_rows() -> PackedFloat32Array:
	if _plain.is_empty(): var one := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0]); for i in LONG / TUFT: _plain.append_array(one)
	return _plain
