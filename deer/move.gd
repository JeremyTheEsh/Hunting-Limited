extends RefCounted
## How a whitetail moves. The world says where he is, which way he faces, how fast he is going and what his head is doing; his body
## works out the rest. Planted feet never move over the ground: the legs are solved to them, whatever the trunk does.
## Everything in here is in his own full size space (metres for a grown buck, a fawn's numbers are scaled on the way in and out) and he
## faces +z with his left side toward +x. body.gd turns him round to face -Z and draws him at his true size.
## Nothing in here touches the scene, so it can run on any thread.
const Gait := preload("res://deer/gait.gd")
const D := PI / 180.0
const PIV := -0.21                                # the spot the world moves him by, under his ribs
enum {ROOT, PELVIS, SPINE, CHEST, NECK1, NECK2, NECK3, NECK4, HEAD, JAW, EAR_L, EART_L, EAR_R, EART_R, TAIL1, TAIL2, TAIL3, SCAP_L, HUM_L, RAD_L, CAN_L, PASF_L, HOFF_L, SCAP_R, HUM_R, RAD_R, CAN_R, PASF_R, HOFF_R, FEM_L, TIB_L, MET_L, PASH_L, HOFH_L, FEM_R, TIB_R, MET_R, PASH_R, HOFH_R, BONES}
const PARENT := [-1, 0, 0, 2, 3, 4, 5, 6, 7, 8, 8, 10, 8, 12, 1, 14, 15, 3, 17, 18, 19, 20, 21, 3, 23, 24, 25, 26, 27, 1, 29, 30, 31, 32, 1, 34, 35, 36, 37]
enum {UP, PEER, WALK, NIBBLE, GRAZE, DOWN, TRAIL}      # what his head can be told to do
const WORDS := {"up": UP, "peer": PEER, "walk": WALK, "nibble": NIBBLE, "graze": GRAZE, "down": DOWN, "trail": TRAIL}
enum {FREE, STOP, TROT}                                # how a run ends

## Eases to a goal, exact at any frame rate
class Ease:
	var x: float; var v := 0.0; var w: float
	func _init(x_: float, w_: float) -> void: x = x_; w = w_
	func to(g: float, dt: float, w_ := 0.0) -> float:
		if w_ == 0.0: w_ = w
		var d := x - g; var k := (v + w_ * d) * dt; var e := exp(-w_ * dt); v = (v - w_ * k) * e; x = g + (d + k) * e; return x

## Goes to a goal the way a neck does: sets off and arrives softly in a set time, carries over whatever speed it had, and still follows a goal that shifts on the way
class Glide:
	var x: float; var v := 0.0; var d := 0.0; var w := 0.0; var T := 1.0; var t := 1.0
	func _init(x_: float) -> void: x = x_
	func start(goal: float, T_: float) -> void: d = x - goal; w = v; T = T_; t = 0.0
	func to(goal: float, dt: float) -> float:
		t = minf(T, t + dt); var u := t / T; var u2 := u * u; var u3 := u2 * u; var n := goal + d * (1.0 - u3 * (10.0 - 15.0 * u + 6.0 * u2)) + w * T * (u - u3 * (6.0 - 8.0 * u + 3.0 * u2))
		v = clampf((n - x) / dt, -40.0, 40.0); x = n; return x

# =====================================================================================================================================
## One leg
class Leg:
	var i := 0; var front := true; var side := 0; var s := 1.0; var at := 0      # at: its first bone
	var L0 := 0.0; var L1 := 0.0; var L2 := 0.0; var full := 0.0; var t1 := 0.0; var t2 := 0.0; var m0: Basis; var m1: Basis; var m2: Basis
	var toe: Vector3; var fet: Vector3; var cof: Vector3; var base: Vector3; var cy := 0.0; var cz := 0.0; var fy := 0.0; var fz := 0.0
	var stand := 0.0; var w := Vector3.ZERO; var gy := 0.0; var sl := 0.0; var F := Vector3.ZERO; var fw := Vector3.ZERO; var swing := -1.0; var air := false
	var psi := 0.0; var pas := 0.0; var h := 0.0; var h0 := 0.0; var flex := 0.0; var load_ := 1.0; var tc := 0.0; var k := 0.0; var u := 0.0; var w0 := Vector3.ZERO; var u0 := 0.0; var lay := 0.0
	var e_psi := Ease.new(0, 75); var e_pas := Ease.new(0, 75); var e_flex := Ease.new(0, 75); var e_hz: Ease
	var top := Vector3.ZERO; var body := Vector3.ZERO; var bodied := false; var sync := false; var skip := false; var fresh := false; var step := false; var quick := 0.0; var Ts := 0.4; var th := 0.0; var y0 := 0.0; var hit := 0.0; var late := 0.0
	var join := Vector3.ZERO; var joined := false; var soon := 0.0; var soonS := 0.0; var strain := 0.0; var roll := 0.0; var over := 0.0; var taut := 0.0; var sling := 0.0; var blade := 0.0
	var seen := false; var s_H := 0.0; var s_psi := 0.0; var s_pas := 0.0; var s_fx := 0.0; var a_F := Vector3.ZERO; var a_psi := 0.0; var a_pas := 0.0; var a_fx := 0.0
	var p1 := Vector3.ZERO; var p2 := Vector3.ZERO; var p3 := Vector3.ZERO; var solved := false
	# running
	var dx1 := 0.3; var hop := false; var born := 0; var kk := 0.0; var c0 := 0.0; var p0 := Vector3.ZERO; var toeH := 0.0; var stepping := false; var st_p := Vector3.ZERO; var st_t := 0.0; var st_to := 0.0; var st_psi := 0.0; var st_pas := 0.0
	# folded or limp: the way each bone points then
	var r0 := Vector3.ZERO; var r1 := Vector3.ZERO; var r2 := Vector3.ZERO; var r_pas := 0.0; var r_psi := 0.0; var bend := 0.0
	var tab := PackedFloat32Array(); var tab_lo := 0.0; var tab_hi := 0.0      # a hind leg: how far to unfold it for a length

	func _init(i_: int, J: PackedVector3Array) -> void:
		i = i_; front = i < 2; side = i & 1; s = 1.0 if side == 0 else -1.0; at = [HUM_L, HUM_R, FEM_L, FEM_R][i]; var a := J[at]; var b := J[at + 1]; var c := J[at + 2]; var d := J[at + 3]; var e := J[at + 4]
		L0 = a.distance_to(b); L1 = b.distance_to(c); L2 = c.distance_to(d); full = L0 + L1 + L2; t1 = (a - b).angle_to(c - b); t2 = (b - c).angle_to(d - c)
		m0 = _basis(Vector3.RIGHT, (b - a).normalized()).inverse(); m1 = _basis(Vector3.RIGHT, (c - b).normalized()).inverse(); m2 = _basis(Vector3.RIGHT, (d - c).normalized()).inverse()
		toe = Vector3(d.x, 0, d.z + 0.092); fet = d; cof = e; base = Vector3(d.x, a.y, a.z); cy = cof.y; cz = cof.z - toe.z; fy = fet.y - cof.y; fz = fet.z - cof.z; stand = STANDS[0][i]; e_hz = Ease.new(stand, 9)
		if not front:      # work the hind leg's reach out beforehand
			var n := 160; var ds := PackedFloat32Array(); var last := 0
			for q in n + 1:
				ds.append(_long(-2.2 + 3.1 * q / n))
				if q > 0 and ds[q] > ds[q - 1] + 1e-6: last = q
			tab_lo = ds[0]; tab_hi = ds[last]; var j := 0
			for q in 129:
				var want := lerpf(tab_lo, tab_hi, q / 128.0)
				while j < last - 1 and ds[j + 1] < want: j += 1
				tab.append(-2.2 + 3.1 * (j + clampf((want - ds[j]) / maxf(1e-7, ds[j + 1] - ds[j]), 0, 1)) / n)
			tab.append(tab[128])
	func _long(q: float) -> float:
		var a1 := -(PI - clampf(t1 + q, 50 * D, 170 * D)); var a2 := a1 + PI - clampf(t2 + q * 1.12, 48 * D, 172 * D); return Vector2(L0 + L1 * cos(a1) + L2 * cos(a2), L1 * sin(a1) + L2 * sin(a2)).length()
	static func _basis(x: Vector3, y: Vector3) -> Basis: var z := x.cross(y).normalized(); return Basis(y.cross(z), y, z)

	## how his legs fold under him. y: the height of his shoulder or hip, low: he is lying on this side
	func folded(y: float, low: bool) -> void:
		if front:
			r0 = Vector3(0.10 * s, -0.66, -0.745).normalized(); y += r0.y * L0; r1 = _down(y, 0.050, L1, -0.05 * s, 1.0); y += r1.y * L1; r2 = _down(y, 0.046, L2, -0.17 * s, -1.0); r_pas = 112 * D; r_psi = 136 * D
		elif low:
			r0 = Vector3(0.42 * s, -0.74, 0.52).normalized(); y += r0.y * L0; r1 = _down(y, 0.055, L1, -0.28 * s, -1.0); y += r1.y * L1; r2 = _down(y, 0.045, L2, -0.15 * s, 1.0); r_pas = -66 * D; r_psi = -44 * D
		else:
			r0 = Vector3(0.60 * s, -0.50, 0.63).normalized(); y += r0.y * L0; r1 = _down(y, 0.064, L1, 0.10 * s, -1.0); y += r1.y * L1; r2 = _down(y, 0.050, L2, -0.04 * s, 1.0); r_pas = -66 * D; r_psi = -44 * D
	# a bone of length L from height y that comes to rest at height h, pointing along (ax, az) over the ground
	static func _down(y: float, h: float, L: float, ax: float, az: float) -> Vector3:
		var dy := clampf((h - y) / L, -0.985, 0.7); var c := sqrt(1.0 - dy * dy) / maxf(1e-6, sqrt(ax * ax + az * az)); return Vector3(ax * c, dy, az * c)
	## and how they lie when he is dead on his side. down: 1 when his left side is down, v: the way his belly faces over the ground
	func limp(y: float, down: float, v: Vector3, t: float) -> void:
		var low := s == down; var kick := 0.13 * exp(-t * 1.15) * sin(t * 10.5 + i * 1.9) * (1.0 - exp(-t * 9.0)) if t < 3.2 else 0.0
		var A: Array = ([-44, 16, -14] if low else [-50, 2, -34]) if front else ([16, -50, -10] if low else [27, -40, 6]); var H: Array = ([0.062, 0.046, 0.032] if low else [0.215, 0.118, 0.040]) if front else ([0.082, 0.052, 0.034] if low else [0.215, 0.112, 0.046])
		var q: float = A[0] * D + kick * 0.6; r0 = _down(y, H[0], L0, v.x * cos(q), v.z * cos(q) + sin(q)); y += r0.y * L0
		q = A[1] * D + kick; r1 = _down(y, H[1], L1, v.x * cos(q), v.z * cos(q) + sin(q)); y += r1.y * L1
		q = A[2] * D + kick * 1.3; r2 = _down(y, H[2], L2, v.x * cos(q), v.z * cos(q) + sin(q)); bend = (26.0 if front else 14.0) * D; r_psi = (44.0 if front else 26.0) * D

const STANDS := [[.030, -.045, -.085, .055], [-.050, .035, .070, -.090], [.020, .035, -.095, .020], [-.030, .045, -.030, .060], [.055, -.020, .050, -.100], [.010, -.055, -.060, .085]]      # nobody stands with all four feet square

