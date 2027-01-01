extends RefCounted
## Antlers, planned from the animal's age and breeding and then grown: each side on its own, so no two sides quite match.
## Lengths in here are centimetres from the burr: x outward, y up, z forward. Side 0 is his left.
const Breed := preload("res://deer/breed.gd")
const BEAM := [[0,0,0],[1.5,3.0,-1.7],[5.0,7.2,-4.7],[9.8,11.0,-6.3],[14.8,14.2,-4.1],[18.2,16.3,2.4],[19.4,17.6,11.0],[18.4,18.6,20.0],[15.4,20.0,28.0],[11.4,22.4,33.6]]; const SPIKE := [[0,0,0],[1.2,4,-1.6],[3.4,9,-3.0],[6.2,15,-3.0],[8.8,21.5,-.8],[10.4,27.5,3.0]]
const THICK := [[0,2.15],[.05,1.98],[.12,1.86],[.22,1.62],[.36,1.66],[.5,1.50],[.62,1.42],[.75,1.18],[.88,.82],[1,.26]]; const THIN := [[0,1.61],[.1,1.46],[.3,1.24],[.6,.99],[.85,.62],[1,.19]]
# brow tine, then the uprights in order: direction, bow, girth
const BROW := {"d": [-.16,.97,.20], "c": [0,0,-1.2], "b": 1.0}; const UP := [{"d": [-.10,.97,-.22], "c": [-1.4,0,3.6], "b": 1.42}, {"d": [-.16,.98,.02], "c": [-1.6,0,1.8], "b": 1.25}, {"d": [-.18,.97,.14], "c": [-.8,0,.6], "b": .92}, {"d": [-.20,.96,.20], "c": [-.4,0,.4], "b": .80}, {"d": [-.20,.96,.22], "c": [-.3,0,.3], "b": .70}]
const SPOTS := [[], [25], [23, 36], [23.5, 35.5, 47.2], [22.5, 33.5, 43.5, 52], [22, 31.5, 40.5, 48.5, 55]]; const LONG := [[], [.80], [.92, .70], [1, .81, .46], [1.08, .95, .66, .32], [1.08, 1, .80, .52, .26]]
const SIZE := [[1,.365],[2,.59],[3,.725],[4,.81],[5,.865],[6,.88],[7,.87],[8,.845],[9,.80],[11,.72]]; const MASS := [[1,.57],[2,.74],[3,.84],[4,.92],[5,.975],[6,1.02],[7,1.05],[9,1.08],[11,1.04]]; const POINTS := [[1,2.0],[2,3.4],[3,3.9],[4,4.15],[5,4.25],[6,4.25],[8,4.1],[11,3.8]]; const WILD := [[1,.03],[2,.12],[3,.22],[4,.34],[6,.50],[8,.85],[11,1.05]]
const APART := 4.0                                # from the middle of his head to the middle of a burr
const INCH := 2.54
static func table(P: Array, x: float) -> float: return Breed.curve(P, x)

## ---------------------------------------------------------------- what this buck grew this year
static func plan(seed: int, year: int) -> Dictionary:
	var g := Breed.Dice.new(seed * 7 + 3); var a := Breed.Dice.new(seed * 131 + year * 17 + 5); var y := year; var G := {}
	for k in ["q", "wide", "tall", "reach", "tine", "brow", "mass", "curl", "rise", "pts"]: G[k] = g.n()
	G["odd"] = g.u(); G["g3"] = g.n()
	var sc: float = table(SIZE, y) * (1 + (.11 if y == 1 else .062) * G.q + .025 * a.n()); var mass: float = table(MASS, y) * (1 + .07 * G.mass); var n := clampi(floori(table(POINTS, y) + (.95 if y == 1 else .48) * G.pts + .22 * G.q + .30 * a.n() + .5), 1, 7)
	var noise := []; for i in 7: noise.append(1 + .10 * a.n())
	var weak: int = a.pick([0, 1]) if a.yes(.05) else -1; var tired: int = a.pick([0, 1]) if a.yes(.18) else -1; var sides := []
	for k in 2: var s := _side(k, y, G, a, sc, mass, n, noise, weak, tired); s["weak"] = k == weak; sides.append(s)
	return {"sides": sides, "seed": seed + y * 7, "year": y, "age": y}
