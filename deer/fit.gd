extends RefCounted
## Fits the one sculpted deer to another body: how each bone's flesh is stretched or thinned about its own joint, and where the joints go so
## that everything still meets. Heights are kept so that hip and shoulder stand where the legs expect them: a fawn is worked out at full leg
## length here and drawn at his true size afterwards. The skin itself is moved by the graphics card, from the same numbers.
const Move := preload("res://deer/move.gd")
const S15 := .25881904510252074; const C15 := .9659258262890683
const TRUNK := [Move.ROOT, Move.PELVIS, Move.SPINE, Move.CHEST]

static func _uv(y: float, z: float) -> Vector2: return Vector2(-(y - 1.12) * S15 + (z - .305) * C15, (y - 1.12) * C15 + (z - .305) * S15)      # along the face, and up from it
## the soft changes to one spot on the head: a finer muzzle, a fawn's round brow, a bigger eye. The shader does the same sum
static func soft_head(p: Vector3, B: Dictionary, eye: Vector3) -> Vector3:
	var mz: float = 1.0 - B.nose; var q := _uv(p.y, p.z); var t := q.x - .082
	if B.eye != 1.0: var c := Vector3(eye.x * (-1.0 if p.x < 0 else 1.0), eye.y, eye.z); p += (p - c) * (B.eye - 1.0) * (1.0 - smoothstep(.024, .056, p.distance_to(c))); q = _uv(p.y, p.z)
	if B.dome != 0.0: q.y += .01 * B.dome * exp(-pow((q.x - .062) / .050, 2)) * smoothstep(.030, .075, q.y) * maxf(0, 1.0 - pow(p.x / .066, 2))
	if mz != 0.0 and t > 0.0: var a := minf(1, t / .06); q.x -= mz * (.06 * (a * a * a - pow(a, 4) / 2.0) + maxf(0, t - .06)); var n := smoothstep(.05, .17, t) * mz; p.x *= 1.0 - .22 * n; q.y = -.010 + (q.y + .010) * (1.0 - .34 * n)
	return Vector3(p.x, 1.12 - q.x * S15 + q.y * C15, .305 + q.x * C15 + q.y * S15)
static func _soft_trunk(p: Vector3, B: Dictionary) -> Vector3:
	var a := clampf((p.z + .62) / .60, 0, 1); var b := clampf((p.z + .54) / .48, 0, 1); p.y -= .01 * B.belly * pow(sin(PI * a), 2) * smoothstep(.78, .60, p.y); p.y -= .01 * B.sway * pow(sin(PI * b), 2) * smoothstep(.80, .95, p.y); return p

# a stretch of l along a bone and g around it
static func _along(a: Vector3, l: float, g: float) -> Basis: var k := a.normalized(); var m := l - g; return Basis(Vector3(g + m * k.x * k.x, m * k.x * k.y, m * k.x * k.z), Vector3(m * k.x * k.y, g + m * k.y * k.y, m * k.y * k.z), Vector3(m * k.x * k.z, m * k.y * k.z, g + m * k.z * k.z))
static func _box(x: float, y: float, z: float) -> Basis: return Basis(Vector3(x, 0, 0), Vector3(0, y, 0), Vector3(0, 0, z))