# =====================================================================================================================================
## Neck and head: how high the mouth goes, where he looks, and the small things a deer does with both
class Neck:
	const LOWER := [.38, .27, .20, .15]; const FEED := [.577, .269, .135, .019]; const RAISE := [.26, .28, .26, .20]      # how a bend shares out along the neck: lowering it, reaching right down, raising it
	const TURN := [.16, .20, .20, .18, .26]; const CARRY := [.35, .30, .20, .15]; const LEAN := [.62, .38, -.10, -.36]
	const SIDE := Vector3(0, 0.520026, -0.854153)      # leaning the neck sideways swings the head along his left and right
	var a: Mover; var seg: Array[Vector2] = []; var lip := Vector2.ZERO; var stem: Array[Vector2] = []
	var gb := Glide.new(0); var gf := Glide.new(0); var gy := Glide.new(0); var gw := Glide.new(0); var gr := Glide.new(0); var gh := Glide.new(.05); var gs := Glide.new(0)      # bend, slope of the face, turn, lean, tilt; mouth height and sidestep
	var word := UP; var held := 0.0; var sol := 0.0; var pick := 0.0; var tug := 0; var tg := 0.0; var t0 := 0.0; var beats: Array[Dictionary] = []; var beat := {}; var last := ""; var w_b := 0.0; var w_f := -1.0; var w_y := 0.0; var w_w := 0.0; var w_r := 0.0
	var goal := .05; var off := 0.0; var sniff := 0.0; var chew := 0.0; var jaw := 0.0; var n0 := 0.0; var n1 := 0.0; var n2 := 0.0; var n3 := 0.0; var hd := 0.0; var sum := 0.0; var yaw := 0.0; var low := 0.0; var A := 0.0; var P := Vector2.ZERO; var ground := 0.0; var fresh := 0.0; var ran := false; var anew := false
	func _init(a_: Mover) -> void:
		a = a_; var J := a.J; lip = Vector2(a.lips.y, a.lips.z)
		for i in 4: var q := J[NECK1 + i + 1] - J[NECK1 + i]; seg.append(Vector2(q.y, q.z))
		for q: Vector3 in [J[SPINE] - J[ROOT], J[CHEST] - J[SPINE], J[NECK1] - J[CHEST]]: stem.append(Vector2(q.y, q.z))
	# the lips' height, and how far ahead they are, for a neck bent by b with the face at slope f
	func lips_at(b: float, f: float) -> float:
		var an := A; var y := P.x; var m := smoothstep(.45, 1.65, b)
		for i in 4: an += b * (RAISE[i] if b < 0.0 else lerpf(LOWER[i], FEED[i], m)); y += seg[i].x * cos(an) - seg[i].y * sin(an)
		return y + lip.x * cos(f) - lip.y * sin(f)
	# the bend that puts his lips at a height
	func reach(h: float, f: float) -> float:
		var lo := -.45
		if h > .70:      # no higher than he can get his lips: leaning back past that only lowers them again
			var top := -9.0
			for i in 5: var q := -.45 + .15 * i; var y := lips_at(q, f); if y > top: top = y; lo = q
			var over := h - top + .10; if over > 0.0: h = top - .10 + .06 * (1.0 - exp(-over / .06))
		elif h < .45: var under := lips_at(2.05, f) + .06 - h; if under > 0.0: h += under - .05 * (1.0 - exp(-under / .05))
		var b := clampf(sol, lo, 2.15)
		for i in (12 if anew else 3):
			var y1 := lips_at(b, f) - h; var k := (lips_at(b + .03, f) - h - y1) / .03; var nb := clampf(b - clampf(y1 / minf(k, -.12), -.5, .5), lo, 2.15)
			if absf(nb - b) < 1e-6: b = nb; break
			b = nb
		sol = b; return b

	# ---- what he is told to do with it
	func say(to: int) -> void:
		if to == word: return
		var was := word; word = to; var deep := was == GRAZE or was == DOWN; var T := (.62 if deep else .5) if to == UP or to == PEER else (.85 if to == WALK else (1.15 if to == GRAZE or to == DOWN else (.6 if to == TRAIL else .9)))
		beats.clear(); beat = {}; tug = 0; tg = 0.0; off = 0.0; pick = .5 if to == NIBBLE else .8
		if to >= NIBBLE:
			_spot(true)
			if was < NIBBLE: gh.x = goal; gh.v = 0.0; gs.x = 0.0
		fresh = T
	func _spot(first := false) -> void:
		match word:
			GRAZE: goal = .042 + a.R() * .012; off = (a.R() - .5) * .62
			DOWN: goal = .05 + a.R() * .05 if a.R() < .55 else .13 + a.R() * .14; off = (a.R() - .5) * .50
			NIBBLE: goal = lerpf(.42, 1.52, clampf(a.nib + (a.R() - .5) * .22, 0, 1)); off = (a.R() - .5) * .46
			TRAIL: goal = 0.0; off = (a.R() - .5) * .16
		if not first: gh.start(goal, .38 + a.R() * .3); gs.start(off, .38 + a.R() * .35)
	func _r(x: float, y: float) -> float: return x + (y - x) * a.R()
	func _tall(o := {}) -> Dictionary: var q := {"b": _r(-27, -17), "f": _r(-3, 3), "y": _r(-.09, .09), "w": _r(-.055, .055), "r": _r(-2, 2), "T": _r(.32, .48), "hold": _r(.25, 1.0)}; q.merge(o, true); return q
	func _dip(o := {}) -> Dictionary: var q := {"b": _r(42, 66), "f": _r(0, 9), "y": _r(-.10, .10), "w": _r(-.05, .05), "r": 0.0, "T": _r(.34, .52), "hold": _r(.06, .55)}; q.merge(o, true); return q
	## The careful look, taken from film of a doe trying to make something out: up tall, a dip, up again somewhere else, a lean, a sniff,
	## a glance behind. She seldom holds one pose for two seconds together, and her ears never both rest.
	func _next_beat(k := "") -> void:
		var side := 1.0 if a.R() < .5 else -1.0; var kinds := [["tall", 1.5], ["dip", 3.6], ["bob", 1.5], ["weave", 2.0], ["reach", 1.8], ["away", 1.7], ["feign", 1.2], ["tilt", .8], ["paw", 1.1]].filter(func(q): return q[0] != last)
		var all_ := 0.0
		for q in kinds: all_ += q[1]
		if k == "":
			var x := a.R() * all_; k = kinds[0][0]
			for q in kinds:
				x -= q[1]
				if x <= 0.0: k = q[0]; break
		last = k; var v := .11 * side
		match k:
			"tall": beats.append(_tall({"hold": _r(1.0, 2.3)}))                                  # stock still
			"dip":
				beats.append(_dip()); beats.append(_tall({"w": v, "y": -v * .9}))                # down, and up again a little to one side
				if a.R() < .45: beats.append(_dip({"b": _r(26, 48), "T": _r(.28, .4), "hold": _r(.04, .25)})); beats.append(_tall({"w": -v * _r(.3, 1), "y": v * .6}))
			"bob":
				for i in (2 if a.R() < .5 else 3): beats.append({"b": _r(8, 24), "f": _r(5, 14), "y": 0.0, "w": 0.0, "r": 0.0, "T": _r(.2, .26), "hold": .01}); beats.append(_tall({"T": _r(.22, .28), "hold": _r(.03, .12)}))
				beats.append(_tall({"hold": _r(.4, 1.2)}))
			"weave":      # side to side, to judge how far off it is
				var w := _r(.10, .16); beats.append(_tall({"w": side * w, "r": side * _r(5, 10), "y": -side * w * .6, "T": _r(.42, .62), "hold": _r(.12, .6)})); beats.append(_tall({"w": -side * w * _r(.8, 1.1), "r": -side * _r(4, 9), "y": side * w * .6, "T": _r(.55, .85), "hold": _r(.15, .7)})); beats.append(_tall({"w": 0.0}))
			"reach": beats.append({"b": _r(50, 62), "f": _r(-12, -4), "y": _r(-.05, .05), "w": _r(-.05, .05), "r": 0.0, "T": _r(.55, .85), "hold": _r(.7, 1.7), "sniff": 1}); beats.append(_tall({"T": _r(.38, .55)}))      # neck out, trying the air
			"away": beats.append(_tall({"y": side * _r(.8, 1.75), "w": 0.0, "T": _r(.3, .46), "hold": _r(.3, 1.1)})); beats.append(_tall({"T": _r(.24, .36), "hold": _r(.5, 1.3)}))      # a quick look behind, and back
			"feign": beats.append({"mouth": _r(.09, .22), "f": 50.0, "y": _r(-.25, .25), "w": 0.0, "r": 0.0, "T": _r(.40, .52), "hold": _r(.5, 1.3), "tail": 1}); beats.append(_tall({"T": _r(.40, .7), "hold": _r(.6, 1.5), "tail": 1}))      # makes as if to feed, to see what it does
			"paw": beats.append(_tall({"hold": _r(1.4, 2.4), "paw": 1}))                         # one foot comes up and waits
			_: beats.append(_tall({"r": side * _r(10, 17), "y": side * .08, "T": _r(.28, .42), "hold": _r(.4, 1.1)})); beats.append(_tall({"hold": _r(.3, .8)}))

	## A and P: how far the chest is tipped, nose down, and where the root of the neck is, up and ahead
	func update(dt: float, run: bool, run_b: float, run_f: float, idle: bool, nod: float, low_: float, cud_: bool, pant: float) -> void:
		var t := a.time; var w := word; var T := 0.0; sniff = 0.0
		if fresh > 0.0: T = fresh; fresh = 0.0
		if run != ran: ran = run; T = maxf(T, .34)
		anew = T > 0.0
		# turning to look: he picks a spot and holds it until what he is watching has moved on
		var lim := 1.95 if w == UP or w == PEER else 1.2; var aim := 0.0 if run or w >= GRAZE else clampf(a.look_to, -lim, lim) * (.3 if w == NIBBLE else 1.0); var band := .05 if w == PEER else (.34 if idle else .12); var turned := 0.0
		if absf(aim - held) > band or T > 0.0: var d := absf(aim - held); held = aim; turned = .22 + .22 * sqrt(d) if w == PEER else .34 + .5 * sqrt(d)
		if run: w_b = run_b; w_f = run_f; w_y = 0.0; w_w = 0.0; w_r = 0.0
		elif w == PEER:
			if beat.is_empty(): _take(); T = maxf(T, beat.T); turned = maxf(turned, T)
			else:
				beat.t += dt
				if beat.t > beat.T + beat.hold: _take(); T = beat.T; turned = maxf(turned, T)
			w_f = beat.f * D; w_b = reach(beat.mouth + ground, w_f) if beat.has("mouth") else beat.b * D
			if beat.has("sniff") and beat.t > beat.T * .8: sniff = 1.0; w_f += .022 * sin(t * 21) * maxf(0, sin(t * 2.3))
		elif w >= NIBBLE:
			pick -= dt
			if pick < 0.0:
				if w != TRAIL:
					if tug == 0 and (w != DOWN or a.R() < .4): tug = 1; pick = .30 if w == NIBBLE else .16; t0 = t
					else: tug = 0; _spot(); pick = .9 + a.R() * 2.4 if w == NIBBLE else .55 + a.R() * 1.0
				else: _spot(); pick = .8 + a.R() * 1.8
			var H := gh.to(goal, dt); var S := gs.to(off, dt); var v := a.v
			if w == TRAIL:
				var near := maxf(0, sin(t * .83) + sin(t * .31 + 2) - .75) / 1.25; var h := lerpf(lerpf(.62, .30, near), .80, smoothstep(1.2, 3.2, v)); w_f = lerpf(lerpf(8, 24, near), -9, smoothstep(1.4, 3.4, v)) * D; w_b = reach(h + ground, w_f); w_y = S + .05 * sin(t * 2.1) * smoothstep(3, 1, v); sniff = smoothstep(3, 1.2, v)
			else:
				w_f = (lerpf(46, -15, smoothstep(.35, 1.45, H)) if w == NIBBLE else lerpf(61, 48, smoothstep(.06, .28, H))) * D; w_b = reach(H + ground, w_f); w_y = S
				var sg := 1.0 if S == 0.0 else signf(S)
				if w != NIBBLE: tg += (tug - tg) * minf(1, dt * 20); w_f -= .10 * tg; w_y += .05 * tg * sg      # a tug at the grass
				elif tug: var q := pow(sin(PI * clampf((t - t0) / .30, 0, 1)), 2); w_b -= .10 * q; w_f += .16 * q; w_y += .09 * q * sg
			w_w = 0.0; w_r = S * .35 if w == NIBBLE else S * .12
		elif w == WALK: w_b = low_ * D; w_f = 6 * D; w_y = 0.0; w_w = 0.0; w_r = 0.0
		else: w_b = low_ * D + .025 * sin(t * .31) + .015 * sin(t * .83 + 1); w_f = -.01 + .02 * sin(t * .47 + 2); w_y = .05 * sin(t * .39); w_w = 0.0; w_r = 0.0
		if T > 0.0: gb.start(w_b, T); gf.start(w_f, T); gw.start(w_w, T); gr.start(w_r, T)
		if T > 0.0 or turned > 0.0: gy.start(held + w_y, maxf(T, turned))
		var b := gb.to(w_b, dt) + nod; var f := gf.to(w_f, dt); yaw = gy.to(held + w_y, dt); gw.to(w_w, dt); gr.to(w_r, dt)
		if b < 0.0: n0 = b * .26; n1 = b * .28; n2 = b * .26; n3 = b * .20
		else: var m := smoothstep(.45, 1.65, b); n0 = b * lerpf(.38, .577, m); n1 = b * lerpf(.27, .269, m); n2 = b * lerpf(.20, .135, m); n3 = b * lerpf(.15, .019, m)
		hd = f - (A + n0 + n1 + n2 + n3); sum = b; low = smoothstep(.35, 1.4, b)
		# jaw: grazing bites come steady; browse is chewed between pulls; a deer at rest works its cud and swallows now and then
		var bite := 1.0 if w == GRAZE else ((.4 if tug else .9) if w == NIBBLE else (.5 if w == DOWN else 0.0)); var cud := smoothstep(-.75, -.5, sin(t * .13 + a.odd)) * .75 if cud_ else 0.0; var amt := maxf(maxf(bite, cud), pant); jaw += dt * TAU * (1.7 if bite > 0.0 else (1.15 if cud > 0.0 else 1.5)); chew += (amt - chew) * minf(1, dt * 4)
	## One piece of it now, whatever he was in the middle of
	func ask(k: String) -> void: beats.clear(); _next_beat(k); if not beat.is_empty(): beat.t = 1e9
	func _take() -> void:
		if beats.is_empty(): _next_beat()
		beat = beats.pop_front(); beat["t"] = 0.0; anew = true; w_w = beat.w; w_r = beat.r * D; w_y = beat.y
		if beat.has("tail"): a.flick()
		if beat.has("paw"): a.paw(beat.hold)
	## Set the bones. yaw_, roll_: what the neck takes up of the chest's own swing
	func apply(yaw_: float, roll_: float) -> void:
		var G := a.G; var J := a.J; var up := 1.0 - low * .75; var lean := atan(gw.x / .36); var t := G[CHEST]; var y := yaw / .95; var z := -yaw * .025 * up
		var n := [n0, n1, n2, n3]
		for i in 4:
			var b := Basis.from_euler(Vector3(n[i], y * TURN[i] + yaw_ * CARRY[i], z + roll_ * CARRY[i]))
			if lean != 0.0: b = b * Basis(SIDE, lean * LEAN[i])
			if a.fell: b = b * Basis(SIDE, a.f_droop * [.50, .32, .18, 0.0][i])
			t = t * Transform3D(b, J[NECK1 + i] - J[PARENT[NECK1 + i]]); G[NECK1 + i] = t
		var hb := Basis.from_euler(Vector3(hd, y * TURN[4], gr.x - yaw * .04 * up))
		if lean != 0.0: hb = hb * Basis(SIDE, -lean * .5)
		if a.fell: hb = hb * Basis(a.nose_dir, a.f_tilt)
		G[HEAD] = t * Transform3D(hb, J[HEAD] - J[NECK4]); G[JAW] = G[HEAD] * Transform3D(Basis.from_euler(Vector3(chew * (.02 + .075 * (.5 + .5 * sin(jaw))), chew * .055 * sin(jaw + 1.2), 0)), J[JAW] - J[HEAD])