static func _side(k: int, y: int, G: Dictionary, a: Breed.Dice, sc: float, mass: float, n: int, noise: Array, weak: int, tired: int) -> Dictionary:
	var m := n; if n > 1 and a.yes(.30): m += -1 if a.yes(.55) else 1
	var z := sc * (1 + .022 * a.n()) * (a.r(.82, .93) if k == tired else 1.0); if k == weak: m = maxi(1, m - int(a.pick([1, 2, 3]))); z *= a.r(.42, .74)
	m = clampi(m, 1, 7); var thick := mass * (1 + .02 * a.n()) * (a.r(.72, .95) if k == weak else 1.0); var w := [1 + .022 * a.n(), 1 + .022 * a.n(), 1 + .022 * a.n()]; var beam := PackedVector3Array()
	if m == 1:
		var b := z * (clampf(1 + .28 * G.q, .45, 1.5) if y == 1 else 1.05); var bow: float = .5 * G.wide + .35 * a.n()
		for i in 6: var p: Array = SPIKE[i]; beam.append(Vector3(p[0] * b * w[0] * (1 + .25 * bow), p[1] * b * w[1], (p[2] + pow(i / 5.0, 2) * 2.4 * a.n()) * b * w[2]))
		return {"spike": true, "sc": b, "mass": clampf(thick / .6, .9, 1.55), "beam": beam, "tines": [], "broken": 0, "cut": 0.0}
	var f := [(1 + .115 * G.wide) * w[0], (1 + .10 * G.tall) * w[1], (1 + .06 * G.reach) * w[2]]
	for i in 10: var p: Array = BEAM[i]; var e := maxf(0, (i - 5) / 4.0); var x: float = p[0] * f[0] - e * e * G.curl * 2.6 + e * .7 * a.n(); var h: float = p[1] * f[1] + e * G.rise * 2.4 + e * .8 * a.n(); beam.append(Vector3(x, h, p[2] * f[2]) * z)
	var L: float = 64.5 * z * (f[0] + f[1] + f[2]) / 3.0; var browed := a.yes(.2) if m == 2 else not a.yes(.05); var up := m - 1 - (1 if browed else 0); var T := []; var small := .82 if y == 1 else (.93 if y == 2 else 1.0)
	var tine := func(o: Dictionary, wh: float, len_: float, kind: String) -> void:
		var dx: float = o.d[0] + .05 * a.n(); var dz: float = o.d[2] + .05 * a.n() * 1.4; var c := Vector3(o.c[0] * (1 + .3 * a.n()), o.c[1] * (1 + .3 * a.n()), o.c[2] * (1 + .3 * a.n())); T.append({"w": wh, "len": len_, "d": Vector3(dx, o.d[1], dz).normalized(), "c": c, "b": o.b * clampf(len_ / (24 * z) * .35 + .68, .72, 1.12), "kind": kind, "on": -1, "cut": 0.0, "club": 0.0, "what": kind})
	if browed: var wh := (5.2 + .5 * a.n()) * z; tine.call(BROW, wh, clampf(11.5 * (1 + .30 * G.brow) * noise[0] * (1 + .07 * a.n()) * small, 3.2, 21) * z, "brow")
	var at: Array = SPOTS[mini(5, up)]; var ln: Array = LONG[mini(5, up)]
	for i in at.size(): var wh: float = (at[i] + .8 * a.n()) / 64.5 * L; tine.call(UP[i], wh, 26 * ln[i] * (1 + .115 * G.tine) * (1 + .09 * G.g3 if i == 1 else 1.0) * noise[i + 1] * (1 + .065 * a.n()) * small * z, "up")
	# the odd ones: they come with age, and in some families early
	var wild: float = .72 * table(WILD, y) * (.35 + 1.5 * G.odd * G.odd + (1.3 if G.odd > .9 else 0.0)); var e := 0; for i in 6: if a.yes(wild / (3.2 + i)): e += 1
	var split := false
	for i in e:
		var tall := []; var brow := -1
		for q in T.size():
			if T[q].kind == "up" and T[q].len > 11: tall.append(q)
			if T[q].kind == "brow" and brow < 0: brow = q
		var what: String = a.odds([["sticker", 3], ["kicker", 3 if not tall.is_empty() else 0], ["drop", 1.1 if y >= 4 else 0], ["splitbrow", 1.6 if brow >= 0 and not split else 0], ["fork", 1.7 if not tall.is_empty() else 0], ["between", 1.5], ["cheater", 1]]); var o := {"on": -1, "cut": 0.0, "club": 0.0, "kind": "odd", "what": what}
		match what:
			"sticker": var h := a.r(0, TAU); o["w"] = a.r(.8, 5.5) * z; o["len"] = a.r(1.8, 6.5) * z + table(THICK, 2 / L) * (.9 + .1 * z) * thick; o["d"] = Vector3(cos(h) * .9, a.r(-.1, .8), sin(h) * .9); o["c"] = Vector3(0, a.r(.2, 1.5), 0); o["b"] = a.r(.45, .72)
			"kicker": var j: int = a.pick(tall); var q: Dictionary = T[j]; o["on"] = j; o["w"] = q.len * a.r(.14, .34); o["len"] = a.r(3, 9.5) * z + q.b * .8; var dx := a.r(.15, .9) * (1 if a.yes(.75) else -1); var dy := a.r(.35, .9); o["d"] = Vector3(dx, dy, a.r(-.9, .2)); o["c"] = Vector3(0, a.r(.5, 2.2), 0); o["b"] = q.b * a.r(.50, .72)
			"drop": o["w"] = L * a.r(.36, .68); o["len"] = a.r(6, 19) * z + 1.4; var dx := a.r(-.1, .35); o["d"] = Vector3(dx, -1, a.r(-.3, .15)); var cx := a.r(-.5, 1); o["c"] = Vector3(cx, 0, a.r(.5, 3)); o["b"] = a.r(.92, 1.25); o["club"] = a.r(.25, .6)
			"splitbrow":
				var q: Dictionary = T[brow]; split = true
				if a.yes(.5): o["on"] = brow; o["w"] = q.len * a.r(.28, .55); o["len"] = q.len * a.r(.30, .62); var dx := a.r(.35, .75) * (1 if a.yes(.5) else -1); o["d"] = Vector3(dx, 1, a.r(-.1, .5)); o["c"] = Vector3.ZERO; o["b"] = q.b * .74
				else: o["w"] = q.w + a.r(1.6, 3.0) * z; o["len"] = q.len * a.r(.45, .95); var dx := a.r(-.35, .25); o["d"] = Vector3(dx, 1, a.r(-.3, .55)); o["c"] = Vector3(0, 0, a.r(-1, .6)); o["b"] = q.b * .86
			"fork": var j: int = a.pick(tall); var q: Dictionary = T[j]; o["on"] = j; o["w"] = q.len * a.r(.46, .72); o["len"] = q.len * a.r(.22, .42); var dx := a.r(-.25, .35); var dz := a.r(.35, .75); o["d"] = Vector3(dx, .95, dz * (1 if a.yes(.35) else -1)); o["c"] = Vector3(0, a.r(0, 1), 0); o["b"] = q.b * .68
			"between": o["w"] = L * a.r(.18, .80); o["len"] = a.r(4, 12) * z + 1; var dx := a.r(-.6, .3); o["d"] = Vector3(dx, .95, a.r(-.3, .3)); var cx := a.r(-.8, .4); o["c"] = Vector3(cx, 0, a.r(-.4, .9)); o["b"] = a.r(.62, .92)
			_: o["w"] = L * a.r(.30, .85); o["len"] = a.r(2, 6) * z + 1.2; var dx := a.r(.3, 1); var dy := a.r(-.7, .4); o["d"] = Vector3(dx, dy, a.r(-.5, .5)); o["c"] = Vector3(0, a.r(.2, 1.4), 0); o["b"] = a.r(.5, .75)
		o["d"] = (o.d as Vector3).normalized(); T.append(o)
	# fights and fences, once the velvet is off
	var broken := 0; var cut := 0.0
	for j in T.size():
		var q: Dictionary = T[j]; if q.len > 5 and a.yes(.02 if q.kind == "odd" else (.022 if y < 3 else .036)) and not T.any(func(o): return o.on == j): q.cut = a.r(.28, .82); broken += 1
	if a.yes(.02):
		var last := 0.0; for q in T: if q.on < 0: last = maxf(last, q.w / L)
		if last < .84: broken += 1; cut = a.r(maxf(.80, last + .07), .94)
	return {"spike": false, "sc": z, "mass": thick, "beam": beam, "tines": T, "broken": broken, "cut": cut, "browed": browed}