## J: the sculpture's joints; B: a build from breed.gd; meta: measurements from the data file.
## Gives back the new joints, what each bone does to the sculpture's own points, and the places other things need
static func fit(J: PackedVector3Array, B: Dictionary, meta: Dictionary) -> Dictionary:
	var M: Array[Basis] = []; M.resize(Move.BONES); var T := _box(B.wide, B.deep, B.len); for i in Move.BONES: M[i] = Basis.IDENTITY
	for i in TRUNK: M[i] = T
	var nk := J[Move.HEAD] - J[Move.NECK1]; for i in range(Move.NECK1, Move.NECK4 + 1): M[i] = _along(nk, B.neck_len, B.neck if i > Move.NECK1 else lerpf(B.neck, (B.wide + B.deep) / 2.0, .45))
	M[Move.HEAD] = _box(B.head, B.head, B.head); M[Move.JAW] = M[Move.HEAD]; var e: float = B.head * B.ear; for i in [Move.EAR_L, Move.EART_L, Move.EAR_R, Move.EART_R]: M[i] = _box(e, e, e)
	var tl := _along(J[Move.TAIL3] - J[Move.TAIL1], B.tail, B.bush); for i in [Move.TAIL1, Move.TAIL2, Move.TAIL3]: M[i] = tl
	for o in [Move.SCAP_L, Move.SCAP_R]:
		M[o] = T; var g := [(B.thigh + B.deep) / 2.0, lerpf(B.leg, B.thigh, .3), B.leg, (B.leg + B.hoof) / 2.0]; for i in 4: M[o + 1 + i] = _along(J[o + 2 + i] - J[o + 1 + i], 1.0, g[i])
		M[o + 5] = _box(B.hoof, 1, B.hoof)
	for o in [Move.FEM_L, Move.FEM_R]:
		var g := [B.thigh, lerpf(B.leg, B.thigh, .4), B.leg, (B.leg + B.hoof) / 2.0]; for i in 4: M[o + i] = _along(J[o + 1 + i] - J[o + i], 1.0, g[i])
		M[o + 4] = _box(B.hoof, 1, B.hoof)
	# close the skeleton up around the new flesh
	var K := PackedVector3Array(); var LIMB := [Move.RAD_L, Move.CAN_L, Move.PASF_L, Move.HOFF_L, Move.RAD_R, Move.CAN_R, Move.PASF_R, Move.HOFF_R, Move.TIB_L, Move.MET_L, Move.PASH_L, Move.HOFH_L, Move.TIB_R, Move.MET_R, Move.PASH_R, Move.HOFH_R]
	for i in Move.BONES:
		var p: int = Move.PARENT[i]; if p < 0: K.append(J[i]); continue
		var o := J[i] - J[p]; K.append(K[p] + (Vector3(o.x * B.wide, o.y, o.z) if i in LIMB else M[p] * o))
	var fy := J[Move.HUM_L].y - K[Move.HUM_L].y; var hy := J[Move.FEM_L].y - K[Move.FEM_L].y
	for i in Move.BONES:
		var q := i
		while q >= 0 and q != Move.SPINE and q != Move.PELVIS: q = Move.PARENT[q]
		if q == Move.SPINE: K[i].y += fy
		elif q == Move.PELVIS: K[i].y += hy
	var h := Move.HEAD; var eye := Vector3(meta.eye.c[0], meta.eye.c[1], meta.eye.c[2]); var onto := func(p: Vector3) -> Vector3: return K[h] + M[h] * (soft_head(p, B, eye) - J[h])
	# how far he can sink when he lies down: the breastbone, the belly by the hips, and half the width of his ribs
	var low := Vector3(9, 9, 0); var at := func(q: Array, b: int) -> Vector3: return K[b] + M[b] * (_soft_trunk(Vector3(q[0], q[1], q[2]), B) - J[b])
	for q in meta.under.chest: low.x = minf(low.x, (at.call(q, Move.CHEST) as Vector3).y)
	for q in meta.under.hip: low.y = minf(low.y, (at.call(q, Move.PELVIS).y + at.call(q, Move.SPINE).y) / 2.0)
	for q in meta.under.side: low.z = maxf(low.z, absf((at.call(q, Move.SPINE) as Vector3).x))
	var ped := Vector3(meta.ped[0], meta.ped[1], meta.ped[2])
	return {"joints": K, "flesh": M, "eye": soft_head(eye, B, eye), "ped": onto.call(ped), "lips": onto.call(Vector3(0, J[h].y - .052 * C15 - .272 * S15, J[h].z - .052 * S15 + .272 * C15)) - K[h], "low": Vector3(low.x - .042, low.y - .080, low.z + .014)}