# =====================================================================================================================================
## Running. Footfall order, stance times, body pitch and hoof paths were measured frame by frame from slow-motion film of wild
## whitetails; the time in the air is worked out from gravity.
class Run:
	enum {LAUNCH, GATHER, RISE, KICK, ON, SLOW, PLANT}      # from a stand or walk; from a trot; straight out of his bed; with an arrow in him; running on; slowing; feet dug in
	const GRAV := 9.81
	# Swing paths, sampled evenly from lift-off to landing: the fetlock's place from the hip (or shoulder) in cm, c the bend of the knee and
	# d the fold of the toes in degrees. "low" is a level lope, "high" a full bound, "kick" both hind feet lashing out behind him
	const HL_X := [-31, -33.8, -34.2, -30.6, -22, -12.2, -3.5, 5.1, 16.2, 24.5, 32.9, 34.8, 33]; const HL_Y := [-56.7, -50.5, -45.5, -43.5, -46.5, -49.3, -51, -52.3, -53.8, -57.6, -62.5, -66.4, -68.8]; const HL_D := [45, 58, 63, 64, 68, 80, 83, 73, 64, 54, 32, 24, 33]
	const HK_X := [-12, -27, -46, -62, -70, -68, -56, -39, -19, 3, 21, 32, 33.7]; const HK_Y := [-70, -65, -54, -40, -29, -25, -29, -37, -45, -52, -58.5, -64, -67.9]; const HK_D := [45, 48, 36, 20, 12, 20, 42, 64, 78, 76, 60, 41, 33]
	const HH_X := [-45.6, -54.9, -55.2, -50.2, -46.7, -44.2, -38.4, -34.6, -28.5, -17.5, 1.5, 25.5, 33.7]; const HH_Y := [-68.3, -58, -49.5, -45, -41.5, -38.5, -37, -39, -43, -48.5, -54, -61, -67.9]; const HH_D := [45, 60, 67, 72, 77, 82, 86, 88, 87, 82, 66, 42, 33]
	const FL_X := [-47.5, -45.1, -39, -30.5, -21.3, -11, -1.4, 6.8, 14.9, 23.9, 31.2, 34, 31.5]; const FL_Y := [-47.9, -45, -43.3, -43, -44.6, -46.6, -46.4, -45.1, -44.7, -46.3, -49.5, -53.8, -58.9]; const FL_C := [8, 45, 62, 69, 67, 66, 68, 73, 72, 55, 29, 7, 0]; const FL_D := [45, 57, 54, 56, 65, 76, 83, 85, 81, 68, 45, 33, 32]
	const FH_X := [-36.9, -27.4, -9, 9.9, 20.1, 25.5, 29.5, 32, 33.5, 33.5, 32.3, 27.7, 16.6]; const FH_Y := [-42, -47, -47.1, -41.7, -32, -25.8, -21.4, -19.4, -20.6, -26.1, -36.5, -49.1, -58.1]; const FH_C := [8, 52, 74, 94, 99, 95, 90, 88, 86, 76, 47, 16, 3]; const FH_D := [45, 60, 68, 72, 73, 74, 74, 72, 68, 60, 46, 35, 32]
	const SEQ_FLAG := [.10, .92, .16, 1.0, .12, .22, .84]; const SEQ := [.06, .15, .05, .20, .08, .12, .05]
	const LATE := [0.0, .040, .36, .42]
	static var _p := {}
	static func _path(q: Array) -> PackedFloat32Array: return PackedFloat32Array(q)
	static var low_h := [_path(HL_X), _path(HL_Y), _path(HL_D)]; static var kick_h := [_path(HK_X), _path(HK_Y), _path(HK_D)]; static var high_h := [_path(HH_X), _path(HH_Y), _path(HH_D)]
	static var low_f := [_path(FL_X), _path(FL_Y), _path(FL_D), _path(FL_C)]; static var high_f := [_path(FH_X), _path(FH_Y), _path(FH_D), _path(FH_C)]
	static func _on(a: PackedFloat32Array, u: float) -> float:
		var f := clampf(u, 0, 1) * 12.0; var i := mini(11, int(f)); var t := f - i; var q0 := a[maxi(0, i - 1)]; var q1 := a[i]; var q2 := a[i + 1]; var q3 := a[mini(12, i + 2)]
		return .5 * (2.0 * q1 + (q2 - q0) * t + (2.0 * q0 - 5.0 * q1 + 4.0 * q2 - q3) * t * t + (3.0 * q1 - q0 - 3.0 * q2 + q3) * t * t * t)
	# where the fetlock sits from the tip of the toe, up and ahead, for a hoof rolled by psi and a pastern at pas
	const CY := .044; const CZ := -.053; const FY := .062; const FZ := -.039
	static func foot(psi: float, pas: float) -> Vector2: return Vector2(CY * cos(psi) - CZ * sin(psi) + FY * cos(pas) - FZ * sin(pas), CY * sin(psi) + CZ * cos(psi) + FY * sin(pas) + FZ * cos(pas))
	static var LAND := foot(0, -.30)

	var a: Mover; var lead := 1.0; var idx := [2, 3, 1, 0]; var n := 0; var t := 0.0; var done := FREE; var fx := 2.0; var hs := .5; var rock := 1.0; var c_y := 0.0; var c_v := 0.0; var c_p := 0.0; var c_w := 0.0
	# the stride he is in: when each foot (first and second hind, first and second fore) comes down and leaves, and the keys of the body's rise and tilt
	var kind := ON; var h := 0.0; var v0 := 0.0; var v1 := 0.0; var on := [NAN, NAN, NAN, NAN]; var off := [NAN, NAN, NAN, NAN]; var off2 := [NAN, NAN, NAN, NAN]; var again := false; var T := 1.0; var toff := NAN; var fl := NAN; var dxF := .3; var dxF2 := NAN; var dxH := .4; var kicked := false; var keys: Array[PackedFloat32Array] = []; var flexes := PackedVector2Array()
	var y := 0.0; var p := 0.0; var bend := 0.0; var hgt := .5; var vy := 0.0

	func _init(a_: Mover, how: int) -> void:
		a = a_; lead = 1.0 if a.R() < .5 else -1.0; idx = [2, 3, 1, 0] if lead > 0 else [3, 2, 0, 1]
		var s := a.root_state(); rock = 1.0 / a.short; c_y = s.x; c_v = 0.0 if how == RISE else s.y; c_p = s.z / rock; c_w = 0.0 if how == RISE else s.w / rock; begin(how)
		for r in 4:
			var g: Leg = a.legs[idx[r]]; var hind := r < 2; g.k = .4; g.air = false; g.dx1 = .34 if hind else .3; g.hop = false; g.born = 0; g.stepping = false; g.u0 = 0.0; g.kk = 0.0
			var F := a.fetlock(g); var b := a.neutral(g); var ahead := F.z - g.fet.z; var up := g.swing >= 0.0 or g.seen and g.s_H > .01
			if how == GATHER:
				if hind: _loose(g, F, b, .50); g.born = n
				elif up: _loose(g, F, b, .14); g.born = n
			elif how == KICK:
				if not hind and up: _step(g, r, F, b, .07, -.10)
				elif hind and up: _loose(g, F, b, .04); g.kk = 1.0; g.born = n
			elif hind:
				if up or how == RISE or ahead < -.12 or ahead > .22: _step(g, r, F, b, .10 if r == 0 else .125, .02)      # a hind foot out of place steps under him before he springs
			elif up or how == RISE: _loose(g, F, b, .10); off[r] = off2[r]; g.hop = true
			g.swing = -1.0
	func _loose(g: Leg, F: Vector3, b: Vector2, u: float) -> void:
		g.air = true
		if g.seen: g.psi = g.s_psi; g.pas = g.s_pas; g.flex = g.s_fx
		g.F = F; g.p0 = Vector3(F.x - g.base.x, F.y - b.x, F.z - b.y); g.u = u; g.u0 = u; g.c0 = g.flex / D
	func _step(g: Leg, r: int, F: Vector3, b: Vector2, at_: float, to: float) -> void: g.air = true; g.F = F; g.stepping = true; g.st_p = Vector3(F.x - g.base.x, F.y - b.x, F.z - b.y); g.st_t = at_; g.st_to = to; g.st_psi = g.psi; g.st_pas = g.pas; on[r] = at_

	# ---- one stride, from the landing of the first hind foot to the next
	func begin(what: int) -> void:
		var W := a.want; var free := is_nan(W); var A := clampf(a.acc, -9, 15); var spring := what == LAUNCH or what == RISE; var out := a.word == TRAIL; kind = what; v0 = a.v
		# how high: with his flag up he mixes level lopes with great bounds; chasing, or hurt, he runs flat
		if spring: h = .50 if a.flag else .20
		elif what == PLANT or what == GATHER: h = 0.0
		elif what == KICK: h = .1
		elif what == ON: h = .02 + a.R() * .07 if out else clampf((SEQ_FLAG if a.flag else SEQ)[posmod(n - 1, 7)] + (a.R() - .5) * (.12 if a.flag else .05), .03, 1.05) * (1.0 - .6 * smoothstep(1, 3, absf(a.turn)))
		else: h = .08 if v0 > 4.4 else .20
		# and how fast he will be going at the end of it: what he was asked for, or a guess from how his speed is changing
		if free: v1 = maxf(.3, v0 + A * (.50 if spring else (.15 if what == GATHER else .34)))
		elif spring or what == KICK: v1 = minf(W, maxf(lerpf(3.7, 4.7, smoothstep(6.2, 9, W)), v0))
		elif what == GATHER: v1 = v0 + clampf(W - v0, 0, .5)
		elif what == PLANT: v1 = minf(1.45, v0)
		elif what == ON: v1 = v0 + clampf(W * (.96 + .08 * a.R()) - v0, -1.6, lerpf(1.6, 2.3, smoothstep(6.2, 9, W)))
		else: v1 = maxf(minf(W, v0), maxf(3.7, v0 * .66) if v0 > 4.4 else minf(2.65, v0))
		var vm := maxf(1.9, (v0 + v1) / 2.0); var reach := clampf(pow(vm / 6.0, .42), .62, 1.04); var tf := lerpf(.085, .40, pow(h, .92)) * (.8 if what == SLOW else 1.0)
		var pTo := lerpf(11.5, 28, h); var pFl := lerpf(-8, -25, h); var pFt := lerpf(-8, -13, h); var pHl := lerpf(0, -5, h); var yTo := lerpf(.010, .122, h); var yFl := lerpf(-.052, .092, h); var yFt := lerpf(-.018, -.030, h); var tg := lerpf(.034, .048, h); var vFt := lerpf(-.28, -.55, h)
		on = [NAN, NAN, NAN, NAN]; off = [NAN, NAN, NAN, NAN]; off2 = [NAN, NAN, NAN, NAN]; again = false; kicked = false; toff = NAN; fl = NAN; dxF2 = NAN
		dxF = lerpf(.43, .295, h) * lerpf(.7, 1, reach); dxH = .45 * lerpf(.72, 1, reach); t = 0.0; n += 1; keys = [PackedFloat32Array([0, c_y, c_v, c_p, c_w])]; flexes = PackedVector2Array([Vector2(0, fx)])
		if what == PLANT:                                                        # hind feet dig in, forefeet reach out and hold
			on = [0.0, .052, .215, .285]; T = .30; dxF = .285; dxF2 = .23; _key(.125, -.064, .06, 4.5, 42); _key(.30, -.040, .06, 1.5, -46); flexes.append(Vector2(.16, 5)); flexes.append(Vector2(.30, 2)); return
		if what == GATHER:                                                       # from a trot: he pushes off his forefeet and swings both hind feet under him together
			T = .16; off[2] = .02; off[3] = .075; _key(.16, -.004, -.30, -2, 60); flexes.append(Vector2(.16, 11)); return
		if what == KICK:
			kicked = true; toff = .42; T = .50; off = [.055, .080, .245, .29]; for q in [Vector2(.09, 13), Vector2(.25, -7), Vector2(.50, 9)]: flexes.append(q)
			_key(.085, -.052, 0, 2, -90); _key(.25, .030, .15, -23, 10); _key(.37, .020, -.45, -9, 130); _key(.50, -.030, -.30, 4, 45); return
		var o2 := 0.0; var sh := 0.0
		if spring:
			var go := .60; o2 = .32 if what == RISE else minf(.338 - .04 * clampf(v0, 0, 1.2), (sqrt(v0 * v0 + 2.0 * maxf(A, 2) * go) - v0) / maxf(A, 2) if free else go / maxf(.5, v0 + .4167 * (v1 - v0)))
			o2 = maxf(o2, .20); on[0] = -1.0; on[1] = -1.0; off = [o2 - .030, o2, .34 * o2, .43 * o2]
		else: var dh := lerpf(.052, .022, h); sh = lerpf(.74, .79, h) * reach / vm; o2 = dh + sh; on[0] = 0.0; on[1] = dh; off[0] = sh; off[1] = o2
		var f1 := o2 + tf; var vf := maxf(1.9, v1 if spring else lerpf(vm, v1, .5)); var sf := lerpf(.80, .60, h) * reach / vf; var df := lerpf(.074, .046, h); on[2] = f1; on[3] = f1 + df; var f1o := f1 + sf; var f2o := f1 + df + sf * lerpf(.92, .98, h)
		if spring: again = true; off2[2] = f1o; off2[3] = f2o
		else: off[2] = f1o; off[3] = f2o
		T = f2o + tg; toff = o2; fl = f1
		var vTo := (yFl - yTo) / tf + GRAV * tf / 2.0; var w := (pFl - pTo) / tf; var wg := (pHl - pFt) / tg
		if what == LAUNCH and c_y > -.10: _key(.40 * o2, minf(-.055, c_y - .035), .05, minf(c_p, 0) * .4 + 1.5, 70)
		elif what == LAUNCH: _key(.5 * o2, lerpf(c_y, yTo, .46), 1.4, 6, 70)
		elif what == RISE: _key(.5 * o2, lerpf(c_y, yTo, .46), 2.1, 9, 60)
		_key(o2, yTo, vTo, pTo, w); _key(f1, yFl, vTo - GRAV * tf, pFl, w); _key(f2o, yFt, vFt, pFt, wg); _key(T, yFt + vFt * tg - GRAV * tg * tg / 2.0, vFt - GRAV * tg, pHl, wg)
		var b := .75 + .45 * h; for q in [Vector2(o2 * .35, 8 * b), Vector2(o2 * 1.12, -6 * b), Vector2((o2 + f1) / 2.0, -9 * b), Vector2(f1, -6 * b), Vector2(f2o, 9 * b), Vector2(T, 11 * b)]: flexes.append(q)
	func _key(at_: float, y_: float, v_: float, p_: float, w_: float) -> void: keys.append(PackedFloat32Array([at_, y_, v_, p_, w_]))
	## height, its rate, tilt (nose up, degrees) and its rate, at a time in this stride
	func plain(q: float) -> Vector4:
		var i := 0; var m := keys.size() - 2
		while i < m and q > keys[i + 1][0]: i += 1
		var A := keys[i]; var B := keys[i + 1]; var L := maxf(1e-4, B[0] - A[0]); var s := clampf((q - A[0]) / L, 0, 1); var s2 := s * s; var s3 := s2 * s
		var c1 := 2.0 * s3 - 3.0 * s2 + 1.0; var c2 := (s3 - 2.0 * s2 + s) * L; var c3 := 3.0 * s2 - 2.0 * s3; var c4 := (s3 - s2) * L; var d1 := (6.0 * s2 - 6.0 * s) / L; var d2 := 3.0 * s2 - 4.0 * s + 1.0; var d4 := 3.0 * s2 - 2.0 * s
		return Vector4(c1 * A[1] + c2 * A[2] + c3 * B[1] + c4 * B[2], d1 * (A[1] - B[1]) + d2 * A[2] + d4 * B[2], c1 * A[3] + c2 * A[4] + c3 * B[3] + c4 * B[4], d1 * (A[3] - B[3]) + d2 * A[4] + d4 * B[4])
	func rocked(q: float) -> Vector4: var b := plain(q); b.z *= rock; b.w *= rock; return b
	# one unbroken curve through the bend of the back, never overshooting its turning points
	func _slope(i: int) -> float:
		if i == 0 or i == flexes.size() - 1: return 0.0
		var q := (flexes[i].y - flexes[i - 1].y) / (flexes[i].x - flexes[i - 1].x); var r := (flexes[i + 1].y - flexes[i].y) / (flexes[i + 1].x - flexes[i].x); return 0.0 if q * r <= 0.0 else 2.0 * q * r / (q + r)
	func _flex_at(q: float) -> float:
		var i := 0; var m := flexes.size() - 2
		while i < m and q > flexes[i + 1].x: i += 1
		var L := flexes[i + 1].x - flexes[i].x; var u := clampf((q - flexes[i].x) / L, 0, 1); var u2 := u * u; var u3 := u2 * u; return (2.0 * u3 - 3.0 * u2 + 1.0) * flexes[i].y + (u3 - 2.0 * u2 + u) * L * _slope(i) + (3.0 * u2 - 2.0 * u3) * flexes[i + 1].y + (u3 - u2) * L * _slope(i + 1)
	## the speed his legs mean to have him at, dt from now: he gains it while his feet are down
	func plan(dt: float) -> float:
		var q := t + dt
		if not is_nan(toff) and (kind == LAUNCH or kind == RISE or kind == KICK): var s := clampf(q / toff, 0, 1); return lerpf(v0, v1, s * s * (2.0 - s))
		return lerpf(v0, v1, smoothstep(0, 1, q / T))

	func go(dt: float) -> void:
		t += dt
		if t >= T:                                                               # stride over: choose the next one
			var late := t - T; var v := a.v; var W := a.want; var A := a.acc; var free := is_nan(W); var c := plain(T); c_y = c.x; c_v = c.y; c_p = c.z; c_w = c.w
			var halt := (v < .3 or A < -2.5 and v / -A < .60) if free else W < .5; var easy := (A < 1 and v < 4.3 or v < 3.2) if free else W < 4.5; var on_ := kind == GATHER or kind == KICK
			if kind == PLANT or halt and v < .8: done = STOP
			elif halt: begin(SLOW if v > 3.1 else PLANT)
			elif easy and not on_:
				if v > 4.5: begin(SLOW)
				else: done = TROT
			else: begin(ON)
			t = T if done != FREE else late
		var b := rocked(t); y = b.x; vy = b.y; p = b.z; fx = _flex_at(t); bend = fx; hs += ((0.0 if kind == PLANT else h) - hs) * minf(1, dt * 7); hgt = hs

	# ---- feet: planted hooves stay put, the rest follow the filmed paths. Heights are from the ground under each hoof
	func _down(g: Leg, z: float) -> void:
		var toe_ := z - LAND.y; var y_ := a.gl(g.base.x, toe_); var to := a.within(g, g.base.x, y_, toe_)
		if is_nan(to):
			if g.late == 0.0: g.late = a.time
			if a.time - g.late < .12: g.u = .998; return
		g.late = 0.0; g.air = false; g.stepping = false; g.psi = 0.0; g.pas = -.30; a.set_down(g, a.to_world(Vector3(g.base.x, 0, toe_ - .05 if is_nan(to) else to))); g.hit = a.time; g.soon = 0.0; g.strain = 0.0; g.soonS = 0.0; a.landed(g, 1.0)
	func feet(dt: float) -> void:
		for r in 4:
			var g: Leg = a.legs[idx[r]]; var hind := r < 2; var b := a.neutral(g); var on_: float = on[r]; var off_: float = off[r]
			if not g.air:
				var go_ := g.soonS > .95 and kind != PLANT and a.time - g.hit > .03
				if not go_ and not is_nan(off_) and g.born != n: go_ = t >= off_ or g.soon > .968 and off_ - t < minf(.09, .45 * (off_ - (0.0 if is_nan(on_) else maxf(0, on_)))) and g.solved and g.p3.z < g.top.z
				if go_:                                                          # lift off, on time or when the leg is about to run out of reach
					var F := a.fetlock(g); g.air = true; g.u = 0.0; g.u0 = 0.0; g.stepping = false; g.p0 = Vector3(F.x - g.base.x, F.y - b.x, F.z - b.y); g.c0 = g.flex / D; g.born = n; g.kk = 1.0 if kicked and hind else 0.0
					if again and not hind and not g.hop: g.hop = true; off[r] = off2[r]; g.born = n - 1
			if g.air and g.stepping:
				var q := clampf(t / g.st_t, 0, 1); var e := q * q * (3.0 - 2.0 * q); var bl := a.neutral_at(g, rocked(g.st_t)); var fz_ := lerpf(g.st_p.z, g.st_to + LAND.y, e); var fy_ := lerpf(g.st_p.y, LAND.x - bl.x, e) + .055 * sin(PI * q)
				g.psi = lerpf(g.st_psi, 0, e) + .55 * sin(PI * q) * (1.0 - q); g.pas = lerpf(g.st_pas, -.30, e) + .4 * sin(PI * q) * (1.0 - q); g.load_ = 0.0; g.u = q; var o := foot(g.psi, g.pas).x; var low := b.x + fy_ - o
				if low < 0.0: fy_ -= low
				var z := b.y + fz_; var x_ := g.base.x + g.st_p.x * (1.0 - e); g.F = Vector3(x_, b.x + fy_ + a.gl(x_, z), z); g.toeH = maxf(0, b.x + fy_ - o)
				if t >= g.st_t: _down(g, z)
			elif g.air:
				var land_: float = T + LATE[r] if g.born == n else (T if is_nan(on_) else on_); var rem := land_ - t
				g.u = clampf(g.u + dt * (1.0 - g.u) / maxf(rem + dt, dt), 0, 1); g.k += (clampf(0.0 if kind == PLANT else h, 0, 1) - g.k) * minf(1, dt * 9)
				var u := g.u; var k := g.k; var s0 := 1.0 - smoothstep(g.u0, g.u0 + .42, u); var s1 := smoothstep(.50, 1, u); var lo: Array = low_h if hind else low_f; var hi: Array = high_h if hind else high_f
				if hind and g.kk > 0.0: lo = kick_h; hi = kick_h
				g.dx1 += ((dxH if hind else (dxF2 if r == 3 and not is_nan(dxF2) else dxF)) - g.dx1) * minf(1, dt * 12)
				var hit := rocked(minf(land_, T)); var bl := a.neutral_at(g, hit); var x1 := g.dx1 + LAND.y; var y1 := LAND.x - bl.x; var mx := lerpf(_on(lo[0], u), _on(hi[0], u), k); var my := lerpf(_on(lo[1], u), _on(hi[1], u), k); var md := lerpf(_on(lo[2], u), _on(hi[2], u), k)
				var x := mx / 100.0; var yy := my / 100.0
				if s0 > 0.0: x += (g.p0.z - lerpf(_on(lo[0], g.u0), _on(hi[0], g.u0), k) / 100.0) * s0; yy += (g.p0.y - lerpf(_on(lo[1], g.u0), _on(hi[1], g.u0), k) / 100.0) * s0
				if s1 > 0.0: x += (x1 - lerpf(lo[0][12], hi[0][12], k) / 100.0) * s1; yy += (y1 - lerpf(lo[1][12], hi[1][12], k) / 100.0) * s1
				var d := md * D; var near := smoothstep(.84, 1, u); var e := 1.0 - exp(-dt * 34); if near > .02: e = maxf(e, near)
				g.psi += (lerpf(g.tc + d, 0, near) - g.psi) * e; g.pas += (lerpf(g.tc + d * .5, -.30, near) - g.pas) * e
				if not hind: g.flex = clampf(lerpf(_on(lo[3], u), _on(hi[3], u), k) + (g.c0 - lerpf(_on(lo[3], g.u0), _on(hi[3], g.u0), k)) * s0, 0, 128) * D
				var o := foot(g.psi, g.pas).x; var low := b.x + yy - o; var floor_ := .012 * (1.0 - smoothstep(.9, 1, u)) * smoothstep(0, .1, u)
				if low < floor_: yy += floor_ - low                              # never through the ground
				var x_ := g.base.x + g.p0.x * s0 + g.s * (.012 if hind else -.010) * sin(PI * u); var z := b.y + x; g.F = Vector3(x_, b.x + yy + a.gl(x_, z), z); g.load_ = 0.0; g.toeH = maxf(0, b.x + yy - o)
				if rem <= dt * .5 or u > .9985: _down(g, z)
			if not g.air:
				on_ = on[r]; off_ = off[r]; var from := 0.0 if is_nan(on_) else maxf(on_, 0); var q := 0.0 if g.born == n and hind else (minf(.45, (t - from) / .30) if is_nan(off_) else clampf((t - from) / maxf(.04, off_ - from), 0, 1)); var load_ := sin(PI * clampf(q * 1.04, 0, 1))
				g.psi = smoothstep(.56, 1, q) * (62.0 if hind else 60.0) * D; g.pas = lerpf(-.30, -.12 - .30 * load_, smoothstep(0, .25, q)) + g.psi * .36; g.flex += ((0.0 if hind else smoothstep(.86, 1, q) * 8 * D) - g.flex) * minf(1, dt * 30); g.load_ = load_; g.toeH = 0.0