## ---------------------------------------------------------------- curves
## A smooth line through points, walked by length
class Bent:
	var P := PackedVector3Array(); var a := PackedFloat32Array(); var L := 0.0
	func _init(Q: PackedVector3Array, n := 160) -> void:
		var m := Q.size(); var h := PackedFloat32Array(); var M := PackedVector3Array(); M.resize(m); var tot := 0.0
		for i in m - 1: var l := maxf(1e-6, Q[i].distance_to(Q[i + 1])); h.append(l); tot += l
		if m > 2:
			var b := PackedFloat32Array(); var d := PackedVector3Array()
			for i in range(1, m - 1): b.append(2.0 * (h[i - 1] + h[i])); d.append(6.0 * ((Q[i + 1] - Q[i]) / h[i] - (Q[i] - Q[i - 1]) / h[i - 1]))
			for i in range(1, b.size()): var w := h[i] / b[i - 1]; b[i] -= w * h[i]; d[i] -= d[i - 1] * w
			for i in range(b.size() - 1, -1, -1): M[i + 1] = (d[i] - (M[i + 2] * h[i + 1] if i < b.size() - 1 else Vector3.ZERO)) / b[i]
		var j := 0; var s0 := 0.0; P.resize(n + 1); a.resize(n + 1); var was := Q[0]
		for k in n + 1:
			var s := tot * k / n
			while j < m - 2 and s > s0 + h[j]: s0 += h[j]; j += 1
			var H := h[j]; var u := clampf((s - s0) / H, 0, 1); var v := 1.0 - u; var p := Q[j] * v + Q[j + 1] * u + (M[j] * (v * v * v - v) + M[j + 1] * (u * u * u - u)) * (H * H / 6.0); P[k] = p
			if k > 0: L += p.distance_to(was)
			a[k] = L; was = p
	func at(l: float) -> Vector3:
		if l <= 0.0: return P[0]
		if l >= L: return P[-1]
		var lo := a.bsearch(l) - 1; lo = clampi(lo, 0, a.size() - 2); var s := a[lo + 1] - a[lo]; return P[lo].lerp(P[lo + 1], (l - a[lo]) / s if s > 0.0 else 0.0)
	func tan_(l: float, h := .2) -> Vector3: return (at(minf(l + h, L)) - at(maxf(l - h, 0))).normalized()

