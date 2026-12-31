extends RefCounted
## Who each deer is. What he was born with stays for life: his frame, his coat, the white patch on his ribs, the way his antlers want to
## grow. Age, the rut and the season are laid over that, so the same buck can be known again next November.
const Horns := preload("res://scripts/horns.gd"); const Hide := preload("res://scripts/hide.gd")
static func _bell(r: RandomNumberGenerator, wide := 1.0) -> float: return snappedf(clampf(r.randfn(), -2.2, 2.2) * wide, 0.001)
static func born(r: RandomNumberGenerator, doe: bool) -> Dictionary:
	var q := {"s": snappedf(r.randf() * 50.0, 0.001), "frame": snappedf(1.0 + _bell(r, 0.026), 0.001), "build": _bell(r, 0.62), "tone": _bell(r, 0.5), "red": _bell(r, 0.5), "legs": _bell(r, 0.5), "white": _bell(r, 0.5), "black": _bell(r, 0.5), "salt": _bell(r, 0.5), "patch": 0.0, "ear": 0}
	var u := r.randf(); if u < 0.02: q.patch = snappedf(r.randf_range(0.42, 0.62), 0.01)      # a small white spot or two
	elif u < 0.032: q.patch = snappedf(r.randf_range(0.7, 1.0), 0.01)      # part piebald: rare, but Maryland has them
	u = r.randf(); if u < 0.14: q.ear = 1 if u < 0.07 else 2      # a torn ear, left or right
	if not doe: q["horn"] = Horns.genes(r)
	return q
static var _racks := {}
static func rack(q: Dictionary, age: int) -> Dictionary:
	var k := "%d %d %.3f" % [int(q.horn.seed), age, float(q.frame)]
	if not _racks.has(k): _racks[k] = Horns.grow(q.horn, age, 1.0 + (float(q.frame) - 1.0) * 1.6)
	return _racks[k]
static var _tape := {}
static func measured(q: Dictionary, age: int) -> Dictionary:
	var k := "%d %d %.3f" % [int(q.horn.seed), age, float(q.frame)]
	if not _tape.has(k): _tape[k] = Horns.measure(rack(q, age))
	return _tape[k]
## A buck from a save made before every deer was his own: find him antlers with the points he was known for
static func like(was: String, age: int, sd: int, inch := 0.0) -> Dictionary:
	var want: Array = {"spike": [2, 8.0], "fork": [4, 40.0], "six": [6, 62.0], "eight": [8, 112.0], "ten": [10, 138.0], "wide": [11, 158.0]}.get(was, [8, 110.0]); var best := {}; var bd := 1e9
	for i in 70:
		var r := RandomNumberGenerator.new(); r.seed = sd * 1000 + i; var q := born(r, false); var m := measured(q, age); var d := absf(int(m.points) - int(want[0])) * 14.0 + absf(float(m.gross) - float(want[1])) * 0.5
		if was == "spike" and inch > 0: d = absf(int(m.points) - 2) * 10.0 + absf(float(m.inch) - inch) * 4.0
		if d < bd: bd = d; best = q
	return best
## How tall he stands, against a grown buck. A yearling is most of the way there; the last of it comes slowly
static func size(q: Dictionary, age: int, doe: bool, young := false, button := false) -> float:
	var f := float(q.get("frame", 1.0))
	if young: return (0.735 if button else 0.700) * f
	return ([0.0, 0.795, 0.835, 0.850, 0.855][clampi(age, 1, 4)] if doe else [0.0, 0.865, 0.915, 0.950, 0.975, 0.990][clampi(age, 1, 5)]) * f
