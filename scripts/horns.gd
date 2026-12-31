extends RefCounted
## Whitetail antlers. genes() is what a buck is born with and keeps for life, grow() is what that puts on his head one
## autumn, mesh() draws it, and measure() puts a tape on the very curves that get drawn. Same genes and age, same rack.
## In here everything is in inches, for one side: x away from the middle of the head, y up, and -z ahead, from the top
## of the pedicle. Side 0 is his left antler, side 1 his right.
const INCH := 0.0254; const FOOT_X := 1.417; const STEPS := 44      # how finely a beam is worked out
# by age: the middling gross score, how far bucks stray from it, how much of that is left on the good side, and the inside spread
const GROSS := [0, 27.0, 76.0, 105.0, 121.0, 132.0, 138.0, 136.0, 131.0, 124.0]; const ROOM := [0, 1.0, 1.0, 1.0, 0.9, 0.68, 0.50, 0.50, 0.55, 0.6]; const STRAY := [0, 12.0, 11.5, 10.5, 11.0, 13.0, 14.5, 15.0, 15.5, 15.5]
const WIDTH := [0, 7.6, 12.5, 15.8, 17.7, 18.5, 18.9, 18.9, 18.6, 18.3]
const COUNT := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
const SIDE := ["left", "right"]

static func _bell(r: RandomNumberGenerator, wide := 1.0, most := 2.2) -> float: return clampf(r.randfn(), -most, most) * wide
static func _rng(a: int, b: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = (a * 2654435761 + b * 40503 + 977) & 0x7fffffffffff; r.randi(); r.randi(); return r

# trims every number to five places, so a rack read back from a save file is the same one to the last digit
static func _tidy(x):
	if x is float: return float("%.5f" % x)
	if x is Array: for i in x.size(): x[i] = _tidy(x[i])
	elif x is Dictionary: for k in x: x[k] = _tidy(x[k])
	return x

## ---------------------------------------------------------------- what he is born with
static func genes(r: RandomNumberGenerator) -> Dictionary:
	var g := {"seed": r.randi_range(1, 2000000000), "q": _bell(r), "spread": _bell(r), "mass": _bell(r), "beam": _bell(r), "lean": _bell(r), "rise": _bell(r), "turn": _bell(r), "curl": _bell(r), "tip": _bell(r), "bow": _bell(r)}
	var u := r.randf(); g["cap"] = 2 if u < 0.08 else (3 if u < 0.62 else (4 if u < 0.94 else 5))      # tines a side at his best, not counting the beam tip
	g["tines"] = [0.52 * exp(_bell(r, 0.26)), 1.0 * exp(_bell(r, 0.10)), 0.88 * exp(_bell(r, 0.17)), 0.55 * exp(_bell(r, 0.25)), 0.33 * exp(_bell(r, 0.25))]
	# the small ways his two sides never quite match, the same every year: how long each tine is, where it stands and how it leans
	var len_ := []; var at := []; var out := []; var fwd := []; var beam := []; var wob := []
	for s in 2:
		var a := []; var b := []; var c := []; var d := []
		for i in 5: a.append(_bell(r, 0.055)); b.append(_bell(r, 0.013)); c.append(_bell(r, 0.055)); d.append(_bell(r, 0.06))
		len_.append(a); at.append(b); out.append(c); fwd.append(d); beam.append(_bell(r, 0.016)); wob.append([r.randf_range(0, TAU), r.randf_range(0, TAU)])
	g["side_len"] = len_; g["side_at"] = at; g["side_out"] = out; g["side_fwd"] = fwd; g["side_beam"] = beam; g["wob"] = wob
	g["dark"] = clampf(0.5 + _bell(r, 0.24), 0.0, 1.0); g["pearl"] = clampf(0.5 + _bell(r, 0.24), 0.05, 1.0)
	# most bucks are ordinary. About a third carry something odd, and one in ten is a proper mess
	u = r.randf(); var odd := 0 if u < 0.71 else (1 if u < 0.83 else (2 if u < 0.90 else 3)); g["odd"] = odd; var q := []
	var bag := ["short", "nobrow", "nobrow", "split", "split", "kicker", "kicker", "drop", "crab", "crab", "blade", "extra", "tilt"] if odd < 3 else ["club", "short", "short", "nobrow", "split", "kicker", "kicker", "drop", "extra", "junk", "junk", "extra", "tilt", "tilt", "palm", "blade"]
	var bad := r.randi_range(0, 1)      # the side that goes wrong, mostly the same one
	for i in ([0, 1, r.randi_range(1, 2), r.randi_range(3, 4)][odd] as int):
		var k: String = bag[r.randi_range(0, bag.size() - 1)]
		if q.any(func(o): return o.k == k or o.k in ["club", "short"] and k in ["club", "short"]): continue
		var both := k in ["split", "crab"] and r.randf() < 0.5; var early := {"short": 1, "nobrow": 1, "club": 1, "tilt": 1, "split": 2, "crab": 2, "blade": 2, "kicker": 2, "extra": 2, "palm": 3, "drop": 3, "junk": 3}
		q.append({"k": k, "side": 2 if both else (bad if r.randf() < 0.75 else 1 - bad), "n": r.randi_range(2, 3), "a": r.randf_range(0.35, 1.0) if odd < 3 else r.randf_range(0.6, 1.0), "from": int(early[k]) + (0 if r.randf() < 0.6 else 1), "u": r.randf(), "w": r.randf()})
	if odd < 3 and r.randf() < 0.22: q.append({"k": "junk" if r.randf() < 0.5 else "kicker", "side": bad, "n": 2, "a": r.randf_range(0.2, 0.7), "from": r.randi_range(6, 8), "u": r.randf(), "w": r.randf()})      # comes with old age
	g["quirks"] = q; return _tidy(g)

## ---------------------------------------------------------------- one autumn's growth
static func grow(genes: Dictionary, age: int, body := 1.0) -> Dictionary:
	var g := genes; age = clampi(age, 1, 9); var r := _rng(int(g.seed), age); var q := float(g.q); var yr := _bell(r)
	var z := (0.62 * q + 0.72 * yr) if age == 1 else (0.86 * q + 0.42 * yr); z = clampf(z, -2.0, 1.9); if z > 0.0: z *= float(ROOM[age])
	var size := maxf(5.0, (float(GROSS[age]) + float(STRAY[age]) * z) * (1.0 + 0.5 * (body - 1.0)))      # the inches he has it in him to grow
	var cap := int(g.cap); var n := cap; var have: Array
	if age == 1: n = 0 if size < 21.5 + _bell(r, 1.5) else (1 if size < 28.0 + _bell(r, 2.0) else (2 if size < 40.0 + _bell(r, 3.0) else 3))
	elif age == 2: n = mini(cap, 3) if size > 66.0 + _bell(r, 4.0) else 2; n = 4 if cap >= 4 and size > 86.0 + _bell(r, 3.0) else n
	elif age == 3: n = mini(cap, 4) if size > 96.0 + _bell(r, 5.0) else mini(cap, 3)
	var stub := n == 0
	have = [[], [2], [1, 2] if float(g.tines[0]) > 0.36 else [2, 3], [1, 2, 3], [1, 2, 3, 4], [1, 2, 3, 4, 5]][n]
	# length of beam, weight and spread all follow from how much antler there is, then his own leanings
	var beam := 8.8 * pow(size / 21.5, 1.35) if stub else 9.4 * pow(size / 40.0, 0.66); beam *= 1.0 + 0.045 * float(g.beam) + _bell(r, 0.012)
	var girth := maxf(1.5, (1.52 + 0.0218 * size) * (1.0 + 0.07 * float(g.mass) + 0.018 * (age - 4) * (1.0 if age > 1 else 0.0) + _bell(r, 0.015)))
	var wide := float(WIDTH[age]) * (1.0 + 0.088 * float(g.spread) + 0.022 * z + _bell(r, 0.018)); wide = clampf(wide, 4.0, 21.0)
	if age == 1: wide = clampf(wide * lerpf(0.72, 1.1, clampf((size - 8.0) / 36.0, 0, 1)), 4.0, 10.0)
	var pool := maxf(n * 1.3, (size - 2.06 * beam - minf(wide, beam) - 7.0 * girth) * 0.5); var share := 0.0; for i in have: share += float(g.tines[i - 1])
	var tall := [0.0, 0.0, 0.0, 0.0, 0.0]; var most := [minf(6.5, beam * 0.31), minf(12.3, beam * 0.52), minf(11.3, beam * 0.48), minf(8.5, beam * 0.38), minf(5.5, beam * 0.24)]
	for pass_ in 3:      # share the inches out among the tines. What one can't use goes to the rest
		if share <= 0.01 or pool <= 0.05: break
		var spill := 0.0; var open := 0.0
		for i in have:
			tall[i - 1] += pool * float(g.tines[i - 1]) / share
			if tall[i - 1] > most[i - 1]: spill += tall[i - 1] - most[i - 1]; tall[i - 1] = most[i - 1]
			elif tall[i - 1] < most[i - 1]: open += float(g.tines[i - 1])
		pool = spill; share = open
	var marks := []; var sides := []; var old := clampf((age - 6) / 3.0, 0, 1)
	var spots: Array = [[], [0, 0.46], [0, 0.0, 0.47] if not have.is_empty() and have[0] == 1 else [0, 0, 0.36, 0.66], [0, 0, 0.32, 0.58], [0, 0, 0.29, 0.50, 0.70], [0, 0, 0.27, 0.45, 0.62, 0.79]][n]
	if n == 1: spots = [0, 0, 0.46]
	for s in 2:
		var L := beam * (1.0 + float(g.side_beam[s]) + _bell(r, 0.01)); var ts := []
		var sd := {"beam": L, "wide": wide, "lean": 160.0 + 6.0 * float(g.lean) + _bell(r, 2.0), "fall": 4.55 - 0.32 * float(g.rise) + _bell(r, 0.08), "turn": 0.575 + 0.028 * float(g.turn), "curl": 1.50 + 0.17 * float(g.curl) + _bell(r, 0.05), "tip": 13.0 + 7.0 * float(g.tip) + _bell(r, 2.0), "girth": girth * (1.0 + _bell(r, 0.012)), "oval": 1.07, "palm": 0.0, "cut": 1.0, "wob": [float(g.wob[s][0]), float(g.wob[s][1])], "amp": 0.065, "seed": r.randi_range(1, 999999)}
		for i in have:
			var j: int = i - 1; var ln: float = tall[j] * (1.0 + float(g.side_len[s][j]) * (1.0 if n < 5 or i < 4 else 2.0) + _bell(r, 0.028))
			var at := (1.15 + 0.045 * L) / L if i == 1 else float(spots[i]) + float(g.side_at[s][j]) + _bell(r, 0.005)
			var f: float = [0.34, -0.06, 0.06, 0.16, 0.28][j]; var o: float = [0.0, 0.16, 0.13, 0.05, 0.0][j]
			ts.append(_spec(i, at * L, ln, Vector3(o + float(g.side_out[s][j]) + _bell(r, 0.018), 1.0, -(f + float(g.side_fwd[s][j]) + _bell(r, 0.02))), Vector3([-0.07, -0.21, -0.21, -0.15, -0.10][j] - 0.05 * float(g.bow), 0, [0.16, -0.06, 0.05, 0.10, 0.10][j] - 0.045 * float(g.bow)), girth))
		sd["tines"] = ts; sides.append(sd)
	# ---- his oddities. They start small at the age they first show, and most years they are there
	for o in g.quirks:
		var luck := r.randf(); var first := int(o.from)
		if age < first or luck > 0.92 and not o.k in ["club", "nobrow", "short"]: continue
		var a := float(o.a) * clampf(0.62 + 0.19 * (age - first), 0.0, 1.0) * (1.0 + 0.25 * old); var u := float(o.u); var w := float(o.w)
		for s in 2:
			if int(o.side) != 2 and int(o.side) != s: continue
			var sd: Dictionary = sides[s]; var ts: Array = sd.tines; var L := float(sd.beam); var no := int(o.n); var did := true
			match o.k:
				"short": _stunt(sd, 1.0 - 0.42 * float(o.a), 1.0 - 0.50 * float(o.a), 1)
				"club": _stunt(sd, 0.62 - 0.28 * float(o.a), 0.48, 2); sd.amp = 0.16; sd.girth *= 1.08; sd.lean = float(sd.lean) + lerpf(-22, 16, u); sd.fall = lerpf(1.6, 3.2, w)
				"nobrow": did = _drop(ts, 1)
				"tilt": sd.lean = float(sd.lean) + (u - 0.5) * 26.0 * a; sd.fall = float(sd.fall) * (1.0 + 0.5 * a * (1 if w > 0.45 else -1)); sd.wide = float(sd.wide) * (1.0 + (0.26 if u > 0.5 else -0.34) * a); sd.amp = 0.09
				"split":
					var b = _find(ts, 1); did = b != null and age > 1
					if did: b.kids.append(_spec(0, lerpf(0.30, 0.48, u), maxf(1.1, float(b.len) * lerpf(0.42, 0.72, a)), Vector3(lerpf(-0.35, 0.35, w), 0.8, -0.75 if w > 0.3 else 0.7), Vector3(0, 0.12, 0), girth))
				"kicker":
					var b = _find(ts, no); did = b != null and float(b.len) > 3.0
					if did: b.kids.append(_spec(0, lerpf(0.10, 0.45, u), lerpf(0.9, 3.4, a), Vector3(lerpf(0.4, 0.9, u) * (1 if w > 0.25 else -1), 0.55, lerpf(-0.9, 0.9, w)), Vector3(0, 0.16, 0), girth))
				"extra": did = L > 12.0; if did: ts.append(_spec(0, L * lerpf(0.36, 0.62, u), lerpf(1.1, 4.8, a), Vector3(lerpf(0.75, 0.25, w), 0.75, 0.35), Vector3(-0.1, 0.12, 0), girth))
				"drop":
					did = L > 14.0
					if did: ts.append(_spec(0, L * lerpf(0.40, 0.66, u), lerpf(1.6, 5.8, a), Vector3(lerpf(0.35, -0.05, w), -1.0, lerpf(0.05, 0.6, w)), Vector3(-0.22, 0, lerpf(-0.30, 0.10, u)), girth)); ts[-1].r = float(ts[-1].r) * 1.15; ts[-1]["club"] = 0.6 if w > 0.5 else 0.12
				"crab": did = L > 10.0; if did: ts.append(_spec(9, L * lerpf(0.84, 0.90, u), lerpf(1.1, 2.9, a), Vector3(0.12, 1.0, -0.25), Vector3(-0.05, 0, -0.1), girth))
				"blade":
					var b = _find(ts, no); did = b != null and float(b.len) > 3.0
					if did: b.flat = 1.0 + 1.0 * a
				"palm": sd.palm = 1.05 * a; did = L > 14.0
				"junk":
					for i in 1 + roundi(a * 3.4):
						var an := (u + i * 0.37) * TAU; ts.append(_spec(0, 0.75 + fmod(w * 7.3 + i * 0.83, 2.6), (0.5 + 1.9 * fmod(u * 5.7 + i * 0.61, 1.0)) * (0.7 + 0.5 * a), Vector3(cos(an), 0.35, sin(an)), Vector3(0, 0.15, 0), girth))
			if did: marks.append({"k": o.k, "side": s, "n": no, "a": a, "up": 1 if float(sd.wide) > wide else 0})
	# ---- what this year alone did to him: a knock in the velvet, or a tine snapped off fighting
	if age > 1 and r.randf() < 0.03:
		var s := r.randi_range(0, 1); _stunt(sides[s], r.randf_range(0.62, 0.8), r.randf_range(0.5, 0.7), 1); sides[s].amp = 0.12; marks.append({"k": "short", "side": s, "n": 0, "a": 1.0, "up": 0})
	if r.randf() < (0.02 if age == 1 else minf(0.02 + 0.012 * age, 0.075)):
		var s := r.randi_range(0, 1); var ts: Array = sides[s].tines; var no := r.randi_range(1, 4); var b = _find(ts, no)
		if b != null and float(b.len) > 2.5: b.cut = r.randf_range(0.22, 0.7); b.kids = []; marks = marks.filter(func(o): return not (int(o.side) == s and (o.k == "split" and no == 1 or o.k in ["kicker", "blade"] and int(o.n) == no))); marks.append({"k": "broken", "side": s, "n": no, "a": 1.0, "up": 0})
		elif no == 4 and beam > 13.0 and _find(ts, 9) == null: sides[s].cut = r.randf_range(0.80, 0.90); marks.append({"k": "broken", "side": s, "n": 0, "a": 1.0, "up": 0})
	for sd in sides:      # a broken beam loses whatever stood past the break, and nubs too small to see are left off
		sd.tines = (sd.tines as Array).filter(func(t): return float(t.len) >= 0.4 and float(t.at) < float(sd.beam) * float(sd.cut) - 0.6 and float(t.at) > 0.5)
	var dark := clampf(float(g.dark) + _bell(r, 0.07), 0.0, 1.0)
	var tone := Color(0.69, 0.575, 0.42).lerp(Color(0.42, 0.295, 0.185), dark)
	return _tidy({"age": age, "seed": int(g.seed), "sides": sides, "marks": marks, "pearl": clampf(float(g.pearl) + 0.05 * (age - 4), 0.05, 1.0), "dark": dark, "tone": [tone.r, tone.g, tone.b]})

# one tine: which it is (1-5 the regular ones, 9 the claw at the tip, 0 anything that shouldn't be there), how far along
# whatever it grows from (inches on a beam, a fraction on another tine), how long, which way it sets off and how it bends
static func _spec(n: int, at: float, ln: float, way: Vector3, bend: Vector3, girth: float) -> Dictionary:
	return {"n": n, "at": at, "len": ln, "way": [way.x, way.y, way.z], "bend": [bend.x, bend.y, bend.z], "r": (0.195 + 0.039 * ln) * lerpf(0.62, 1.12, clampf((girth - 1.8) / 3.0, 0, 1)), "flat": 1.13, "cut": 1.0, "club": 0.0, "kids": []}
static func _find(ts: Array, n: int):
	for t in ts: if int(t.n) == n: return t
	return null
static func _drop(ts: Array, n: int) -> bool:
	var t = _find(ts, n); if t != null: ts.erase(t)
	return t != null
static func _stunt(sd: Dictionary, beam: float, tine: float, lose: int) -> void:
	var L := float(sd.beam); sd.beam = L * beam; sd.wide = float(sd.wide) * lerpf(1.0, beam, 0.55); sd.girth = float(sd.girth) * lerpf(1.0, beam, 0.35)
	for t in sd.tines: t.at = float(t.at) * (beam if int(t.n) != 1 else 1.0); t.len = float(t.len) * tine; t.r = float(t.r) * lerpf(1.0, tine, 0.5)
	for i in lose:      # and it carries fewer points
		for n in [5, 4, 3]: if (sd.tines as Array).size() > 1 and _drop(sd.tines, n): break

## ---------------------------------------------------------------- the curves both the tape and the drawing use
class Limb:
	var c := PackedVector3Array(); var t := PackedVector3Array(); var n := PackedVector3Array(); var b := PackedVector3Array()      # middle, heading, and the two axes across it
	var ra := PackedFloat32Array(); var rb := PackedFloat32Array(); var ds := 1.0; var long := 1.0; var spec := {}; var kids: Array = []; var from := 0.0; var host: Limb; var at := 0.0; var way := Vector3.UP; var root := 0.3
	func spot(s: float) -> Array:
		var x := clampf(s / ds, 0.0, c.size() - 1.001); var i := int(x); var f := x - i
		return [c[i].lerp(c[i + 1], f), t[i].lerp(t[i + 1], f).normalized(), n[i], b[i], lerpf(ra[i], ra[i + 1], f), lerpf(rb[i], rb[i + 1], f)]

static func _beam(sd: Dictionary) -> Limb:
	var m := Limb.new(); var L := float(sd.beam); m.long = L * float(sd.cut); m.spec = sd; m.ds = L / STEPS; var reach := lerpf(0.13, 1.0, smoothstep(2.0, 15.5, L)) * (0.85 if sd.tines.is_empty() else 1.0)
	# a short antler is only the first stretch of the road a long one takes: back, up and out, round, then ahead and in
	var a0 := deg_to_rad(float(sd.lean)); var fall := float(sd.fall); var turn := float(sd.turn); var curl := float(sd.curl); var tip := deg_to_rad(float(sd.tip)); var amp := float(sd.amp); var w0 := float(sd.wob[0]); var w1 := float(sd.wob[1])
	var spike: bool = sd.tines.is_empty() and L < 13.0; var lat := PackedFloat32Array(); var x := 0.0; var far := 0.05; var over := maxf(0.0, L - 17.0); curl += over * 0.05; a0 += over * 0.012; fall -= over * 0.09      # the long ones wrap round more, they don't just stick out further
	for i in STEPS:
		var t := (i + 0.5) / STEPS * reach; var l := cos(PI * 0.5 * (t - 0.16) / (turn - 0.16)); if l < 0.0: l = -0.84 * curl * (t - turn) / (1.0 - turn)
		lat.append(l); x += l * m.ds; far = maxf(far, x)
	var r0 := float(sd.girth) / TAU; var out := clampf((float(sd.wide) * 0.5 + r0 * 0.85 - FOOT_X) / far, 0.12, 0.90 if L > 9.0 else 0.56)
	var p := Vector3.ZERO; m.c.append(p); var ways := PackedVector3Array()
	for i in STEPS:
		var t := (i + 0.5) / STEPS * reach; var th := a0 * exp(-fall * pow(t, 1.55)) + tip * smoothstep(0.55, 1.0, t) - 0.03
		if spike: th = lerpf(a0 - 0.69, 1.52 + (a0 - 2.79) * 0.8, sqrt((i + 0.5) / STEPS))      # spikes just go up, a touch back, and out
		th += amp * sin(t * 7.0 + w0); var l := clampf(lat[i] * out + amp * 0.7 * sin(t * 8.0 + w1), -0.90, 0.90); var k := sqrt(1.0 - l * l)
		var d := Vector3(l, k * sin(th), -k * cos(th)); ways.append(d); p += d * m.ds; m.c.append(p)
	for i in STEPS + 1: m.t.append((ways[maxi(i - 1, 0)] + ways[mini(i, STEPS - 1)]).normalized())
	# axes carried along without twisting, then turned so that the first one points up two thirds of the way out
	var nn := (Vector3.UP - m.t[0] * m.t[0].y).normalized(); var ns := PackedVector3Array()
	for i in STEPS + 1: nn = (nn - m.t[i] * nn.dot(m.t[i])).normalized(); ns.append(nn)
	var j := int(STEPS * 0.66); var up := (Vector3.UP - m.t[j] * m.t[j].y).normalized(); var an := atan2(up.dot(m.t[j].cross(ns[j])), up.dot(ns[j]))
	var ov := float(sd.oval); var palm := float(sd.palm)
	for i in STEPS + 1:
		var s := i * m.ds; var t := float(i) / STEPS; var r := r0 * _taper(t); var bb := m.t[i].cross(ns[i]); m.n.append(ns[i] * cos(an) + bb * sin(an)); m.b.append(bb * cos(an) - ns[i] * sin(an))
		for q in sd.tines: var e := (s - float(q.at)) / (0.55 + float(q.r) * 1.6); r += float(q.r) * 0.17 * exp(-e * e) * _taper(t)      # a little swelling where a tine stands
		var web := palm * smoothstep(0.38, 0.62, t) * (1.0 - smoothstep(0.66, 0.92, t)) * (1.0 + 0.18 * sin(t * 31.0 + w0)); m.ra.append(r * ov * (1.0 + web)); m.rb.append(r / ov / (1.0 + 0.22 * web)); m.c[i] += m.n[i] * r * web * 0.75      # a palmated beam is webbed out along its top
	for q in sd.tines: m.kids.append(_tine(m, q, float(q.at)))
	return m
static func _taper(t: float) -> float: return 1.0 - 0.36 * t - 0.64 * pow(t, 6.0)

static func _tine(host: Limb, q: Dictionary, at: float) -> Limb:
	var m := Limb.new(); m.spec = q; m.host = host; m.at = at; var h := host.spot(at); var T: Vector3 = h[1]; var d := Vector3(q.way[0], q.way[1], q.way[2]).normalized(); var k := d.dot(T); var lim := 0.70
	if absf(k) > lim: var side := d - T * k; side = (h[2] as Vector3) if side.length() < 0.05 else side.normalized(); d = T * lim * signf(k) + side * sqrt(1.0 - lim * lim)      # never flat along what it grows from
	var r := minf(float(q.r), 0.80 * minf(h[4], h[5])); var ln := float(q.len); var flat := float(q.flat); var club := float(q.club); m.way = d; m.root = r
	# where its middle comes out through the skin of the beam
	var wd := d - T * d.dot(T); var ex := wd.dot(h[2]) / float(h[4]); var ey := wd.dot(h[3]) / float(h[5]); m.from = 1.0 / sqrt(ex * ex + ey * ey)
	var full := m.from + ln; m.long = m.from + ln * float(q.cut); var N := 12; m.ds = full / N
	var bend := Vector3(q.bend[0], q.bend[1], q.bend[2]); bend -= d * bend.dot(d); var wide := (T - d * d.dot(T)).normalized()
	for i in N + 1:
		var s := i * m.ds; var x := clampf((s - m.from) / ln, 0.0, 1.0); var past := maxf(s - m.from, 0.0); m.c.append(h[0] + d * s + bend * past * past / ln)
		var t := (d + bend * 2.0 * past / ln).normalized(); m.t.append(t); var a := (wide - t * wide.dot(t)).normalized(); m.n.append(a); m.b.append(t.cross(a))
		var rr := r * _point(x, club); m.ra.append(rr * lerpf(flat, 1.0, x * x)); m.rb.append(rr / lerpf(lerpf(1.0, flat, 0.55), 1.0, x * x))
	for q2 in q.kids: m.kids.append(_tine(m, q2, m.from + float(q2.at) * ln))
	return m
static func _point(x: float, club: float) -> float: return 1.0 - 0.60 * x - 0.40 * pow(x, 5.0) + club * 1.5 * x * x * (1.0 - pow(x, 9.0))

static func _length(m: Limb, a: float) -> float:      # along the middle of a tine, from s = a to its tip
	var p: Vector3 = m.spot(a)[0]; var sum := 0.0; var i := int(a / m.ds) + 1
	while i * m.ds < m.long - 0.001: sum += p.distance_to(m.c[i]); p = m.c[i]; i += 1
	return sum + p.distance_to(m.spot(m.long)[0])
static func _round(m: Limb, a: float, b: float) -> float:      # the smallest way round between two places
	var best := 99.0; var lo := clampi(ceili(a / m.ds), 0, m.c.size() - 1); var hi := clampi(floori(b / m.ds), lo, m.c.size() - 1)
	for i in range(lo, hi + 1): var x := m.ra[i]; var y := m.rb[i]; best = minf(best, PI * (3.0 * (x + y) - sqrt((3.0 * x + y) * (x + 3.0 * y))))
	return best

## ---------------------------------------------------------------- the score sheet
static func _eighth(x: float) -> float: return roundf(x * 8.0) / 8.0
static func measure(shape: Dictionary) -> Dictionary:
	var limbs := []; var beams := []; var gs := []; var hs := []; var pts := []; var odd := 0.0; var best := 0.0; var base := 0.0; var strays := 0
	for s in 2:
		var m := _beam(shape.sides[s]); limbs.append(m); var last := int(m.long / m.ds); var sum := 0.0; var was := Vector3.ZERO; var end: Vector3 = m.spot(m.long)[0]
		for i in last + 1:      # the tape runs down the outside of the beam
			var o := Vector3(1, 0, 0) - m.t[i] * m.t[i].x; var p := m.c[i] + o.normalized() * m.rb[i]
			if i > 0: sum += p.distance_to(was)
			was = p
		beams.append(_eighth(sum + was.distance_to(end))); var reg := []; var count := 1 if beams[s] >= 1.0 else 0; var todo: Array = m.kids.duplicate()
		while not todo.is_empty():
			var k: Limb = todo.pop_back(); todo.append_array(k.kids); var ln := _eighth(_length(k, k.from)); if ln < 1.0: continue
			count += 1; best = maxf(best, ln)
			if int(k.spec.n) > 0: reg.append([k.at, ln, int(k.spec.n)])
			else: odd += ln; strays += 1
		reg.sort_custom(func(a, b): return a[0] < b[0]); pts.append(count); var g := []; var stand := [m.long, m.long, m.long, m.long]; var brow := not reg.is_empty() and int(reg[0][2]) == 1
		if not reg.is_empty() and not brow: g.append(0.0)      # no brow tine: the first one counted is still his G2
		for q in reg:
			if g.size() < 4: stand[g.size()] = q[0]
			g.append(q[1])
		gs.append(g); var h := []; var tip := m.long; var foot := 0.75 * float(shape.sides[s].girth) / 4.0 + 0.35
		if reg.is_empty(): for f in [0.12, 0.3, 0.5, 0.7]: h.append(_eighth(_round(m, maxf(foot, tip * f - m.ds), maxf(foot, tip * f + m.ds))))
		else:
			if not brow: stand[0] = stand[1]
			h.append(_eighth(_round(m, foot, stand[0]))); h.append(_eighth(_round(m, stand[0], stand[1])) if brow else h[0])
			for i in [2, 3]:      # with no tine on the far side of the spot, halfway to the tip is where the tape goes
				var a: float = minf(stand[i - 1], tip); var b: float = stand[i]
				if b < tip - 0.1: h.append(_eighth(_round(m, a, b)))
				else: var mid := lerpf(a, tip, 0.5) if a < tip - 0.1 else lerpf(stand[1] if stand[1] < tip - 0.1 else stand[0], tip, 0.6); h.append(_eighth(_round(m, mid - m.ds * 0.6, mid + m.ds * 0.6)))
		hs.append(h); base = maxf(base, h[0])
	var a: Limb = limbs[0]; var b: Limb = limbs[1]; var spread := 0.0
	for i in STEPS + 1:
		if i * a.ds <= a.long or i * b.ds <= b.long:
			var ia := mini(i, int(a.long / a.ds)); var ib := mini(i, int(b.long / b.ds)); spread = maxf(spread, a.c[ia].x + b.c[ib].x + 2.0 * FOOT_X - a.rb[ia] - b.rb[ib])
	spread = _eighth(spread); var gross := float(beams[0]) + float(beams[1]) + minf(spread, maxf(beams[0], beams[1])); var off := absf(float(beams[0]) - float(beams[1]))
	for i in maxi(gs[0].size(), gs[1].size()): var x: float = gs[0][i] if i < gs[0].size() else 0.0; var y: float = gs[1][i] if i < gs[1].size() else 0.0; gross += x + y; off += absf(x - y)
	for i in 4: gross += float(hs[0][i]) + float(hs[1][i]); off += absf(float(hs[0][i]) - float(hs[1][i]))
	# gross is every inch he grew. Net keeps only the regular ones that match, and takes the odd ones off
	return {"gross": gross + odd, "net": maxf(0.0, gross - off - odd), "points": int(pts[0]) + int(pts[1]), "left": pts[0], "right": pts[1], "beams": beams, "spread": spread, "tine": best, "base": base, "g": gs, "h": hs, "inch": maxf(beams[0], beams[1]), "odd": odd, "strays": strays}

## ---------------------------------------------------------------- how a hunter would put it
static func _say(shape: Dictionary, m: Dictionary) -> Array:      # [how striking, the words, one word for his name]
	var o := []; var age := int(shape.age); var spike := int(m.points) <= 2; var tines := {}; var sp := float(m.spread); var beam := maxf(m.beams[0], m.beams[1])
	for s in 2: for t in shape.sides[s].tines: if int(t.n) > 0: tines[s * 10 + int(t.n)] = float(t.len)
	for q in shape.marks:
		var s := int(q.side); var two: bool = shape.marks.any(func(p): return p.k == q.k and int(p.side) == 1 - s); var side: String = SIDE[s]
		if two and s == 1: continue
		match str(q.k):
			"drop": o.append([10, "drop tine" if not two else "two drop tines", "droptine"])
			"club": o.append([9.5, "stunted %s side" % side, "crooked"])
			"broken": o.append([7.5, "broken %s beam" % side if int(q.n) == 0 else ("broken %s brow" % side if int(q.n) == 1 else "broken %s G%d" % [side, int(q.n)]), "broken"])
			"nobrow": if not shape.marks.any(func(p): return p.k == "club"): o.append([8, "no brow tines" if two else "no %s brow" % side, "crooked"])
			"split": o.append([8.5, "split brows" if two else "split %s brow" % side, "split-brow"])
			"crab": o.append([6.5, "crab claws" if two else "crab claw on the %s" % side, "crab-claw"])
			"kicker": o.append([6 + float(q.a), "kicker off the %s G%d" % [side, int(q.n)], "kicker"])
			"extra": o.append([6.2 + float(q.a), "odd point on the %s beam" % side, "crooked"])
			"palm": o.append([8, "palmated %s beam" % side, "palmated"])
			"junk": o.append([6.0 + 2.0 * float(q.a), "trash at the %s base" % side, "gnarly"])
			"blade": if float(q.a) > 0.4: o.append([4.5, "bladed %s G%d" % [side, int(q.n)], "bladed"])
	var l: float = float(m.beams[0]) + (m.g[0] as Array).reduce(func(x, y): return x + y, 0.0); var r: float = float(m.beams[1]) + (m.g[1] as Array).reduce(func(x, y): return x + y, 0.0); var gap := absf(l - r) / maxf(maxf(l, r), 0.1)
	if gap > 0.17 and not o.any(func(x): return str(x[1]).begins_with("stunted") or str(x[1]).begins_with("broken")): o.append([6.5 + 8.0 * gap, "short %s side" % SIDE[0 if l < r else 1], "crooked"])
	for q in shape.marks: if q.k == "tilt" and float(q.a) > 0.4: o.append([5.5, "lopsided", "crooked"])
	if spike: o.append([3, "short spikes" if beam < 3.0 else ("long spikes" if beam > 7.0 else "spikes"), "short" if beam < 3.0 else ("long" if beam > 7.0 else "")]); return o
	if age >= 3 and sp >= 17.9: o.append([5 + (sp - 17.9), "wide", "wide"])
	elif age >= 3 and sp <= 14.0: o.append([5 + (14.0 - sp), "narrow", "narrow"])
	elif sp <= 11.5: o.append([5, "tight basket", "basket"])
	if float(m.tine) > 10.0 or float(m.tine) > beam * 0.48: o.append([4.8 + maxf(0, float(m.tine) - 10.0) * 0.6, "tall", "tall"])
	elif age >= 3 and float(m.tine) < beam * 0.30: o.append([4.6, "short tines", "low"])
	if float(m.base) >= 5.05: o.append([5 + (float(m.base) - 5.05) * 3.0, "heavy", "heavy"])
	elif age >= 4 and float(m.base) < 3.9: o.append([4.2, "thin beams", "thin"])
	if tines.has(1) and tines.has(11) and tines[1] + tines[11] > beam * 0.46: o.append([4.7, "long brows", "long-brow"])
	elif age >= 3 and tines.has(1) and tines.has(11) and tines[1] + tines[11] < beam * 0.20: o.append([4.1, "short brows", ""])
	if float(shape.dark) > 0.82: o.append([3.5, "dark antlers", "dark"])
	elif float(shape.dark) < 0.18: o.append([3.5, "white antlers", "white"])
	return o
static func words(shape: Dictionary) -> Array:
	var m := measure(shape); var o := _say(shape, m); o.sort_custom(func(a, b): return a[0] > b[0]); var out := []
	for q in o:
		if out.size() < 4 and not q[1] in out: out.append(q[1])
	return out if not out.is_empty() else (["clean and even"] if float(m.net) > 0.93 * float(m.gross) else ["ordinary %s" % _num(m.points)])
static func _num(n) -> String: return COUNT[clampi(int(n), 0, 20)]
static func name_of(shape: Dictionary) -> String:
	var m := measure(shape); var o := _say(shape, m); o.sort_custom(func(a, b): return a[0] > b[0]); var w := ""
	for q in o: if str(q[2]) != "": w = str(q[2]); break
	if int(m.points) <= 2: return "the %sspike" % (w + " " if w != "" else "")
	if int(m.left) == 2 and int(m.right) == 2: return "the forkhorn" if w in ["", "basket", "tall"] else "the %s forkhorn" % w
	return "the %s %s" % [w if w != "" else ("clean" if float(m.net) > 0.93 * float(m.gross) else "plain"), _num(m.points)]

## ---------------------------------------------------------------- drawing them
class Build:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var left := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var flip := 1.0; var foot := Vector3.ZERO; var cs := {}; var coarse := false
	func ring(nu: int) -> Array:      # the cosines and sines for a ring of so many corners
		if not cs.has(nu):
			var a := PackedVector2Array(); for i in nu + 1: a.append(Vector2.from_angle(TAU * (i % nu) / nu))
			cs[nu] = a
		return [cs[nu]]
	# a sleeve of rings: works out smooth normals from the shape itself, then turns it into model space
	func sleeve(p: PackedVector3Array, tex: PackedVector2Array, cc: PackedColorArray, nu: int, first: PackedVector3Array, tip: Vector3) -> void:
		var w := nu + 1; var rows := p.size() / w; var at := v.size(); var k := Vector3(INCH * flip, INCH, INCH); var mir := Vector3(flip, 1, 1)
		for j in rows:
			var up := mini(j + 1, rows - 1) * w; var dn := maxi(j - 1, 0) * w; var me := j * w
			for i in w:
				var q := p[me + i]; v.append(q * k + foot); var nn: Vector3
				if j == rows - 1: nn = tip
				elif j == 0 and not first.is_empty(): nn = first[i]
				else: nn = (p[me + (i + 1) % nu] - p[me + (i + nu - 1) % nu]).cross(p[up + i] - p[dn + i]).normalized()
				n.append(nn * mir)
		uv.append_array(tex); col.append_array(cc)
		for j in rows - 1:
			for i in nu:
				var a := at + j * w + i; var b := a + w
				if flip > 0.0: ix.append_array([a, b, a + 1, a + 1, b, b + 1])
				else: ix.append_array([a, a + 1, b, a + 1, b + 1, b])

# the same antlers with about a quarter of the triangles, for a deer a long way off
static func far(shape: Dictionary, foot := Vector3(0.036, 1.30, -0.60)) -> ArrayMesh: return mesh(shape, foot, true)
static func mesh(shape: Dictionary, foot := Vector3(0.036, 1.30, -0.60), coarse := false) -> ArrayMesh:
	var o := Build.new(); o.coarse = coarse
	for s in 2:
		o.flip = 1.0 if s == 1 else -1.0; o.foot = Vector3(foot.x * o.flip, foot.y, foot.z); var m := _beam(shape.sides[s]); _draw_beam(o, m, shape); var todo: Array = m.kids.duplicate()
		while not todo.is_empty(): var k: Limb = todo.pop_back(); todo.append_array(k.kids); _draw_tine(o, k, shape, m)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = o.v; a[Mesh.ARRAY_NORMAL] = o.n; a[Mesh.ARRAY_TEX_UV] = o.uv; a[Mesh.ARRAY_TEX_UV2] = o.left; a[Mesh.ARRAY_COLOR] = o.col; a[Mesh.ARRAY_INDEX] = o.ix
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

static func _lump(i: int, j: int, k: int) -> float: var x := sin(i * 12.9898 + j * 78.233 + (k % 997) * 3.17) * 43758.5453; return x - floorf(x)
static func _draw_beam(o: Build, m: Limb, shape: Dictionary) -> void:
	var L := m.long; var nu := 8 if o.coarse else 16; var cs: PackedVector2Array = o.ring(nu)[0]; var pearl := (0.40 + 0.60 * float(shape.pearl)) * clampf(float(m.spec.girth) * 0.45 - 0.75, 0.15, 1.0); var sd: Dictionary = m.spec; var sq := int(sd.seed); var r0 := float(sd.girth) / TAU; var k := minf(r0 / 0.66, L * 0.12)
	var rows := []; var p := PackedVector3Array(); var tex := PackedVector2Array(); var cc := PackedColorArray()      # rows: how far along, how much fatter, how lumpy
	for q in [[-1.0, 0.92, 0.0], [-0.45, 0.90, 0.0], [-0.06, 0.98, 0.0], [0.03, 1.20, 0.30], [0.14, 1.38, 0.40], [0.28, 1.38, 0.44], [0.44, 1.18, 0.34], [0.66, 1.07, 0.20]] if not o.coarse else [[-1.0, 0.92, 0.0], [0.0, 1.05, 0.0], [0.2, 1.42, 0.4], [0.6, 1.08, 0.0]]: rows.append([q[0] * (k if q[0] > 0 else 1.0), q[1], q[2]])
	var broke := float(sd.cut) < 0.999; var a: float = rows[-1][0]; var turns := clampi(int(L * 1.3), 9, 30) if not o.coarse else clampi(int(L * 0.75), 5, 16)
	for i in turns: rows.append([lerpf(a, L * (0.93 if not broke else 0.99), (i + 1.0) / turns), 1.0, 0.13 * pearl])
	if not broke: rows.append_array([[L * 0.965, 1.0, 0.0], [L * 0.988, 1.0, 0.0], [L, 0.0, 0.0]] if not o.coarse else [[L, 0.0, 0.0]])
	else: rows.append_array([[L * 0.999, 0.97, 0.0], [L, 0.0, 0.0]])
	var into := (m.t[0] * 0.6 + Vector3(0, 0.8, 0)).normalized(); var j := 0
	for q in rows:
		var s: float = q[0]; var h := m.spot(maxf(s, 0.0)); var c: Vector3 = h[0]; if s < 0.0: c += into * s
		var t := clampf(s / L, 0.0, 1.0); var x: Vector3 = h[2] * (float(h[4]) * float(q[1])); var y: Vector3 = h[3] * (float(h[5]) * float(q[1])); var bump: float = q[2] * (1.0 - smoothstep(0.05, 0.45, t) if s > 0.7 else 1.0)
		var col := Color(t, pearl * (1.0 - smoothstep(0.20, 0.56, t)) + (0.45 if s < 0.70 * k else 0.0), clampf(1.0 - t * 1.25, 0.0, 1.0), 1.0); if s < -0.01: col = Color(0, 0.0, 1.0, 1.0)
		if broke and t > 0.985: col = Color(1, 1, 0, 1)
		for i in nu + 1:
			var e := x * cs[i].x + y * cs[i].y; if bump > 0.0: e *= 1.0 + bump * (_lump(i % nu, 1 if j < 7 else j, sq) * 0.75 + _lump(i % nu, j, sq) * 0.45 - 0.55)
			if s > 0.0 and s < 0.7 * k: e += m.t[0] * ((_lump(i % nu, 2, sq) - 0.5) * 0.18 * k)      # the burr is knobbly, not a collar
			if broke and t > 0.985: e += m.t[-1] * (_lump(i % nu, 3, sq) * 0.32 - 0.16)
			p.append(c + e); tex.append(Vector2(float(i) / nu, s * INCH)); o.left.append(Vector2((L - s) * INCH, 0.0)); cc.append(col)
		j += 1
	o.sleeve(p, tex, cc, nu, PackedVector3Array(), m.spot(L)[1])

# a tine doesn't just poke out of the beam. Its first ring lies on the beam's skin, facing the way the skin does, and the
# next few sweep up from there into the wall of the tine
static func _draw_tine(o: Build, m: Limb, shape: Dictionary, beam: Limb) -> void:
	var small := m.long - m.from < 2.0; var nu := (8 if small else 11) if not o.coarse else (5 if small else 6); var w := nu + 1; var cs: PackedVector2Array = o.ring(nu)[0]; var host := m.host; var h := host.spot(m.at); var P: Vector3 = h[0]; var T: Vector3 = h[1]; var d := m.way; var ln := m.long - m.from
	var N: Vector3 = h[2]; var B: Vector3 = h[3]; var ha := float(h[4]); var hb := float(h[5]); var X: Vector3 = m.n[0] * m.ra[0]; var Y: Vector3 = m.b[0] * m.rb[0]; var skirt := minf(m.root * 1.15 + 0.10, ln * 0.4)
	var dx := d.dot(N) / ha; var dy := d.dot(B) / hb; var dd := dx * dx + dy * dy; var skin := PackedVector3Array(); var knee := PackedVector3Array(); var face := PackedVector3Array(); var high := PackedFloat32Array(); var mean := 0.0
	for i in nu:
		var e := X * cs[i].x + Y * cs[i].y; var ex := e.dot(N) / ha; var ey := e.dot(B) / hb; var half := (ex * dx + ey * dy) / dd; var up := -half + sqrt(maxf(0.0, half * half - (ex * ex + ey * ey - 1.0) / dd)); up = minf(up, m.from + ln * 0.55)
		var q := P + e + d * up; var off := q - P; var nn := (N * (off.dot(N) / (ha * ha)) + B * (off.dot(B) / (hb * hb))).normalized(); var run := e.normalized(); run = (run - nn * run.dot(nn)).normalized()
		var a := q + run * skirt; var g := host.spot(m.at + (a - P).dot(T)); var gt: Vector3 = g[1]; var v: Vector3 = a - (g[0] as Vector3); v = (v - gt * v.dot(gt)).normalized(); var ca := v.dot(g[2]) / float(g[4]); var cb := v.dot(g[3]) / float(g[5])
		skin.append(g[0] + gt * (a - (g[0] as Vector3)).dot(gt) + v * (1.0 / sqrt(ca * ca + cb * cb) - 0.035 * minf(1.0, ha * 1.6))); face.append(((g[2] as Vector3) * ca / float(g[4]) + (g[3] as Vector3) * cb / float(g[5])).normalized()); knee.append(q); high.append(up); mean += up / nu
	var start := mean + skirt; var broke := float(m.spec.cut) < 0.999; var fil := 3 if not o.coarse else 1; var turns := (3 if small else clampi(int(ln * 0.95), 5, 9)) if not o.coarse else (2 if small else 4); var hs := []
	for i in turns + 1: hs.append(lerpf(start, m.long * (0.985 if broke else 0.93), float(i) / turns))
	if broke: hs.append(m.long)
	else: hs.append_array([m.long * 0.972, m.long * 0.992, m.long] if not o.coarse else [m.long])
	var wall := PackedVector3Array(); var rows := hs.size(); var p := PackedVector3Array(); var tex := PackedVector2Array(); var cc := PackedColorArray(); var pearl := (0.40 + 0.60 * float(shape.pearl)) * clampf(float(beam.spec.girth) * 0.45 - 0.75, 0.15, 1.0); var sq := int(m.at * 977.0) + 31; var low := clampf(m.at / beam.long, 0, 1) if host == beam else 0.4
	for j in rows:
		var s: float = hs[j]; var q := m.spot(s); var x: Vector3 = q[2] * float(q[4]); var y: Vector3 = q[3] * float(q[5]); if j == rows - 1: x = Vector3.ZERO; y = Vector3.ZERO
		var fade := pow(maxf(0.0, 1.0 - float(j) / (rows - 2)), 1.6)
		for i in nu:
			var at: Vector3 = q[0] + x * cs[i].x + y * cs[i].y + (q[1] as Vector3) * ((high[i] - mean) * fade); if broke and j == rows - 2: at += (q[1] as Vector3) * (_lump(i, 5, sq) * 0.34 - 0.17)
			wall.append(at)
	var rough := pearl * (1.0 - smoothstep(0.18, 0.56, low)); var stain := clampf(1.0 - low * 1.1, 0.12, 1.0)
	for j in fil + rows:
		var u := float(j) / fil; var s: float = lerpf(mean, start, u) if j < fil else hs[j - fil]; var t := clampf((s - m.from) / ln, 0, 1) * smoothstep(0.0, 1.0, minf(u, 1.0)); var c := Color(t, rough * (1.0 - smoothstep(0.0, 0.45, t)), stain * (1.0 - smoothstep(0.0, 0.8, t)), 1.0)
		if j < fil: c.r = lerpf(clampf(m.at / host.long, 0, 1), t, smoothstep(0, 1, u)) if host == beam else t; c.b = lerpf(clampf(1.0 - low * 1.25, 0, 1), c.b, u)
		if broke and j >= fil + rows - 2: c = Color(1, 1, 0, 1)
		for i in w:
			var k := i % nu
			if j < fil: p.append(skin[k] * (1.0 - u) * (1.0 - u) + knee[k] * 2.0 * u * (1.0 - u) + wall[k] * u * u)
			else: p.append(wall[(j - fil) * nu + k])
			tex.append(Vector2(float(i) / nu, (s - mean) * INCH + 0.05))
			o.left.append(Vector2((m.long - s) * INCH, 0.0)); cc.append(c)
	face.append(face[0]); o.sleeve(p, tex, cc, nu, face, m.spot(m.long)[1])