## One side worked out: its beam and tines as curves, how thick each is all the way along, and how far each point stands clear
class Limb:
	var S: Dictionary; var B: Bent; var rings: Array = []; var beam := 0.0; var k := 1.0; var T := PackedFloat32Array(); var tines: Array[Dictionary] = []      # T: the beam's thickness in 64 steps
	func rr(l: float) -> float: var x := clampf(l / B.L, 0, 1) * 64.0; var i := mini(63, int(x)); return lerpf(T[i], T[i + 1], x - i)
	static func thick(q: Dictionary, s: float) -> float:
		var x: float = s / q.C.L; if q.club > 0.0: return q.b2 * (1.0 - .22 * x + q.club * exp(-pow((x - .86) / .14, 2))) * sqrt(1.0 - pow(clampf((x - .90) / .13, 0, .96), 2))
		return q.b2 * (1.10 - .38 * x) * (1.0 - x * x * x) + .17
	func _init(S_: Dictionary, r: Breed.Dice) -> void:
		S = S_; B = Bent.new(S.beam); var z: float = S.sc; k = (.9 + .1 * z) * S.mass; var tab: Array = THIN if S.spike else THICK; for i in 65: T.append(Breed.curve(tab, i / 64.0) * k)
		beam = B.L * S.cut if S.cut > 0.0 else B.L; r.skip(2 + 18 * (maxi(5, ceili((beam + 1.3) / .9)) + 1))
		for q: Dictionary in S.tines:
			var o := q.duplicate(); var on = tines[q.on] if q.on >= 0 else null; var w: float = minf(q.w, on.C.L * .8) if on != null else q.w; var a: Vector3 = on.C.at(w) if on != null else B.at(w); var near: float = thick(on, w) if on != null else rr(w); var pts := PackedVector3Array()
			o["b2"] = minf(q.b * (.9 + .1 * z) * lerpf(1, S.mass, .8), near * 1.02)
			for i in 7: var t := i / 6.0; var e := .10 * z if i > 0 and i < 6 else 0.0; var n0 := e * r.n(); var n1 := e * r.n(); pts.append(a + q.d * (q.len * t) + q.c * (z * t * t) + Vector3(n0, n1, -.8 * z * sin(PI * t) * (.3 if q.kind == "odd" else 1.0) + e * r.n()))
			var C := Bent.new(pts, 48); o["C"] = C; o["w"] = w; o["at"] = a; o["near"] = near; var end: float = C.L * q.cut if q.cut > 0.0 else C.L; r.skip(2 + 18 * (maxi(5, ceili(end / .8)) + 1)); o["end"] = end; o["long"] = maxf(0, end - near); tines.append(o)