## How the sculpture is mixed for him
static func shape(q: Dictionary, age: int, doe: bool, young: bool, button: bool, rut: float, day := 10) -> Dictionary:
	var b := float(q.build); var out := {}
	if young: out["fat"] = clampf(0.30 + 0.4 * b, 0, 0.9); out["ped"] = 1.5 if button else 0.0; return out
	var old := [0.0, 0.0, 0.0, 0.10, 0.22, 0.42, 0.65, 0.85, 1.0][clampi(age, 0, 8)] as float
	if doe: out["doe"] = 1.0; out["fat"] = clampf(0.30 + 0.60 * b - 0.05 * maxf(age - 6, 0), 0, 1); out["lean"] = clampf(-0.35 * b + (0.35 if age == 1 else 0.0) + 0.10 * maxf(age - 6, 0), 0, 0.9); out["old"] = old * 0.5; return out
	var worn := smoothstep(12.0, 27.0, float(day))      # a rutting buck forgets to eat
	out["ped"] = 1.0; out["old"] = old; out["rut"] = clampf([0.0, 0.10, 0.38, 0.66, 0.86, 1.0][clampi(age, 0, 5)] * (0.62 + 0.45 * rut) + 0.10 * b, 0.0, 1.15)
	out["fat"] = clampf(0.10 + 0.07 * mini(age, 5) + 0.60 * b - 0.35 * worn, 0, 1); out["lean"] = clampf((0.45 if age == 1 else 0.10) - 0.40 * b + 0.30 * worn, 0, 1); return out
static func _mix(a: Vector3, b: Vector3, t: float) -> Vector3: return a.lerp(b, clampf(t, 0, 1))
## The four numbers' worth of colour the coat is painted from
static func coat(q: Dictionary, age: int, doe: bool, young: bool, rut: float) -> Array:
	var t := float(q.tone); var c := Vector3(0.124, 0.093, 0.066); c = _mix(c, Vector3(0.078, 0.055, 0.037), -t); c = _mix(c, Vector3(0.152, 0.117, 0.083), t); var red := float(q.red); c = _mix(c, Vector3(0.160, 0.094, 0.051), red * 0.75); c = _mix(c, Vector3(0.122, 0.101, 0.078), -red * 0.75)
	var l := Vector3(0.158, 0.101, 0.056) * (1.0 + 0.30 * t + 0.18 * float(q.legs)); var old := clampf((age - 4) / 4.0, 0, 1)
	return [Vector4(c.x, c.y, c.z, 0.72 + 0.20 * float(q.salt)), Vector4(l.x, l.y, l.z, 0.10 + 0.75 * old), Vector4(0.85 + 0.55 * float(q.white), 0.95 + 0.45 * float(q.black), 0.62 + 0.25 * float(q.legs), 0.0 if young else (0.30 if doe else clampf([0.0, 0.45, 0.75, 1.0, 1.15, 1.2][clampi(age, 0, 5)] * (0.7 + 0.4 * rut), 0, 1.2))), Vector4(float(q.s), float(q.patch), 0.0 if doe or young else rut * clampf((age - 1) / 3.0, 0, 1), 0.0)]
## What you'd remember about him besides his antlers
static func marks(q: Dictionary) -> Array:
	var o := []; var p := float(q.patch)
	if p > 0.65: o.append("white patches")
	elif p > 0.0: o.append("a white spot")
	if int(q.ear) > 0: o.append("a torn %s ear" % ["left", "right"][int(q.ear) - 1])
	var t := float(q.tone); if t < -0.45: o.append("a dark coat")
	elif t > 0.5: o.append("a pale coat")
	elif float(q.red) > 0.55: o.append("a reddish coat")
	elif float(q.red) < -0.6: o.append("a gray coat")
	if float(q.white) > 0.65: o.append("a big white throat")
	if float(q.build) > 0.62: o.append("a heavy body")
	elif float(q.build) < -0.62: o.append("a lanky body")
	return o
static func tell(q: Dictionary, age := -1) -> String:
	var o: Array = marks(q); if q.has("horn") and age > 0: o = (Horns.words(rack(q, age)) as Array).slice(0, 2) + o
	if o.is_empty(): return "Nothing odd about him" if q.has("horn") else "Nothing odd about her"
	var s := ", ".join(o.slice(0, 4)); return s.left(1).to_upper() + s.substr(1)