# =====================================================================================================================================
## The whole animal
class Mover:
	enum {C_Y, C_ZS, C_PITCH, C_ROLL, C_XS, C_PLX, C_PLY, C_PLZ, C_SPX, C_SPY, C_CHX, C_CHY, C_CHZ, CHANS}
	const RY := .84; const RZ := -.34; const MY := .119; const MZ := .07      # the spine's joint, and the middle of the trunk from it
	const BLADE := [SCAP_L, SCAP_R]
	static var TAB := {}
	var J: PackedVector3Array; var G: Array[Transform3D] = []      # where every joint sits in the sculpture, and every bone now, in his own frame
	var lips: Vector3; var nose_dir: Vector3; var legs: Array[Leg] = []; var neck: Neck; var run: Run = null; var points := PackedVector3Array()
	var pos := Vector3(0, 0, PIV); var yaw := 0.0; var cy := 1.0; var sy := 0.0; var v := 0.0; var time := 0.0; var phase := 0.0; var short := 1.0; var mz := MZ
	# what he is told
	var word := UP; var look_to := 0.0; var duck := 0.0; var flag := false; var dead := 0.0; var lie := 0.0; var nib := .5; var jolt := 0.0; var want := NAN; var hurt := false
	# what he tells: where his face really points from his body, how far into his bed he is, and where the ground is under him
	var look := 0.0; var bed := 0.0; var base := 0.0; var land: Object = null; var sc := 1.0; var hits: Array[Vector4] = []      # hits: feet that came down: which leg, x, z, how hard
	var bed_side := 1.0; var lid := 0.0; var breath_amp := 0.0; var flare := 0.0; var tail_a := -37.0; var tail_v := 0.0
	var low_chest := .525; var low_hip := .520; var low_side := .172
	# dying
	var fell := false; var f_how := ""; var f_t := 0.0; var f_side := 1.0; var f_rest := Vector2.ZERO; var f_droop := 0.0; var f_tilt := 0.0; var f_roll := 0.0; var f_down := 0.0; var f_pitch := 0.0; var f_limp := 0.0; var f_neck := 0.0; var f_slide := 0.0
	# in between
	var fresh := true; var was := NAN; var acc := 0.0; var turn := 0.0; var tk := 0.0; var tr := 0.0; var still := 9.0; var moved := false; var push := 0.0; var rate := 0.0; var hold := 0.0; var swap := 0.0; var sag := 0.0; var sag_v := 0.0; var settle := false; var wary := 0.0; var flagged := false; var beat := -1; var going := false; var first := 0; var reachy := 0.0; var fed := 0.0; var duty := .42; var head_p := NAN; var squat := 0.0; var drop := 0.0; var effort := 0.0; var breath := 0.0; var odd := 0.0; var seed := 1234
	var blink := 0.0; var n_blink := 1.5; var n_ear := [2.0, 3.1]; var n_tail := 4.0; var ear_want := [0.0, 0.0]; var ear_flick := -1; var flick_t := 0.0; var wag_t := 0.0; var stomp := -1.0; var stomp_leg := 0; var stomp_T := .95; var paw_t := -1.0; var paw_hold := 0.0; var paw_leg := 0
	var cx := PackedFloat64Array(); var cv := PackedFloat64Array(); var co := PackedFloat64Array(); var cw := PackedFloat64Array(); var ck := PackedFloat64Array(); var ct := PackedFloat64Array(); var c_new := true
	var S_y := 0.0; var S_z := 0.0; var S_x := 0.0; var S_p := 0.0; var S_r := 0.0; var S_f := 0.0; var S_head := 0.0; var fold0 := 0.0; var fold1 := 0.0; var fold2 := 0.0
	var e_low := Ease.new(0, 3.2); var e_brake := Ease.new(0, 13); var e_duck := Ease.new(0, 60); var e_slope := Ease.new(0, 7); var e_side := Ease.new(0, 7); var e_hunch := Ease.new(0, 5); var e_keen := Ease.new(0, 6); var e_turn := Ease.new(0, 9); var e_ear := [Ease.new(0, 9), Ease.new(0, 9)]; var e_scap := [Ease.new(0, 22), Ease.new(0, 22)]
	var T_fh: PackedFloat32Array; var T_fp: PackedFloat32Array; var T_fk: PackedFloat32Array; var T_hh: PackedFloat32Array; var T_hp: PackedFloat32Array; var T_fht: PackedFloat32Array; var T_fpt: PackedFloat32Array; var T_fkt: PackedFloat32Array; var T_hht: PackedFloat32Array; var T_hpt: PackedFloat32Array
	var S_vv := 0.0; var S_len := 0.0; var S_T := 1.0; var S_duty := .6; var S_off := [0.0, 0.0, 0.0, 0.0]; var homes := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

	## J: his joints. lips: from the head joint. low: how far chest and hips come down when he beds, and half his width
	func _init(J_: PackedVector3Array, lips_: Vector3, low := Vector3(.525, .520, .172)) -> void:
		J = J_; lips = lips_; nose_dir = lips.normalized(); low_chest = low.x; low_hip = low.y; low_side = low.z; G.resize(BONES)
		for i in 4: legs.append(Leg.new(i, J))
		short = (legs[0].base.z - RZ) / .45; mz = MZ * short      # a short back rocks further to reach as far
		for q in [cx, cv, co, cw, ck, ct]: q.resize(CHANS)
		T_fh = Gait.table("fore_hoof"); T_fp = Gait.table("fore_past"); T_fk = Gait.table("fore_knee"); T_hh = Gait.table("hind_hoof"); T_hp = Gait.table("hind_past"); T_fht = Gait.table("fore_hoof_t"); T_fpt = Gait.table("fore_past_t"); T_fkt = Gait.table("fore_knee_t"); T_hht = Gait.table("hind_hoof_t"); T_hpt = Gait.table("hind_past_t")
		neck = Neck.new(self)
	## When he is gone for good. His neck and his running each hold on to him while he holds on to them, so without this none of the three would ever be
	## let go: every deer stayed in memory until the game was closed, and then the game crashed as it shut down
	func let_go() -> void: neck = null; run = null
	static func rise(a: float, b: float, x: float) -> float: var t := clampf((x - a) / (b - a), 0.0, 1.0); return t * t * t * (t * (6.0 * t - 15.0) + 10.0)      # a step with no jerk at either end
	func R() -> float: seed = (seed * 16807) % 2147483647; return seed / 2147483647.0
	func height(x: float, z: float) -> float: return land.height(x * sc, z * sc) / sc if land != null else 0.0
	func to_world(p: Vector3) -> Vector3: var z := p.z - PIV; return Vector3(pos.x + p.x * cy + z * sy, p.y, pos.z - p.x * sy + z * cy)
	func to_body(p: Vector3) -> Vector3: var x := p.x - pos.x; var z := p.z - pos.z; return Vector3(x * cy - z * sy, p.y, x * sy + z * cy + PIV)
	## the ground under a spot in his own frame, against the ground he is set on
	func gl(x: float, z: float) -> float: z -= PIV; return height(pos.x + x * cy + z * sy, pos.z - x * sy + z * cy) - base
	func set_down(g: Leg, w: Vector3) -> void: g.w = w; g.gy = height(w.x, w.z); var fx := sy * .06; var fz := cy * .06; g.sl = clampf(atan2(height(w.x + fx, w.z + fz) - height(w.x - fx, w.z - fz), .12), -.6, .6)
	func landed(g: Leg, hard: float) -> void: hits.append(Vector4(g.i, g.w.x, g.w.z, hard))
	func place() -> void:
		base = _level().x
		for g in legs: set_down(g, to_world(g.toe + Vector3(0, 0, g.stand))); g.swing = -1.0; g.air = false
	# the ground he stands on: its height, the slope along him and the slope across
	func _level() -> Vector3:
		var a := height(pos.x + sy * .23, pos.z + cy * .23); var b := height(pos.x - sy * .40, pos.z - cy * .40); var l := height(pos.x - sy * .05 + cy * .14, pos.z - cy * .05 - sy * .14); var r := height(pos.x - sy * .05 - cy * .14, pos.z - cy * .05 + sy * .14); return Vector3((a + b) / 2.0, atan2(a - b, .63), atan2(l - r, .28))

	# ---------------------------------------------------------------- what the world calls
	func busy() -> bool: return bed > .015                                       # folding his legs or getting them back under him: he can't walk yet
	func stamp(quick: bool) -> void: if stomp < 0.0 and run == null and v < .1 and bed <= 0.0 and not fell: stomp = 0.0; stomp_leg = 0 if R() < .5 else 1; stomp_T = .62 if quick else .95
	func flick() -> void: wag_t = 1.0
	func paw(hold_: float) -> void:      # lifts a forefoot, slowly, and holds it
		if paw_t >= 0.0 or stomp >= 0.0 or v >= .05 or run != null or bed > 0.0: return
		for g in legs: if g.swing >= 0.0: return
		paw_t = 0.0; paw_hold = hold_; paw_leg = 0 if R() < .5 else 1

	## How fast he is going and which way he faces, then the speed and heading wanted; gives back what his legs give him this instant. The world then moves him by it and calls go()
	func drive(dt: float, v_: float, yaw_: float, want_: float, to: float, quick := 1.7) -> Vector2:
		want = want_; var q := v_; if fresh: return Vector2(q, yaw_)
		if hold > 0.0: hold -= dt
		if fell: q = maxf(0, q - 9 * dt)
		elif run != null: q = run.plan(dt)
		elif bed > 0.0: q = 0.0
		elif want > 4.7: push = 0.0
		elif settle: q = maxf(0, q - 3.7 * dt); push = 0.0
		else:
			var top := maxf(q, want); var W := want * (1.0 - .85 * smoothstep(.985, .999, reachy) * (0.0 if tr > .5 else 1.0)); push += (clampf(2.5 * (W - q), -lerpf(1.15, 2.6, smoothstep(1.5, 3, q)), lerpf(.9, 2.4, smoothstep(1.3, 2.4, top))) - push) * minf(1, dt * 9); q = maxf(0, q + push * dt)
			if want == 0.0 and q < .03: q = 0.0; push = 0.0
		var d := wrapf(to - yaw_, -PI, PI); var free := q >= .05 or run != null; rate += ((clampf(d * 3.2, -quick, quick) if free else 0.0) - rate) * (1.0 - exp(-dt * 9)); return Vector2(q, yaw_ + rate * dt)

	## Everything he is told, once a frame: place, heading (0 faces +z), speed, head word, where to look (an angle from straight ahead, left is +), metres dropped, tail up, dying 0..1
	func go(dt: float, x: float, z: float, yaw_: float, v_: float, word_: int, look_: float, duck_: float, flag_: bool, dead_: float) -> void:
		if not dt > 0.0: return
		dt = minf(dt, .1); if v_ > 1.1 and word_ >= NIBBLE and word_ <= DOWN: word_ = WALK
		neck.say(word_); word = word_; look_to = look_; duck = duck_ if duck_ < .34 else .34 + .09 * (1.0 - exp((.34 - duck_) / .09)); flag = flag_; dead = dead_; v = v_; var dx := x - pos.x; var dz := z - pos.z
		if fresh or sqrt(dx * dx + dz * dz) > 1.0 + v * dt * 3.0:                 # set down somewhere else
			pos = Vector3(x, 0, z); yaw = yaw_; cy = cos(yaw); sy = sin(yaw); run = null; settle = false; acc = 0.0; turn = 0.0; was = v; dx = 0.0; dz = 0.0
			if dead > .9: fell = true; f_how = "stand"; f_t = 99.0; f_side = 1.0 if R() < .5 else -1.0; f_rest = Vector2(INF, 0)
			if lie > .5: bed = 1.0
			place(); fresh = false; c_new = true
		var mill := v * dt - sqrt(dx * dx + dz * dz) if v > .25 and not fell else 0.0; if mill < .7 * v * dt: mill = 0.0      # told to walk but kept where he is, as for a picture: then the ground goes by under him
		var n := maxi(1, ceili(dt / .0175)); var h := dt / n; dx /= n; dz /= n; var dy := wrapf(yaw_ - yaw, -PI, PI) / n; var v1 := v if is_nan(was) else was
		for i in n:
			pos.x += dx; pos.z += dz; yaw += dy; cy = cos(yaw); sy = sin(yaw); v = lerpf(v1, v_, (i + 1.0) / n); acc += ((v_ - v1) / dt - acc) * (1.0 - exp(-h / .045)); turn += (dy / h - turn) * (1.0 - exp(-h / .07))
			if mill > 0.0: var by := Vector3(sy, 0, cy) * (mill / n); for g in legs: g.w -= by; g.w0 -= by; g.fw -= by; g.join -= by
			_advance(h, i == n - 1)
		was = v_

	# body height, its rate, tilt (degrees, nose up) and its rate, all about the middle of the trunk
	func root_state() -> Vector4: var p := -cx[C_PITCH]; return Vector4(cx[C_Y] + mz * sin(p) + MY * cos(p) - MY, cv[C_Y], p / D, -cv[C_PITCH] / D)
	# where the hip or shoulder sits before the back bends, up and ahead: now, or for a planned body
	func neutral(g: Leg) -> Vector2: var p := -cx[C_PITCH]; var ry := g.base.y - RY; var rz := g.base.z - RZ; var sn := sin(p); var cs := cos(p); return Vector2(RY + cx[C_Y] + rz * sn + ry * cs, RZ + cx[C_ZS] + rz * cs - ry * sn)
	func neutral_at(g: Leg, s: Vector4) -> Vector2: var p := s.z * D; var ry := g.base.y - RY; var rz := g.base.z - RZ; var sn := sin(p); var cs := cos(p); return Vector2(RY + MY + s.x - (mz * sn + MY * cs) + rz * sn + ry * cs, RZ + mz - (mz * cs - MY * sn) + rz * cs - ry * sn)
	# his fetlock now, in his own frame, height from the ground under it
	func fetlock(g: Leg) -> Vector3: var q := to_body(g.fw); return Vector3(q.x, q.y - base - gl(q.x, q.z), q.z)

	func _advance(dt: float, last: bool) -> void:
		time += dt; var t := time; var w := word; var H := neck; var W := want; var free := is_nan(W); swap = 0.0; jolt = maxf(0, jolt - dt * 2.6)
		# ---- down, dying, or up
		if dead > 0.0 and not fell:
			fell = true; f_how = "bed" if bed > .5 else ("run" if v > 2.0 else ("drop" if dead > .034 else "stand")); f_t = 99.0 if dead > .9 else 0.0; f_side = bed_side if bed > .5 else (1.0 if R() < .5 else -1.0)
			if run != null: run = null; swap = 14.0; _land()
			_settle_head(); settle = false
		if fell and dead == 0.0: fell = false; place()
		if fell: f_t += dt; _falling()
		var lying := lie > .5 and not fell; var bolt := (not free and W > 3.2) or v > 1.4 or acc > 4.5
		if not fell:
			if lying and run == null:
				if bed == 0.0 and v < .06: bed_side = 1.0 if R() < .5 else -1.0; bed = 1e-3
				if bed > 0.0: bed = minf(1, bed + dt / 3.7)
			elif bed > 0.0 and not bolt: bed = maxf(0, bed - dt / 2.3 * (1.0 + 2.0 * smoothstep(.1, 1, v)))

		# ---- change of gait
		var running := false
		if run == null and not fell:
			var fast := v > 4.95 or acc > 6.5 and v > .10 if free else W > 4.7 and hold <= 0.0
			if fast and not (lying and not bolt):
				var how := Run.RISE if bed > .15 else (Run.KICK if jolt > .12 and v < 2.5 else (Run.LAUNCH if v < 1.7 else Run.GATHER))
				if how == Run.RISE: _sit(); cx[C_Y] += S_y; cx[C_PITCH] += S_p; cx[C_ROLL] += S_r; cx[C_ZS] += S_z; cx[C_XS] += S_x; bed = 0.0
				run = Run.new(self, how); swap = 22.0 if how == Run.RISE else 15.0; settle = false; stomp = -1.0
		if run != null:
			run.go(dt); running = true
			if run.done != FREE: var stop := run.done == STOP; beat = run.idx[0]; run = null; running = false; swap = 11.0; settle = stop; wary = 4.5; tk = 0.0 if stop else 1.0; tr = tk; _land(-1 if stop else beat)
		if not running:
			if settle and (v > 2.2 or acc > .8 or free and v > .3 and acc > -1.0): settle = false
			tk += clampf((1.0 if v > (1.55 if tk > .5 else 1.85) and not settle else 0.0) - tk, -dt / .42, dt / .42)
		tr = smoothstep(0, 1, tk); var gone := running or settle; var walk := 0.0 if gone else clampf(v / 1.02, 0, 1.1) * (1.0 - tr); var trot := 0.0 if gone else tr * smoothstep(.4, 1.4, v); var idle := 0.0 if running else 1.0 - clampf(v / .4, 0, 1)
		still = still + dt if idle > .8 else 0.0; if idle < .5 and not running: moved = true
		if moved and still > 0.0: moved = false; var St: Array = STANDS[int(R() * STANDS.size())]; for i in 4: legs[i].stand = St[i]
		var braking := 1.0 if settle and v > .62 else 0.0; e_brake.to(braking, dt, 15.0 if braking > 0.0 else 8.5); wary = maxf(0, wary - dt)
		effort += ((1.0 if running else (.45 if trot > 0.0 else (.15 if walk > 0.0 else 0.0))) - effort) * dt * (.5 if running else .10); if fell: effort *= exp(-dt * 1.2)

		# ---- the lie of the land
		var L := _level(); base += (L.x - base) * (1.0 - exp(-dt * (7.0 + 6.0 * v))); var flat := 0.0
		if bed > .3: flat = rise(.3, .8, bed)
		if fell: flat = maxf(flat, rise(.2, .7, f_t))
		var slope := e_slope.to(clampf(L.y, -.7, .7), dt, 9.0 + 5.0 * v); var side := e_side.to(clampf(L.z, -.7, .7) * lerpf(.30, 1, flat), dt, 7.0 + 3.0 * v)

		# ---- habits
		n_blink -= dt; if n_blink < 0.0: blink = 1.0; n_blink = 1.6 + R() * 5.0
		blink = maxf(0, blink - dt * 5.2); var keen := w == PEER; var feed := w == GRAZE or w == NIBBLE or w == DOWN
		for i in 2:
			n_ear[i] -= dt
			if n_ear[i] < 0.0:
				if keen: ear_want[i] = 1.0 if R() < .72 else R() * .9 - .45
				elif running: ear_want[i] = 0.0
				else: ear_want[i] = 0.0 if R() < .45 else R() - .3
				n_ear[i] = .4 + R() * (.8 if keen and ear_want[i] < .9 else 2.6); if R() < (.1 if keen else .3): ear_flick = i; flick_t = 1.0
		if ear_flick >= 0: flick_t -= dt * 3.4; if flick_t <= 0.0: ear_flick = -1
		n_tail -= dt; if n_tail < 0.0: wag_t = 1.0; n_tail = (3.0 if feed else (4.5 if keen else 6.0)) + R() * 6.0
		wag_t = maxf(0, wag_t - dt * .85)
		if stomp >= 0.0: stomp += dt / stomp_T; if stomp > 1.0 or running or v > .2: stomp = -1.0
		if paw_t >= 0.0: paw_t += dt; if paw_t > paw_hold + 1.1 or running or v > .1 or bed > 0.0: paw_t = -1.0
		var br := sin(breath); breath += dt * TAU * lerpf(.33, 1.9, clampf(effort, 0, 1)); var sway := sin(t * .37) * .6 + sin(t * .23 + 1.0) * .4

		# ---- trunk. low: his mouth is down, so the shoulders sink, the chest tips and the forefeet spread
		var low := e_low.to(0.0 if running or bed > 0.0 or fell or keen else (1.0 if w == GRAZE else (.85 if w == DOWN else (smoothstep(.75, .30, H.gh.x) if w == NIBBLE else 0.0))), dt, 11.0 if running else 3.2); var hunch := e_hunch.to(1.0 if hurt and not running else 0.0, dt); var ke := e_keen.to(1.0 if keen and not running else 0.0, dt); var dk := maxf(0, e_duck.to(duck, dt)); var curl := e_turn.to(clampf(turn, -2, 2), dt)
		var nod := 0.0; var nb := 0.0; var nf := 0.0; var n_yaw := 0.0; var n_roll := 0.0; var ph := phase; fed = low * idle
		if running:
			var p := run.p; var f := run.bend; var pr := p * D; var lean := run.lead * sin(TAU * run.t / run.T); phase = 0.0
			ct[C_Y] = MY + run.y - (mz * sin(pr) + MY * cos(pr)); ct[C_ZS] = mz - (mz * cos(pr) - MY * sin(pr)); ct[C_PITCH] = -pr; ct[C_ROLL] = lean * 1.4 * D - clampf(curl * .22, -.26, .26); ct[C_XS] = 0.0
			ct[C_PLX] = -f * D; ct[C_PLY] = lean * 2.2 * D; ct[C_PLZ] = 0.0; ct[C_SPX] = f * .42 * D; ct[C_SPY] = curl * .10; ct[C_CHX] = f * .25 * D; ct[C_CHY] = -lean * 1.8 * D + curl * .14; ct[C_CHZ] = 0.0
			# the neck gives way to the rocking body so the head rides level
			var pc := p - .67 * f; head_p = pc if is_nan(head_p) else head_p + (pc - head_p) * minf(1, dt * 26); var out := w == TRAIL
			var up := (21.0 if out else lerpf(50, 57, run.hgt)) + .15 * head_p; nb = clampf(58.7 + head_p - up, -30, 74) * D; nf = ((-9.0 if out else lerpf(5, 1, run.hgt)) - .1 * head_p) * D
		else:
			# at a walk the shoulders ride highest over a single foreleg and the hips over a single hind leg, so front and back rise by turns, and the hip
			# and shoulder of the leg reaching forward go with it. At a trot he springs from one pair of feet to the other, highest in between
			var m_y := 0.0; var m_p := 0.0; var m_hy := 0.0; var m_hr := 0.0; var m_cy := 0.0; var m_cr := 0.0; var m_s := 0.0; head_p = NAN
			if walk > 0.0:
				var fr := .0085 * cos(TAU * 2.0 * (ph - .56)); var bk_ := .0105 * cos(TAU * 2.0 * (ph - .32)); m_y = walk * (.34 * fr + .66 * bk_); m_p = -walk * (fr - bk_) / .62; m_hy = -walk * 3.4 * D * cos(TAU * (ph + .03)); m_hr = walk * 2.6 * D * cos(TAU * (ph - .32)); m_cy = -walk * 2.2 * D * cos(TAU * (ph - .21)); m_cr = walk * 1.9 * D * cos(TAU * (ph - .56)); m_s = walk * .009 * cos(TAU * (ph - .28)); nod = walk * 2.9 * D * cos(TAU * 2.0 * (ph - .525))
			if trot > 0.0:
				var c := (duty + .5) / 2.0; m_y += trot * .021 * cos(TAU * 2.0 * (ph - c)); m_p += trot * .55 * D * cos(TAU * 2.0 * (ph - c + .09)); m_hy -= trot * 2.6 * D * cos(TAU * (ph + .03)); m_hr += trot * 1.3 * D * cos(TAU * (ph - duty / 2.0)); m_cy -= trot * 1.7 * D * cos(TAU * (ph - .47)); m_cr += trot * 1.0 * D * cos(TAU * (ph - .5 - duty / 2.0)); m_s += trot * .004 * cos(TAU * (ph - duty / 2.0)); nod += trot * 1.9 * D * cos(TAU * 2.0 * (ph - c - .015))
			var bk := clampf(e_brake.x, 0, 1)
			ct[C_Y] = -.013 - walk * .015 - trot * .012 + m_y - .024 * low + bk * .008 + idle * .0015 * br - dk * .794 - .02 * hunch - .11 * maxf(0, absf(e_slope.x) - .04); ct[C_ZS] = 0.0; ct[C_PITCH] = low * 7.6 * D + .035 * H.sum * ke + m_p + bk * 13 * D + dk * .725 + clampf(-acc * .012, -.03, .04) * (walk + trot); ct[C_ROLL] = idle * sway * .5 * D - clampf(curl * v * .05, -.12, .12); ct[C_XS] = idle * sway * .007 + m_s
			ct[C_PLX] = -hunch * 9 * D; ct[C_PLY] = m_hy; ct[C_PLZ] = m_hr; ct[C_SPX] = low * 2.5 * D + hunch * 6 * D; ct[C_SPY] = m_cy * .5 + curl * .10; ct[C_CHX] = low * 7 * D + hunch * 6 * D; ct[C_CHY] = m_cy * .5 + curl * .14; ct[C_CHZ] = m_cr
			n_yaw = -.22 * m_cy; n_roll = -.22 * m_cr
		# each of those remembers where it was, so a change of gait melts in instead of jumping
		if c_new: c_new = false; for i in CHANS: cx[i] = ct[i]; cv[i] = 0.0; co[i] = 0.0; cw[i] = 0.0; ck[i] = 12.0
		for i in CHANS:
			var g_ := ct[i]; var o := co[i]; var ov := cw[i]
			if swap > 0.0: o = cx[i] - g_; ov = cv[i]; ck[i] = swap
			if o != 0.0 or ov != 0.0:
				var q := ck[i]; ov += (-2.0 * q * ov - q * q * o) * dt; o += ov * dt; if absf(o) + absf(ov) < 1e-7: o = 0.0; ov = 0.0
				co[i] = o; cw[i] = ov
			var x_ := g_ + o; cv[i] = (x_ - cx[i]) / dt; cx[i] = x_
		_sit()
		# tip him to the slope about the middle of his trunk, standing over his feet
		var pit := cx[C_PITCH] + S_p; var tip := pit - slope * lerpf(.94, 1, flat); var rl := cx[C_ROLL] + S_r + side; var my1 := MY * cos(pit) - mz * sin(pit); var mz1 := MY * sin(pit) + mz * cos(pit); var my2 := MY * cos(tip) - mz * sin(tip); var mz2 := MY * sin(tip) + mz * cos(tip)
		var rt := Transform3D(Basis.from_euler(Vector3(tip, 0, rl)), Vector3(cx[C_XS] + S_x, RY + cx[C_Y] + S_y - sag + my1 - my2, RZ + cx[C_ZS] + S_z + mz1 - mz2)); if fell: rt = _topple(rt, slope, side)
		var J_ := J; var pl := rt * Transform3D(Basis.from_euler(Vector3(cx[C_PLX], cx[C_PLY], cx[C_PLZ])), J_[PELVIS] - J_[ROOT]); var sp := rt * Transform3D(Basis.from_euler(Vector3(cx[C_SPX], cx[C_SPY], 0)), J_[SPINE] - J_[ROOT]); var ch := sp * Transform3D(Basis.from_euler(Vector3(cx[C_CHX], cx[C_CHY], cx[C_CHZ])), J_[CHEST] - J_[SPINE]); G[ROOT] = rt; G[PELVIS] = pl; G[SPINE] = sp; G[CHEST] = ch

		# ---- neck and head
		var A0 := tip; var A1 := A0 + cx[C_SPX]; var A2 := A1 + cx[C_CHX]; var py := rt.origin.y; var pz := rt.origin.z; var s0: Vector2 = H.stem[0]; var s1: Vector2 = H.stem[1]; var s2: Vector2 = H.stem[2]
		py += s0.x * cos(A0) - s0.y * sin(A0) + s1.x * cos(A1) - s1.y * sin(A1) + s2.x * cos(A2) - s2.y * sin(A2); pz += s0.x * sin(A0) + s0.y * cos(A0) + s1.x * sin(A1) + s1.y * cos(A1) + s2.x * sin(A2) + s2.y * cos(A2)
		H.A = A2; H.P = Vector2(py, pz); H.ground = gl(0, pz + .42) if feed or keen or w == TRAIL else 0.0; var bedded := 0.0 if bed < .6 else rise(.6, 1, bed)
		H.update(dt, running, nb, nf, idle > .6, nod, S_head * 24 - dk * 22 + hunch * 14 + (lerpf(lerpf(18, 3, tr), 38, bedded) if w == WALK else 4 * bedded), bed > .9 and w == UP, smoothstep(.45, .9, effort) * .35)
		if fell:
			var k := f_neck; H.n0 = lerpf(H.n0, .10, k); H.n1 = lerpf(H.n1, .05, k); H.n2 = lerpf(H.n2, .02, k); H.n3 = lerpf(H.n3, -.04, k); H.hd = lerpf(H.hd, -.10, k); H.yaw *= 1.0 - k; H.gw.x *= 1.0 - k; H.gr.x *= 1.0 - k
			if is_inf(f_rest.x): _settle_head()
			f_droop = f_rest.x * f_side * k; f_tilt = f_rest.y * f_side * k
		H.apply(n_yaw, n_roll)

		# ---- ears, tail, lids
		for i in 2:
			var s := -1.0 if i else 1.0; var F: float = (e_ear[i] as Ease).to(-.35 if fell else (ear_want[i] if keen else (1.0 if wary > 1.0 and not running else ((-.55 if w == TRAIL else -.40) if running else (-.25 + ear_want[i] * .3 if w == TRAIL else (ear_want[i] * .8 - .1 if feed else ear_want[i]))))), dt, 13.0 if keen else 9.0)
			if last:
				var fl := sin(flick_t * 24) * flick_t if ear_flick == i else 0.0; var e0 := EAR_R if i else EAR_L
				G[e0] = G[HEAD] * Transform3D(Basis.from_euler(Vector3(-.10 - .16 * F + fl * .20, s * (-.10 - .52 * F + fl * .35), s * (.05 + .26 * maxf(F, 0) - .35 * minf(F, 0)))), J_[e0] - J_[HEAD]); G[e0 + 1] = G[e0] * Transform3D(Basis.from_euler(Vector3(.04 + .08 * F, s * (-.05 - .08 * F + fl * .2), 0)), J_[e0 + 1] - J_[e0])
		# the flag: up when he runs from something, held near upright while the body rocks beneath it, down again once he is sure
		var up_ := flag and not fell; var lift_ := .24 + .10 * sin(t * .7) if keen else (.42 + .1 * smoothstep(2, 5, v) if w == TRAIL else (1.12 if wary > 4.2 and flagged else (.5 * smoothstep(.2, 3.1, wary) if flagged else 0.0))); var tuck := -52.0 if hurt else (-46.0 if running and not flag and w != TRAIL else -37.4); var goal := 134.0 + (.62 * run.p if running else 0.0) if up_ else lift_ * 138.0 + tuck * (1.0 - lift_); var om := 17.0 if up_ else (12.0 if wary > 4.2 else 6.5); if running: flagged = flag
		tail_v += (om * om * (goal - tail_a) - 2.0 * (.42 if running else .8) * om * tail_v) * dt; tail_a = clampf(tail_a + tail_v * dt, -62, 165); flare = clampf((tail_a + 37.0) / 165.0, 0, 1)
		if last:
			var wag := sin(t * 15) * wag_t * .22 * (1.0 - flare) + (sin(TAU * run.t / run.T + .5) * .20 * (1.0 if up_ else .4) if running else sin(t * 9) * .05 * flare)
			G[TAIL1] = pl * Transform3D(Basis.from_euler(Vector3(tail_a * .71 * D + wag_t * .10, wag * .8, wag * .25)), J_[TAIL1] - J_[PELVIS]); G[TAIL2] = G[TAIL1] * Transform3D(Basis.from_euler(Vector3((tail_a * .217 - flare * 7) * D, wag, 0)), J_[TAIL2] - J_[TAIL1]); G[TAIL3] = G[TAIL2] * Transform3D(Basis.from_euler(Vector3((tail_a * .072 - flare * 16) * D, wag * 1.1, 0)), J_[TAIL3] - J_[TAIL2])
			lid = .42 * rise(.4, 1.4, f_t) if fell else sin(PI * clampf(blink, 0, 1)); breath_amp = lerpf(.0021, .0060, clampf(effort, 0, 1)) * br * (exp(-f_t * .8) if fell else 1.0 + .6 * bed)
			# where his face really points, for whoever wants to know what he can see
			var face := G[HEAD].basis * nose_dir; if face.x * face.x + face.z * face.z > .0144: look = atan2(face.x, face.z)

		# ---- feet
		for i in 2:
			var bone: int = BLADE[i]; var sr := J_[bone] - J_[CHEST]; var g := legs[i]; var es: Ease = e_scap[i]; var q := ch * Transform3D(Basis(Vector3.RIGHT, es.x), sr + Vector3(0, g.blade, 0)); G[bone] = q; g.top = q * (J_[g.at] - J_[bone])
			var hd := legs[i + 2]; hd.top = pl * (J_[hd.at] - J_[PELVIS])
		if running: run.feet(dt)
		else: _step_feet(dt)
		drop = smoothstep(.02, .10, dk) if bed <= 0.0 and not fell else 0.0      # dropping at a shot he keeps his feet where they are, however deep
		squat = maxf(maxf(smoothstep(.02, .14, dk), S_f), maxf(legs[0].lay, smoothstep(.09, .22, -root_state().x)))
		for i in 2:
			var l := legs[i]; var want_ := clampf(-((l.F.z if l.air else to_body(l.fw).z) - neutral(l).y + .11) * .72, -.42, .42) if running else clampf(-(l.body.z - l.toe.z if l.bodied else 0.0) * .62, -.30, .30) - low * .05; var es: Ease = e_scap[i]; es.to(want_ * (1.0 - clampf(bed, 0, 1)), dt)
			var bone: int = BLADE[i]; var sr := J_[bone] - J_[CHEST]; var y0 := sr.y; if not running: sr.y -= .0525 * (-es.x + sqrt(es.x * es.x + .0081)) - .0047 - .012 * l.load_ * clampf(v / 1.1, 0, 1)
			sr.y += low * .016 + .10 * dk + .34 * maxf(0.0, dk - .24) + S_f * .035; var q := ch * Transform3D(Basis(Vector3.RIGHT, es.x), sr); l.top = q * (J_[l.at] - J_[bone]); _aim(l, dt)
			var on := running and not l.air; var give_ := clampf((.625 - l.top.distance_to(l.a_F)) * .75, 0, .055) if on else 0.0; l.sling += (give_ - l.sling) * minf(1, dt * (90.0 if on else 30.0))
			sr.y += l.sling; l.blade = sr.y - y0; q = ch * Transform3D(Basis(Vector3.RIGHT, es.x), sr); G[bone] = q; l.top = q * (J_[l.at] - J_[bone])
		_aim(legs[2], dt); _aim(legs[3], dt)
		for l in legs: _solve(l, dt)
		# where the ground falls away under a foot he sinks to meet it
		var give := 0.0
		if bed <= 0.0 and not fell: for l in legs: if l.over > give and (not l.air if running else l.swing < 0.0) and l.lay <= 0.0 and l.p3.z > l.top.z - .06: give = l.over
		var w_ := 40.0 if running else 24.0; sag_v += (give * w_ * w_ - 2.0 * w_ * sag_v) * dt if give > .002 else (-sag * 2.5 - sag_v) * minf(1, dt * 12); sag = clampf(sag + sag_v * dt, 0, .16); if sag == 0.0: sag_v = 0.0

	## what lying down adds to the standing pose: one knee, the other knee, hindquarters, then over onto a hip. Getting up runs it backwards, so his rump comes up first
	func _sit() -> void:
		if bed <= 0.0: S_y = 0.0; S_z = 0.0; S_x = 0.0; S_p = 0.0; S_r = 0.0; S_f = 0.0; S_head = 0.0; return
		var u := bed; var kneel := rise(.12, .44, u); var sink := rise(.58, .90, u); var front := .58 * kneel + .42 * sink; var roll := rise(.72, 1, u); var ahead := rise(.18, .46, u) * (1.0 - rise(.62, .94, u)); fold0 = rise(.12, .34, u); fold1 = rise(.24, .48, u); fold2 = rise(.46, .84, u); S_head = rise(.0, .20, u) * (1.0 - rise(.70, .98, u))
		var df := front * low_chest; var db := rise(.44, .82, u) * low_hip; var p := asin(clampf((df - db) / (.69 * short), -.6, .6)); var drop := db + (df - db) * .45
		S_y = MY - (MY * cos(p) - mz * sin(p)) - drop; S_z = mz - (MY * sin(p) + mz * cos(p)) + .085 * ahead; S_x = bed_side * .035 * roll; S_p = p; S_r = -bed_side * .24 * roll; S_f = front
	## and what dying does: down, over onto his side, and still
	func _falling() -> void:
		var t := f_t; f_pitch = 0.0
		match f_how:
			"bed": f_roll = rise(.05, .66, t); f_down = rise(0, .55, t); f_limp = rise(.08, .62, t); f_neck = rise(.10, .92, t); f_slide = rise(.05, .66, t)      # he rolls over where he lies
			"drop": var k := clampf(t / .40, 0, 1); f_roll = .10 * smoothstep(0, .3, t) + .90 * rise(.26, .86, t); f_down = .80 * k * k + .20 * rise(.36, .84, t); f_limp = rise(.05, .60, t); f_neck = rise(.0, .72, t); f_slide = rise(.24, .86, t)      # his legs simply go
			"run": var k := clampf(t / .52, 0, 1); f_roll = rise(.12, .74, t); f_down = .74 * pow(k, 1.7) + .26 * rise(.36, .80, t); f_pitch = smoothstep(0, .26, t) * (1.0 - rise(.34, .82, t)); f_limp = rise(.10, .66, t); f_neck = rise(.12, .95, t); f_slide = rise(.16, .78, t)      # he pitches over his forelegs
			_: var k := clampf(t / .66, 0, 1); f_roll = .16 * smoothstep(0, .34, t) + .84 * rise(.20, .88, t); f_down = .66 * k * k + .34 * rise(.42, .92, t); f_pitch = .35 * smoothstep(0, .3, t) * (1.0 - rise(.4, .85, t)); f_limp = rise(.16, .74, t); f_neck = rise(.20, 1.06, t); f_slide = rise(.18, .88, t)      # he buckles and topples
	func _topple(rt: Transform3D, slope: float, side: float) -> Transform3D:
		var s := f_side; var C := Vector3(0, .72, -.30) - J[ROOT]; var c0 := rt.basis * C + rt.origin; var q1 := Quaternion.from_euler(Vector3(-slope, s * .10, side)) * Quaternion(Vector3.BACK, -s * 86 * D); var q := (Quaternion(Vector3.RIGHT, f_pitch * .42) * rt.basis.get_rotation_quaternion()).slerp(q1, f_roll)
		var c := Vector3(lerpf(c0.x, s * .40, f_slide), lerpf(c0.y, low_side, f_down) + (.016 * exp(-absf(f_t - .82) * 14) if f_t < 3.0 else 0.0), lerpf(c0.z, -.30, f_slide)); c.y = maxf(c.y, low_side * .98); return Transform3D(Basis(q), c - q * C)
	## How the head comes to rest: the neck gives until something touches. A buck's antlers hold it up and turn it, so they are tried too
	func _settle_head() -> void:
		var L := PackedVector3Array([Vector3(.052, .03, .06), Vector3(-.052, .03, .06), Vector3(.030, -.05, .20), Vector3(-.030, -.05, .20), Vector3(0, .10, .06)]); L.append_array(points); var best := Vector2(-9, 0)
		for n in 17:
			var tilt := n * 5.0 * D; var lo := -.7; var hi := .55
			for i in 14:
				var m := (lo + hi) / 2.0; var q := Basis.IDENTITY; var p := Vector3.ZERO
				for j in 4: q = q * Basis(Neck.SIDE, m * [.50, .32, .18, 0.0][j] * f_side); p += q * (J[NECK1 + j + 1] - J[NECK1 + j])
				q = q * Basis(nose_dir, tilt * f_side); var least := 9.0
				for w in L: least = minf(least, low_side - f_side * ((q * w).x + p.x))
				if least > .004: lo = m
				else: hi = m
			if best.x < -1.0 or lo > best.x + .02: best = Vector2(lo, tilt)
			if best.x > .16: break
		f_rest = best

	## A landing place his leg can reach from where its joint is now: x, z of the toe in his own frame, y the ground there. NAN if the ground is out of reach
	func within(g: Leg, x: float, y: float, z: float) -> float:
		var R_ := .972 * g.full; var dy := g.top.y - y - .100; var dx := g.top.x - x; var q := R_ * R_ - dy * dy - dx * dx
		if q <= 0.0: return NAN
		var m := sqrt(q); return clampf(z - .109, g.top.z - m, g.top.z + m) + .109
	# where the toe of a running foot is
	func _toe_at(g: Leg) -> Vector3: var p := to_body(g.fw); var o := Run.foot(g.psi, g.pas); return Vector3(p.x, g.fw.y - base - o.x, p.z - o.y)
	## Coming out of a run. Into a trot, the hind foot now landing sets the beat and the others come down when their turn does; pulling up, they all hurry down
	func _land(on := -1) -> void:
		if on >= 0: _cadence(); phase = S_off[on]
		for g in legs:
			g.e_psi.x = g.psi; g.e_psi.v = 0.0; g.e_pas.x = g.pas; g.e_pas.v = 0.0; g.e_flex.x = g.flex; g.e_flex.v = 0.0; g.sync = false; g.born = 0; g.skip = false; g.fresh = false; g.step = false
			if not g.air: g.swing = -1.0; g.h0 = 0.0; continue
			var T := _toe_at(g); g.air = false; var up := T.y - gl(T.x, T.z)
			if on == g.i and up < .05: g.swing = -1.0; g.h0 = 0.0; set_down(g, to_world(T)); g.hit = time; continue
			var due := fposmod(S_off[g.i] - phase, 1.0) * S_T if on >= 0 else 0.0
			if on >= 0 and due < .12: due += S_T
			g.swing = .45; g.u0 = .45; g.Ts = due / .55 if on >= 0 else .22; g.quick = 1.0; g.join = to_world(T); g.join.y = 0.0; g.joined = true; g.h0 = maxf(0, up)
		if on < 0: phase = 0.0
		going = on >= 0
	# his step at this speed: how long a stride takes, how much of it a foot is down, and when each comes down
	func _cadence() -> void:
		var om := turn; var vv := sqrt(v * v + om * om * .16); var lt := .78 + .36 * vv; S_vv = vv; S_len = lerpf(.47 + .53 * minf(vv, 2), lt, tr); S_T = clampf(S_len / vv, .36, 1.1 if not is_nan(want) and want > .7 or acc > .3 or absf(om) > .5 else 1.9) if vv > .02 else 1e9; S_duty = lerpf(.64 + .08 * smoothstep(.7, .2, vv), minf(.42, .66 / lt), tr)
		S_off[0] = .24 + .26 * tr; S_off[1] = .74 + .26 * tr; S_off[2] = 0.0; S_off[3] = .5

	# ---- standing, walking and trotting feet: locked to the ground in stance; in swing each travels over the ground from where it left to where it will land
	func _step_feet(dt: float) -> void:
		_cadence(); var vv := S_vv; var T := S_T; var dut := S_duty; var om := turn; var moving := vv > .055 and not settle and bed <= 0.0 and not fell; duty = dut; var v_ := v
		if moving and not going:                                                 # setting off: lead with whichever foot leaves no other leg behind, and let its heel come up first
			var best := 1e9
			for i in 4:
				var bad := 0.0; var from := fposmod(S_off[i] + dut * .84, 1.0)
				for j in 4:
					var g := legs[j]; var up := g.swing >= 0.0; var p := fposmod(S_off[i] + dut * .84 - S_off[j], 1.0); var at_ := p + (1.0 - g.swing) * g.Ts / T if up else p; var wait := 1.0 - p + dut if at_ > dut else dut - p; bad = maxf(bad, wait * .30 - (g.stand if up else to_body(g.w).z - g.toe.z) + (.3 if up and i == j else 0.0))
				if bad < best: best = bad; phase = from; first = i
			for j in 4: legs[j].skip = j != first and fposmod(phase - S_off[j], 1.0) > dut
		going = moving; if moving: phase = fposmod(phase + dt / T, 1.0)
		var ph := phase; var brisk := lerpf(.70, 1, smoothstep(.2, .9, vv)) if moving else 1.0; var half := minf(v_ * dut * T, S_len * dut) * .5 * (1.0 - .5 * smoothstep(.08, .5, absf(e_slope.x))) if moving else 0.0
		# where each hoof belongs under him
		for i in 4:
			var g := legs[i]; var spread: float = [.13, -.10, -.05, .06][i]; var hz := g.e_hz.to(half + (.034 if g.front else -.010) if moving else g.stand + (.012 if g.front else -.004) + spread * fed + (v_ * .10 if settle else 0.0), dt); homes[i] = Vector3(g.toe.x + g.s * (-.004 - .016 * tr + (.022 * fed if g.front else 0.0)), 0, g.toe.z + hz)
		# at rest one foot moves at a time, the worst placed first; pulling up, the hind feet hurry under him. A deer that stops mid-stride stays as he is for a while
		var pick := -1
		if not moving and bed <= 0.0 and not fell:
			var ups := 0; var one: Leg = null; var worst := .10 if settle else lerpf(.20, .085, smoothstep(2.5, 6.5, still))
			for g in legs: if g.swing >= 0.0: ups += 1; one = g if one == null else one
			if ups == 0 or settle and ups == 1 and one.swing > .5:
				for g in legs:
					if g.swing >= 0.0 or ups > 0 and one.front == g.front and g.front: continue
					var q: Vector3 = to_body(g.w) - homes[g.i]; var d := sqrt(q.x * q.x + q.z * q.z) * (1.5 if settle and not g.front else 1.0)
					if d > worst or g.strain > .1 and d > .05: worst = d; pick = g.i
			if settle: for g in legs: if not g.front and g.swing < 0.0 and g.soon > .955: pick = g.i
		var tr_ := tr; var most := 0.0
		for i in 4:
			var g := legs[i]; var p := fposmod(ph - S_off[i], 1.0); var psi := 0.0; var pas := 0.0; var knee := 0.0; var key := -1.0; var bend_ := 1.0
			if g.swing < 0.0:
				var at_ := to_body(g.w); var mate := legs[i ^ 1]; var go_ := false; if g.skip and p < dut: g.skip = false
				if moving:
					go_ = not g.skip and p > dut and p < .985
					if go_: g.u0 = (p - dut) / (1.0 - dut); g.sync = true
					elif g.soon > .984 and at_.z < g.toe.z - .10 and (mate.swing < 0.0 or mate.swing > .8) or g.soonS > .9 and time - g.hit > .05: go_ = true; g.u0 = 0.0; g.sync = false; g.Ts = clampf((1.0 - p) * T if p > .3 else .32, .16, lerpf(.6, .34, maxf(tr_, smoothstep(1, 3, absf(om)))))
				elif i == pick: go_ = true; g.u0 = 0.0; g.sync = false; g.Ts = .235 if settle else .52
				key = .30 if not moving or g.skip else (p / dut * .64 if p <= dut else 0.0); if key > .3: bend_ = brisk
				g.load_ = pow(sin(PI * clampf(p / dut, 0, 1)), 2) if moving else .7; g.h = 0.0; g.body = at_; g.bodied = true
				if go_: g.swing = g.u0; g.fresh = true; g.th = 0.0; g.w0 = g.w; g.y0 = g.gy; g.h0 = 0.0; g.quick = 1.0 if settle else 0.0; g.step = moving and g.sync
			var swung := g.swing >= 0.0
			if swung:
				var Ts := T * (1.0 - dut) if g.sync and moving else maxf(.16, g.Ts); if g.sync and not moving: g.sync = false; g.Ts = .34
				if g.fresh: g.fresh = false
				else: g.swing += dt / Ts
				var u := minf(1, g.swing); var rem := (1.0 - g.swing) * Ts
				# the landing place, looked for ahead of the moving body: the hoof will be under its joint half way through the step to come
				var goal := clampf(om * (maxf(0, rem) + (dut * T * .5 if moving else 0.0)), -.7, .7); g.th += (goal - g.th) * (1.0 - exp(-dt * 7.0 / maxf(.12, 1.0 - u))); var th := g.th; var ahead := (maxf(0, v_ * rem + .5 * clampf(acc, -4, 4) * rem * rem) if rem > 0.0 else v_ * rem) + half
				var hm: Vector3 = homes[i]; var hz := within(g, hm.x, gl(hm.x, hm.z), hm.z); if is_nan(hz): hz = g.top.z + .109
				var a1 := yaw + th; var a2 := yaw + th * .5; var c1 := cos(a1); var n1 := sin(a1); var z1 := hz - half - PIV; var w1 := Vector3(pos.x + hm.x * c1 + z1 * n1 + ahead * sin(a2), 0, pos.z - hm.x * n1 + z1 * c1 + ahead * cos(a2)); var gu := 0.0 if u <= 0.0 else (1.0 if u >= 1.0 else u * u * u * (u * (6.0 * u - 15.0) + 10.0))
				if g.joined: g.joined = false; g.w0 = (g.join - w1 * gu) / (1.0 - gu); g.y0 = height(g.w0.x, g.w0.z)
				g.w = g.w0.lerp(w1, gu); g.w.y = 0.0
				if tr_ > 0.0 and g.sync and moving: var hurry := .62 * tr_ * smoothstep(1.6, 3.6, v_) * v_ * Ts * u * u * u * (7.0 * u - 4.0 - 3.0 * u * u); g.w.x += sy * hurry; g.w.z += cy * hurry
				g.gy = maxf(lerpf(g.y0, height(w1.x, w1.z), gu), height(g.w.x, g.w.z)); g.sl *= exp(-dt * 6); g.body = to_body(g.w); g.bodied = true; g.load_ = 0.0; var rise_ := 0.0 if u <= 0.0 or u >= 1.0 else u * u * pow(1.0 - u, 2.7) / .0405398
				if g.step: key = .64 + .36 * u; g.h = (lerpf(.088, .175, tr_) if g.front else lerpf(.072, .120, tr_)) * brisk * rise_
				else: var a := 1.3 if g.quick > 0.0 else (1.2 if moving else 1.0); var hp := pow(sin(PI * pow(clampf(u, 0, 1), .85)), 2) if u < 1.0 else 0.0; key = -1.0; psi = 38 * a * hp; pas = -10 + 34 * a * hp; knee = 40 * a * pow(sin(PI * u), 2) if g.front and u < 1.0 else 0.0; g.h = .050 * a * rise_ + g.h0 * pow((1.0 - u) / (1.0 - g.u0), 2)
			if key >= 0.0:
				var f := key * 512.0; var n := int(f); f -= n; var A := T_fh if g.front else T_hh; var B := T_fp if g.front else T_hp; psi = lerpf(A[n], A[n + 1], f); pas = lerpf(B[n], B[n + 1], f); if g.front: knee = lerpf(T_fk[n], T_fk[n + 1], f)
				if tr_ > 0.0: A = T_fht if g.front else T_hht; B = T_fpt if g.front else T_hpt; psi = lerpf(psi, lerpf(A[n], A[n + 1], f), tr_); pas = lerpf(pas, lerpf(B[n], B[n + 1], f), tr_); if g.front: knee = lerpf(knee, lerpf(T_fkt[n], T_fkt[n + 1], f), tr_)
				if swung: psi *= brisk if psi > 0.0 else 1.0; knee *= brisk
				else: psi *= bend_
			if swung and g.swing >= 1.0: g.swing = -1.0; g.quick = 0.0; g.hit = time; g.skip = moving and p > dut; set_down(g, g.w); landed(g, 0.0)
			g.psi = g.e_psi.to(psi * D, dt); g.pas = g.e_pas.to(pas * D, dt); g.flex = maxf(0, g.e_flex.to(knee * D, dt)); if g.swing < 0.0: most = maxf(most, g.taut)
		reachy = most if moving else 0.0                                         # a leg about to run out makes the body wait for it
		if settle and v_ < .03 and pick < 0: settle = false; for g in legs: if g.swing >= 0.0: settle = true

	## Where the hoof is meant to be: hoof on its toe, then pastern, then the fetlock the leg must reach; in a running swing the fetlock leads
	func _aim(g: Leg, dt: float) -> void:
		var H := g.h; var psi := g.psi; var pas := g.pas; var fx := g.flex; g.roll *= exp(-dt * 16); g.over = 0.0
		if g.air: g.a_F = g.F
		else:
			if stomp >= 0.0 and g.i == stomp_leg: var k := smoothstep(0, .30, stomp) if stomp < .62 else smoothstep(.74, .62, stomp); H += .17 * k; fx = maxf(fx, 74 * D * k); psi += 40 * D * k; pas += 34 * D * k
			if paw_t >= 0.0 and g.i == paw_leg: var k := rise(0, .55, paw_t) * (1.0 - rise(paw_hold + .45, paw_hold + 1.1, paw_t)); H += .135 * k; fx = maxf(fx, 66 * D * k); psi += 30 * D * k; pas += 26 * D * k
			# a planted leg about to run out of length rolls up onto its toe first
			var T := to_body(g.w); var ty := g.gy - base + (0.0 if run != null else H); var a := psi - g.sl; var dx := T.x - g.top.x; var y0 := ty - g.top.y; var z0 := T.z - g.top.z; var c1 := g.cy; var c2 := g.cz; var f1 := g.fy; var f2 := g.fz
			var y := y0 + c1 * cos(a) - c2 * sin(a) + f1 * cos(pas) - f2 * sin(pas); var z := z0 + c1 * sin(a) + c2 * cos(a) + f1 * sin(pas) + f2 * cos(pas); var away := sqrt(dx * dx + y * y + z * z); var full := g.full; var most := .984 * full; var end := 66 * D - minf(psi, 40 * D); var r := 0.0; g.over = maxf(0, away - .992 * full)
			if away > most:
				var lo := 0.0; var hi := end; var m := end; var lim := most * most - dx * dx
				for i in 9:
					y = y0 + c1 * cos(a + m) - c2 * sin(a + m) + f1 * cos(pas + m * .55) - f2 * sin(pas + m * .55); z = z0 + c1 * sin(a + m) + c2 * cos(a + m) + f1 * sin(pas + m * .55) + f2 * cos(pas + m * .55)
					if y * y + z * z > lim:
						if i == 0: break
						lo = m
					else: hi = m
					m = (lo + hi) / 2.0
				r = hi
			g.roll = maxf(g.roll, r); g.soonS = 2.0 * r / end - g.strain; g.strain = r / end; r = g.roll; a += r; var b := pas + r * .55
			g.a_F = Vector3(T.x, ty + c1 * cos(a) - c2 * sin(a) + f1 * cos(b) - f2 * sin(b), T.z + c1 * sin(a) + c2 * cos(a) + f1 * sin(b) + f2 * cos(b))
		psi += g.roll; pas += g.roll * .55; g.seen = true; g.s_H = H; g.s_psi = psi; g.s_pas = pas; g.s_fx = fx; g.a_psi = psi if g.air else psi - g.sl; g.a_pas = pas; g.a_fx = fx

	func _solve(g: Leg, _dt: float) -> void:
		var top := g.top; var F := g.a_F; var e1 := F - top; var d := e1.length(); var full := g.full; var tight := squat * (smoothstep(lerpf(.30, .19, drop), lerpf(.18, .11, drop), d) if g.front else smoothstep(lerpf(.45, .40, drop), lerpf(.35, .36, drop), d)) if squat > 0.0 else 0.0; e1 /= d; var L0 := g.L0; var L1 := g.L1; var L2 := g.L2; var x2 := 0.0; var y2 := 0.0; var x3 := 0.0; var y3 := 0.0
		if g.air and d > .95 * full: d = .95 * full + .018 * full * (1.0 - exp((.95 * full - d) / (.018 * full))); F = top + e1 * d      # a leg in the air never quite locks
		if g.front:      # crouching, knee and elbow share the fold. With the knee's bend settled, forearm and cannon are one bar and the elbow follows
			var fx := g.a_fx; if squat > 0.0: var deep := squat * lerpf(2.25, 2.55, drop) * pow(clampf((.86 - d / full) / lerpf(.56, .50, drop), 0, 1), .8); fx = sqrt(fx * fx + deep * deep)
			fx = clampf(fx, .03, 2.55); var bx := L1 + L2 * cos(fx); var by := -L2 * sin(fx); var R_ := sqrt(bx * bx + by * by); var de := atan2(by, bx); var q := acos(clampf((d * d - L0 * L0 - R_ * R_) / (2.0 * L0 * R_), -1, 1)); var lo := 4 * D
			if q < lo: q = lo; d = sqrt(L0 * L0 + R_ * R_ + 2.0 * L0 * R_ * cos(q)); F = top + e1 * d
			elif q > 156 * D + de: q = 156 * D + de; d = sqrt(L0 * L0 + R_ * R_ + 2.0 * L0 * R_ * cos(q)); F = top + e1 * d
			x2 = L0 + L1 * cos(q - de); y2 = L1 * sin(q - de); x3 = L0 + R_ * cos(q); y3 = R_ * sin(q)
		else:
			if d > g.tab_hi - .0005: d = g.tab_hi - .0005; F = top + e1 * d
			elif d < g.tab_lo: d = g.tab_lo; F = top + e1 * d
			var f := (d - g.tab_lo) / (g.tab_hi - g.tab_lo) * 128.0; var n := int(f); var k := lerpf(g.tab[n], g.tab[n + 1], f - n); var a1 := clampf(g.t1 + k, 50 * D, 170 * D) - PI; var a2 := a1 + PI - clampf(g.t2 + k * 1.12, 48 * D, 172 * D)
			x2 = L0 + L1 * cos(a1); y2 = L1 * sin(a1); x3 = x2 + L2 * cos(a2); y3 = y2 + L2 * sin(a2)
		var out := d / full; g.soon = 2.1 * out - 1.1 * (g.taut if g.taut > 0.0 else out); g.taut = out; var r := sqrt(x3 * x3 + y3 * y3); var c := x3 / r; var s := y3 / r
		var lat := Vector3(1.0 - e1.x * e1.x, -e1.x * e1.y, -e1.x * e1.z).normalized(); var e2 := e1.cross(lat).normalized(); if e2.z < 0.0 and absf(e1.y) > .2: e2 = -e2
		var p1 := top + e1 * (L0 * c) - e2 * (L0 * s); var p2 := top + e1 * (x2 * c + y2 * s) + e2 * (y2 * c - x2 * s); var p3 := F; var d0 := (p1 - top) / L0; var d1 := (p2 - p1) / L1; var d2 := (p3 - p2).normalized(); var qp := Basis(Vector3.RIGHT, g.a_pas); var qh := Basis(Vector3.RIGHT, g.a_psi)
		# folded under him in bed, or limp. No leg folds past what its joints allow: lower than that, the shin goes to the ground
		var k := 0.0
		if fell:
			if g.lay > 0.0 or f_how == "bed": var m := g.lay if g.lay > 0.0 else 1.0; g.folded(top.y, g.s == bed_side); d0 = d0.lerp(g.r0, m).normalized(); d1 = d1.lerp(g.r1, m).normalized(); d2 = d2.lerp(g.r2, m).normalized(); qp = _turn(qp, g.r_pas, m); qh = _turn(qh, g.r_psi, m); p1 = top + d0 * L0; p2 = p1 + d1 * L1; p3 = p2 + d2 * L2
			var v_ := G[ROOT].basis * Vector3.DOWN; v_.y = 0.0; if v_.length_squared() < .04: v_ = Vector3(-f_side, 0, 0)
			g.limp(top.y, f_side, v_.normalized(), f_t); k = f_limp
		else:
			if bed > 0.0: g.lay = fold2 if not g.front else (fold0 if g.s == bed_side else fold1)
			elif g.lay > 0.0: g.lay = maxf(0, g.lay - _dt / .10)
			k = maxf(g.lay, tight); if k > 0.0: g.folded(top.y, (g.lay > 0.0 or bed > 0.0) and g.s == bed_side)
		if k > 0.0:
			d0 = d0.lerp(g.r0, k).normalized(); d1 = d1.lerp(g.r1, k).normalized(); d2 = d2.lerp(g.r2, k).normalized()
			if fell:
				lat = lat.lerp(G[ROOT].basis * Vector3.RIGHT, k).normalized(); var back := (Leg._basis(lat, d2) * g.m2).get_rotation_quaternion(); qp = Basis(qp.get_rotation_quaternion().slerp(back * Quaternion(Vector3.RIGHT, g.bend), k)); qh = Basis(qh.get_rotation_quaternion().slerp(back * Quaternion(Vector3.RIGHT, g.bend + g.r_psi), k))
			else: qp = _turn(qp, g.r_pas, k); qh = _turn(qh, g.r_psi, k)
			p1 = top + d0 * L0; p2 = p1 + d1 * L1; p3 = p2 + d2 * L2
			if not fell:
				var low := (qp * (g.cof - g.fet)).y + (qh * (g.toe - g.cof)).y; var need := gl(p3.x, p3.z) + .010 - minf(low, -.03)
				if p3.y < need: var dy := clampf((need - p2.y) / L2, -.985, .985); var m := sqrt(1.0 - dy * dy) / maxf(1e-6, sqrt(d2.x * d2.x + d2.z * d2.z)); d2 = Vector3(d2.x * m, dy, d2.z * m); p3 = p2 + d2 * L2
		var at := g.at; G[at] = Transform3D(Leg._basis(lat, d0) * g.m0, top); G[at + 1] = Transform3D(Leg._basis(lat, d1) * g.m1, p1); G[at + 2] = Transform3D(Leg._basis(lat, d2) * g.m2, p2); G[at + 3] = Transform3D(qp, p3); G[at + 4] = Transform3D(qh, p3 + qp * (g.cof - g.fet))
		g.tc = atan2(-d2.z, -d2.y); g.p1 = p1; g.p2 = p2; g.p3 = p3; g.solved = true; var z_ := p3.z - PIV; g.fw = Vector3(pos.x + p3.x * cy + z_ * sy, p3.y + base, pos.z - p3.x * sy + z_ * cy)
	static func _turn(b: Basis, a: float, k: float) -> Basis: return Basis(b.get_rotation_quaternion().slerp(Quaternion(Vector3.RIGHT, a), k))