static func limbs(p: Dictionary) -> Array:
	if not p.has("limbs"): p["limbs"] = [Limb.new(p.sides[0], Breed.Dice.new(p.seed * 53 + 1)), Limb.new(p.sides[1], Breed.Dice.new(p.seed * 53 + 8))]
	return p.limbs

## The way a scorer runs his tape, in inches: for each side the beam, the regular points in order, the odd ones and the four circumferences, and the spread inside
static func tape(p: Dictionary) -> Dictionary:
	var out := []; var spread := 0.0
	for L: Limb in limbs(p):
		var plain := L.tines.filter(func(t): return t.kind != "odd"); plain.sort_custom(func(a, b): return a.w < b.w); var w := [.8]; for t in plain: w.append(t.w)
		var c := []
		for k in 4:
			if k + 1 < w.size():
				var m := 9.0
				for s in 13: m = minf(m, L.rr(lerpf(w[k], w[k + 1], s / 12.0)))
				c.append(TAU * m / INCH)
			else: c.append(TAU * L.rr(lerpf(w[-1], L.B.L, .5 if k + 1 == w.size() else .72)) / INCH)
		var far := 0.0; for i in L.B.P.size(): if L.B.a[i] <= L.beam: far = maxf(far, APART + L.B.P[i].x - L.rr(L.B.a[i]))
		spread += far / INCH; out.append({"beam": L.beam / INCH, "tines": plain.map(func(t): return t.long / INCH), "names": plain, "odd": L.tines.filter(func(t): return t.kind == "odd").map(func(t): return t.long / INCH), "circ": c})
	return {"sides": out, "spread": spread}

## ---------------------------------------------------------------- drawing them
## Beam and tines are sleeves drawn along their curves; where a tine leaves the beam the two are melted together, the way bone grows
class Build:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var at := PackedFloat32Array(); var ix := PackedInt32Array(); var flip := 1.0; var foot := Vector3.ZERO; var scale := .01; var off := 0.0
	# p in centimetres from the burr. ao: how open to the sky, tip: how worn and pale, rough: how pearled, bone: a fresh break
	func add(p: Vector3, m: Vector3, ao: float, tip: float, rough: float, bone := 0.0) -> void: v.append(Vector3(p.x * flip * scale + foot.x * flip, p.y * scale + foot.y, p.z * scale + foot.z)); n.append(Vector3(m.x * flip, m.y, m.z)); c.append(Color(ao, clampf(tip, 0, 1), rough, bone)); at.append(p.x + off); at.append(p.y); at.append(p.z)
	func quads(a: int, b: int, sides: int) -> void:      # join two rings, a below b
		for i in sides:
			var i2 := (i + 1) % sides
			if flip > 0.0: ix.append_array([a + i, b + i, a + i2, a + i2, b + i, b + i2])
			else: ix.append_array([a + i, a + i2, b + i, a + i2, b + i2, b + i])
	func cap(a: int, top: int, sides: int) -> void:
		for i in sides:
			var i2 := (i + 1) % sides
			if flip > 0.0: ix.append_array([a + i, top, a + i2])
			else: ix.append_array([a + i, a + i2, top])

## The skin of a beam or tine as it was drawn: how far a point is from it, and which way is out
class Skin_:
	var l := PackedFloat32Array(); var c := PackedVector3Array(); var b := PackedVector3Array(); var q := PackedVector3Array(); var R := PackedVector3Array(); var amp := .05      # R: radius and the turn of its ridges
	func put(l_: float, c_: Vector3, b_: Vector3, q_: Vector3, r: float, f2: float, f3: float, a: float) -> void: l.append(l_); c.append(c_); b.append(b_); q.append(q_); R.append(Vector3(r, f2, f3)); amp = a
	func near(p: Vector3, along: float) -> Vector4:
		var i := clampi(l.bsearch(along) - 1, 0, l.size() - 2); var u := clampf((along - l[i]) / maxf(l[i + 1] - l[i], 1e-5), 0, 1); var m := c[i].lerp(c[i + 1], u); var ax := (c[i + 1] - c[i]).normalized(); var v := p - m; v -= ax * v.dot(ax); var d := v.length(); if d < 1e-4: return Vector4(b[i].x, b[i].y, b[i].z, -R[i].x)
		v /= d; var r := R[i].lerp(R[i + 1], u); var th := atan2(v.dot(q[i]), v.dot(b[i])); return Vector4(v.x, v.y, v.z, d - r.x * (1.0 + amp * (.55 * cos(2 * th + r.y) + .45 * cos(3 * th + r.z))))

## How open a rack stands and how it is coloured are worked out here once; fine: how closely it is drawn
static func mesh(p: Dictionary, foot: Vector3, scale: float, fine := true) -> ArrayMesh:
	var o := Build.new(); o.scale = .01 * scale; o.foot = foot; var r := RandomNumberGenerator.new(); r.seed = int(p.seed) + 77; var Ls := limbs(p)
	for k in 2: o.flip = 1.0 if k == 0 else -1.0; o.off = 200.0 * k; _side_mesh(o, Ls[k], r, fine)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = o.v; arr[Mesh.ARRAY_NORMAL] = o.n; arr[Mesh.ARRAY_COLOR] = o.c; arr[Mesh.ARRAY_CUSTOM0] = o.at; arr[Mesh.ARRAY_INDEX] = o.ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); return m
static func _side_mesh(o: Build, L: Limb, r: RandomNumberGenerator, fine: bool) -> void:
	var B := L.B; var z: float = L.S.sc; var nb := (16 if not L.S.spike else 12) if fine else 6; var step := (.85 if fine else 3.2) * clampf(z, .6, 1.1); var rings := maxi(5, ceili((L.beam + 1.2) / step)); var p2 := r.randf() * TAU; var p3 := r.randf() * TAU
	# ---- the beam. Rings are kept (how far along, middle, two axes, radius, the turn of its ridges) for the tines to grow out of
	var skin := Skin_.new()
	var ls := PackedFloat32Array(); for i in rings + 1: ls.append(-1.2 + (L.beam + 1.2) * i / rings)
	if L.S.cut <= 0.0: ls.append_array([B.L * .985, B.L]); ls.sort()
	var t := B.tan_(0); var b := t.cross(Vector3(1, 0, 0) if absf(t.x) < .6 else Vector3(0, 0, 1)).normalized(); var was := -1
	for i in ls.size():
		var l := ls[i]; var c := B.at(l) if l >= 0.0 else B.at(0) + t * l; if l > 0.0: t = B.tan_(l, .5)
		b = (b - t * b.dot(t)).normalized(); var q := t.cross(b); var x := clampf(l / B.L, 0, 1); var R := (L.rr(l - B.L * .03) + L.rr(l) * 2.0 + L.rr(l + B.L * .03)) / 4.0 if L.S.cut <= 0.0 else L.rr(l); if fine and i > 1 and i < ls.size() - 2: c += Vector3(r.randfn(), r.randfn(), r.randfn()) * (.05 * z)
		var slope := (L.rr(l + .5) - L.rr(l - .5)); var a := o.v.size(); var f2 := p2 + x * 2.2; var f3 := p3 - x * 3.1; var end := i == ls.size() - 1; if end and L.S.cut <= 0.0: R *= .55
		skin.put(l, c, b, q, R, f2, f3, .055)
		var ao := .60 + .40 * clampf((c.y + 1.2) / 3.2, 0, 1); var rough := clampf(1.0 - x / .42, 0, 1)
		for j in nb: var th := TAU * j / nb; var d := b * cos(th) + q * sin(th); o.add(c + d * (R * (1.0 + .055 * (.55 * cos(2 * th + f2) + .45 * cos(3 * th + f3)))), (d - t * slope).normalized(), ao, pow(x, 1.9), rough)
		if was >= 0: o.quads(was, a, nb)
		was = a
		if end: o.add(c + t * (R * .5 if L.S.cut <= 0.0 else R * .10), t, 1.0, 1.0 if L.S.cut <= 0.0 else .72, 0.0, 1.0 if L.S.cut > 0.0 else 0.0); o.cap(a, o.v.size() - 1, nb)
	# ---- the burr: a rough collar round the foot of it
	if fine:
		var t0 := B.tan_(0); var e1 := t0.cross(Vector3(0, 0, 1)).normalized(); var e2 := t0.cross(e1); var r0 := L.rr(0); var N := 28 if not L.S.spike else 20; var knob := PackedFloat32Array(); var a := o.v.size()
		for i in N: knob.append(r.randf_range(.72, 1.25) * (1.15 if i % 2 else .88))
		for i in N:
			var th := TAU * i / N; var d := e1 * cos(th) + e2 * sin(th); var s := .30 * r0 * knob[i]
			for j in 6: var ph := TAU * j / 6.0; var m := d * cos(ph) + t0 * sin(ph); o.add(B.at(0) + t0 * (.12 * r0 + r.randf_range(-.05, .05)) + d * (r0 * .98) + m * Vector2(cos(ph) * s, sin(ph) * s * .82).length(), m, .55 + .45 * clampf(.5 + .5 * m.y, 0, 1), .02, 1.0)
		for i in N:
			var g := a + i * 6; var h := a + ((i + 1) % N) * 6
			for j in 6:
				var j2 := (j + 1) % 6
				if o.flip > 0.0: o.ix.append_array([g + j, g + j2, h + j, g + j2, h + j2, h + j])
				else: o.ix.append_array([g + j, h + j, g + j2, g + j2, h + j, h + j2])
	# ---- the tines
	var skins := []
	for T: Dictionary in L.tines:
		var host: Skin_ = skins[T.on] if T.on >= 0 else skin; var own := Skin_.new(); skins.append(own); var C: Bent = T.C; var end: float = T.end; var near: float = T.near; var nt := (12 if T.b2 > .7 else 9) if fine else 5; var on = L.tines[T.on] if T.on >= 0 else null; var th_: Vector3 = on.C.tan_(T.w) if on != null else B.tan_(T.w); var a0: Vector3 = T.at; var k := .8 if T.len < 6.0 else 1.5; var host_tip: float = pow(clampf(T.w / B.L, 0, 1), 1.9) if on == null else .3; var gloss := minf(1, .45 + T.len / 26.0); var rough_h := clampf(1.0 - T.w / B.L / .42, 0, 1) if on == null else 0.0
		var ss_ := PackedFloat32Array(); var s := near * .30
		while s < end: ss_.append(s); s += (.26 if s < near + 1.0 else (.5 if s < near + 2.4 else .95 * clampf(z, .6, 1.1))) if fine else (near if s < near else maxf(1.6, C.L / 6.0))
		if T.cut <= 0.0: ss_.append(end * .985)
		ss_.append(end); ss_.sort(); t = C.tan_(0); b = t.cross(th_).normalized(); was = -1; p2 = r.randf() * TAU; p3 = r.randf() * TAU
		for i in ss_.size():
			s = ss_[i]; var c := C.at(s); t = C.tan_(s, .4); b = (b - t * b.dot(t)).normalized(); var q := t.cross(b); var x := s / C.L; var R := Limb.thick(T, s); var last := i == ss_.size() - 1; if last and T.cut <= 0.0: R *= .62
			var slope: float = Limb.thick(T, minf(s + .3, C.L)) - Limb.thick(T, maxf(s - .3, 0)); slope /= .6; var a := o.v.size(); var tip := pow(.10 + .90 * x, 1.35) * gloss; if T.cut > 0.0 and end - s < .4: tip = maxf(tip, .5)
			own.put(s, c, b, q, R, p2 + x * 2.2, p3 - x * 3.1, .05)
			for j in nt:
				var th := TAU * j / nt; var d := b * cos(th) + q * sin(th); var rho := R * (1.0 + .05 * (.55 * cos(2 * th + p2 + x * 2.2) + .45 * cos(3 * th + p3 - x * 3.1))); var nrm := (d - t * slope).normalized(); var ao := 1.0; var rough := 0.0; var pale := tip
				if s < near + k * 2.2:      # close to where it stands: find where the two skins would have grown into one
					var kk := k * (1.0 + .5 * pow(d.dot(th_), 2)); var r_t := rho; var wa := 0.0; var nh := d
					for it in (6 if fine else 2):
						var y := c + d * rho; var got := host.near(y, T.w + (y - a0).dot(th_)); var dh := got.w; nh = Vector3(got.x, got.y, got.z); var dt := rho - r_t; var h := maxf(kk - absf(dh - dt), 0.0); var w := h * h / (2.0 * kk * kk); wa = w if dt < dh else 1.0 - w
						# where the blend dies away its edge is tucked just under the skin it grows from
						var F := minf(dh, dt) - h * h * h / (6.0 * kk * kk) + .035 * smoothstep(.55, 1.0, dt / kk); rho = clampf(rho - F / maxf(1.0 - wa + wa * d.dot(nh), .22), r_t * .6, r_t + kk * 1.35)
						if absf(F) < .003: break
					nrm = (nrm * (1.0 - wa) + nh * wa).normalized(); pale = lerpf(tip, host_tip, wa); rough = rough_h * wa; ao = lerpf(1.0, .72, clampf(wa * 1.6, 0, 1))
				o.add(c + d * rho, nrm, ao, pale, rough)
			if was >= 0: o.quads(was, a, nt)
			was = a
			if last: o.add(c + t * (R * .7 if T.cut <= 0.0 else R * .12), t, 1.0, tip if T.cut <= 0.0 else .72, 0.0, 1.0 if T.cut > 0.0 else 0.0); o.cap(a, o.v.size() - 1, nt)

## The outermost points of a rack from the head joint, for how his head comes to rest on the ground
static func points(p: Dictionary, foot: Vector3, scale: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for k in 2:
		var L: Limb = limbs(p)[k]; var f := 1.0 if k == 0 else -1.0; var put := func(q: Vector3) -> void: o.append(Vector3((q.x * .01 * scale + foot.x) * f, q.y * .01 * scale + foot.y, q.z * .01 * scale + foot.z))
		for x in [.3, .5, .7, .85, 1.0]: put.call(L.B.at(L.beam * x))
		for T in L.tines: put.call(T.C.at(T.end))
	return o
