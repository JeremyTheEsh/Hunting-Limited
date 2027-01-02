class_name Land
extends RefCounted
## The fixed piece of ground: heights, field edge, trees, deer trails.
const YD := 0.9144
var id := "farm"; var info := {}
var n: int
var cell: float
var half: float
var lim: float                 # how far out the deer can be
var walk: float                # how far out you can walk
var h: PackedFloat32Array
var routes: Array = []
var beds: Array = []
var first := {}; var laid := ""        # the trails as first drawn, and which save's trails are down now (trails.gd)
var thick: Array = []          # big thickets: [x, z, radius, kind]
var splat: Image; var zone: Image; var feel: Image
var names: Array = []; var data: PackedByteArray      # every plant, 6 bytes each: x, z (2 cm steps), size, turn
var cells := {}                # 32 m square -> [[name index, first record, count], ...]
# made the first time somebody asks about a square, since most of the property is never visited in one hunt
var brush := {}                # 8 m square -> places a deer might nibble
var stems := {}                # 4 m square -> [x, z, radius, height, twigs met per metre]: what an arrow has to get through
var hulks := {}                # 4 m square -> [x, z, radius, height] of the big downed logs and rocks, which nothing sees through
var trunks := {}               # 8 m square -> Vector3(x, z, radius)
var _done := {}
const TANGLE := {"slim1": [0.6, 7.0, 0.08], "gum0": [0.9, 4.6, 0.15], "gum1": [1.2, 7.0, 0.12], "holly0": [0.95, 2.7, 0.55], "holly1": [1.25, 4.9, 0.50], "holly2": [1.6, 8.0, 0.40], "ypine0": [0.50, 1.55, 0.50], "ypine1": [0.70, 2.6, 0.50], "ypine2": [1.05, 4.0, 0.50],
	"briar0": [1.15, 1.45, 0.75], "briar1": [0.90, 1.05, 0.70], "briar2": [1.05, 2.0, 0.75], "top0": [1.7, 1.2, 0.35], "top1": [1.3, 1.0, 0.35], "reed0": [0.6, 1.6, 0.45], "reed1": [0.5, 1.2, 0.45],
	"brush0": [0.80, 1.35, 0.45], "brush1": [0.90, 1.0, 0.45], "brush2": [1.10, 1.0, 0.45], "brush3": [0.85, 1.05, 0.45], "honey0": [0.50, 0.95, 0.9], "honey1": [0.32, 0.68, 0.9], "honey2": [0.21, 0.72, 0.9]}
var solid := {}

static func unpack(f: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(f).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
static func picture(f: String) -> Image:
	var im := (load(f) as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	return im

func _init(which := "farm") -> void:
	id = which; info = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % id))
	n = int(info.n); cell = info.cell; half = info.size / 2.0; lim = half - 2.0; walk = half - 40.0; h = unpack("res://data/%s_h.bin" % id).to_float32_array()
	beds = info.beds; thick = info.thick; names = info.names; data = unpack("res://data/%s_p.bin" % id)
	for r in info.routes:
		var p := PackedVector2Array()
		for q in r.pts: p.append(Vector2(q[0], q[1]))
		routes.append({"bed": int(r.bed), "name": r.name, "yd": r.min_yd, "pts": p})
	splat = picture("res://tex/splat_%s.png" % id); zone = picture("res://tex/zone_%s.png" % id); feel = picture("res://tex/feel_%s.png" % id)
	solid = (JSON.parse_string(FileAccess.get_file_as_string("res://data/veg.json")) as Dictionary)["_rad"]
	var g: Array = info.groups; info.erase("groups"); info.erase("routes")
	for i in range(0, g.size(), 5):
		var c := Vector2i(int(g[i + 1]), int(g[i + 2]))
		if not cells.has(c): cells[c] = []
		cells[c].append([int(g[i]), int(g[i + 3]), int(g[i + 4])])

func at_cell(x: float, z: float) -> Vector2i: return Vector2i(floori((x + half) / 32.0), floori((z + half) / 32.0))
## Fill in what stands in the squares around a place
func _ready_around(x: float, z: float, r: float) -> void:
	var a := at_cell(x - r, z - r); var b := at_cell(x + r, z + r)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var c := Vector2i(i, j)
			if not _done.has(c): _done[c] = true; _fill(c)
func _fill(c: Vector2i) -> void:
	for q in cells.get(c, []):
		var nm: String = names[q[0]]; var tg = TANGLE.get(nm); var rad: float = solid.get(nm, 0.0)
		if nm == "log2" or nm.begins_with("rock"):
			for k in range(q[1], q[1] + q[2]):
				var o: int = k * 6; var p := Vector2(data.decode_s16(o) / 50.0, data.decode_s16(o + 2) / 50.0); var s := 0.2 + data[o + 4] * 0.01; var a := data[o + 5] / 255.0 * TAU
				for t: float in ([-1.8, -1.35, -0.9, -0.45, 0.0, 0.45, 0.9, 1.35, 1.8] if nm == "log2" else [0.0]):
					var w := p + Vector2(cos(a), -sin(a)) * t * s; var e := Vector2i(floori(w.x / 4.0), floori(w.y / 4.0)); if not hulks.has(e): hulks[e] = []
					hulks[e].append([w.x, w.y, (0.42 if nm == "log2" else 0.9 if nm.begins_with("rock1") else 0.65) * s, (0.85 if nm == "log2" else 1.0 if nm.begins_with("rock1") else 0.6) * s])
		if tg == null and rad < 0.07: continue
		for k in range(q[1], q[1] + q[2]):
			var o: int = k * 6; var x := data.decode_s16(o) / 50.0; var z := data.decode_s16(o + 2) / 50.0; var sc := 0.2 + data[o + 4] * 0.01; var e := Vector2i(floori(x / 8.0), floori(z / 8.0))
			if tg != null:
				_stem(x, z, tg[0] * sc, tg[1] * sc, tg[2])
				if not nm.begins_with("ypine"):
					if not brush.has(e): brush[e] = []
					brush[e].append(Vector2(x, z))
			if rad >= 0.07:
				if not trunks.has(e): trunks[e] = []
				trunks[e].append(Vector3(x, z, rad * sc))

## Which plant stands exactly here: [name, size, turn]
func what_at(x: float, z: float) -> Array:
	for q in cells.get(at_cell(x, z), []):
		if solid.get(names[q[0]], 0.0) < 0.07: continue
		for k in range(q[1], q[1] + q[2]):
			var o: int = k * 6; if absf(data.decode_s16(o) / 50.0 - x) < 0.03 and absf(data.decode_s16(o + 2) / 50.0 - z) < 0.03: return [names[q[0]], 0.2 + data[o + 4] * 0.01, data[o + 5] / 255.0 * TAU]
	return []

## Trees thin enough for a buck to rub: [across, down, radius]
func saplings(p: Vector2, r: float) -> Array:
	var out := []; var a := at_cell(p.x - r, p.y - r); var b := at_cell(p.x + r, p.y + r)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			for q in cells.get(Vector2i(i, j), []):
				if not names[q[0]] in ["gum0", "gum1", "slim0", "slim1", "pole0", "pole1", "snag1"]: continue
				for k in range(q[1], q[1] + q[2]):
					var o: int = k * 6; var t := Vector2(data.decode_s16(o) / 50.0, data.decode_s16(o + 2) / 50.0)
					if t.distance_to(p) < r: out.append(Vector3(t.x, t.y, solid[names[q[0]]] * (0.2 + data[o + 4] * 0.01)))
	return out

## How much low growth stands in the way around a spot: bushes, tufts, ferns, briars, logs and limbs, everything but the trees
func clutter(p: Vector2, r: float) -> int:
	var n_ := 0; var a := at_cell(p.x - r, p.y - r); var b := at_cell(p.x + r, p.y + r)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			for q in cells.get(Vector2i(i, j), []):
				if float(solid.get(names[q[0]], 0.0)) > 0.0: continue
				for k in range(q[1], q[1] + q[2]):
					var o: int = k * 6; if absf(data.decode_s16(o) / 50.0 - p.x) < r and absf(data.decode_s16(o + 2) / 50.0 - p.y) < r: n_ += 1
	return n_

func _stem(x: float, z: float, r: float, tall: float, thick_: float) -> void:
	var k := Vector2i(floori(x / 4.0), floori(z / 4.0))
	if not stems.has(k): stems[k] = []
	stems[k].append([x, z, r, tall, thick_])

## How many twigs an arrow going from a to b is likely to touch
func twigs(a: Vector3, b: Vector3) -> float:
	_ready_around((a.x + b.x) * 0.5, (a.z + b.z) * 0.5, a.distance_to(b) * 0.5 + 5.0); var L := a.distance_to(b); var n := maxi(1, ceili(L / 0.18)); var sum := 0.0; var piece := L / n
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n); var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)); var g := INF
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				for s in stems.get(c + Vector2i(ox, oz), []):
					var d2: float = (p.x - s[0]) * (p.x - s[0]) + (p.z - s[1]) * (p.z - s[1])
					if d2 > s[2] * s[2]: continue
					if g == INF: g = height(p.x, p.z)
					var up: float = (p.y - g) / s[3]
					if up < 0 or up > 1.0: continue
					sum += s[4] * piece * (1.0 - 0.55 * d2 / (s[2] * s[2])) * (1.0 if up < 0.75 else (1.0 - up) * 4.0)      # thinner toward the outside and the top
	return sum

func height(x: float, z: float) -> float:
	var i := clampf((x + half) / cell, 0, n - 1.001)
	var j := clampf((z + half) / cell, 0, n - 1.001)
	var a := int(i); var b := int(j); var u := i - a; var v := j - b
	var k := b * n + a
	return lerpf(lerpf(h[k], h[k + 1], u), lerpf(h[k + n], h[k + n + 1], u), v)

func slope(x: float, z: float) -> Vector2:
	return Vector2(height(x + 4, z) - height(x - 4, z), height(x, z + 4) - height(x, z - 4)) / 8.0

func _px(im: Image, x: float, z: float) -> Color:
	var s := im.get_width(); return im.get_pixel(clampi(int((x + half) / (2 * half) * s), 0, s - 1), clampi(int((z + half) / (2 * half) * s), 0, s - 1))
func openness(x: float, z: float) -> float: return _px(splat, x, z).b       # 1 in the field, 0 in the woods
func thickness(x: float, z: float) -> float: return _px(splat, x, z).r
func depth(x: float, z: float) -> float: return _px(feel, x, z).r * 2.0      # standing water, metres
func tight(x: float, z: float) -> float: return _px(feel, x, z).g            # inside one of the big thickets
func briars(x: float, z: float) -> float: return _px(feel, x, z).b
## What is underfoot: sand, water, needles, grass or leaves
func floor_kind(x: float, z: float) -> String:
	if depth(x, z) > 0.06: return "water"
	var q := _px(zone, x, z)
	if q.g > 0.45: return "sand"
	if openness(x, z) > 0.5: return "grass"
	return "needle" if q.r > 0.55 else "leaf"

## Blinds you have put up, as (x, z, how far out they reach), for anything on foot to go round
var blocks: Array = []
## How much leaf there is to see through from a to b. Not the same as twigs: an arrow catches on the thin outside of a bush, but only the thick middle hides anything,
## and young hardwoods are bare down where a deer stands. Leaves right in front of the lens (a) hide twice as much. From about 0.3 you don't see him
func veil(a: Vector3, b: Vector3) -> float:
	_ready_around((a.x + b.x) * 0.5, (a.z + b.z) * 0.5, a.distance_to(b) * 0.5 + 5.0); var n_ := maxi(1, ceili(a.distance_to(b) / 0.15)); var step := a.distance_to(b) / n_; var sum := 0.0
	for i in n_:
		var p := a.lerp(b, (i + 0.5) / n_); var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)); var g := INF
		for ox in [-1, 0, 1]: for oz in [-1, 0, 1]: for s in hulks.get(c + Vector2i(ox, oz), []):
			if (p.x - s[0]) * (p.x - s[0]) + (p.z - s[1]) * (p.z - s[1]) < s[2] * s[2] and p.y - height(p.x, p.z) < s[3]: return 9.0
		for ox in [-1, 0, 1]: for oz in [-1, 0, 1]: for s in stems.get(c + Vector2i(ox, oz), []):
			if s[4] < 0.2: continue
			var d2: float = (p.x - s[0]) * (p.x - s[0]) + (p.z - s[1]) * (p.z - s[1]); if d2 > 0.57 * s[2] * s[2]: continue
			if g == INF: g = height(p.x, p.z)
			var up: float = (p.y - g) / s[3]; if up >= 0.0 and up < 1.0 and sqrt(d2) < 0.75 * s[2] * minf(1.0, 1.35 * (1.0 - up)): sum += s[4] * step * (2.0 if p.distance_to(a) < 1.5 else 1.0)
	return sum

func in_the_way(p: Vector2, r: float) -> Array: return near_trunks(p, r) + blocks.filter(func(b: Vector3): return Vector2(b.x, b.y).distance_to(p) < r + b.z)
## Is there this much room round a spot, with no trunk or blind in it?
func room(p: Vector2, r: float) -> bool: return in_the_way(p, r).all(func(t: Vector3): return Vector2(t.x, t.y).distance_to(p) > r + t.z)
func near_trunks(p: Vector2, r: float) -> Array:
	var out := []; _ready_around(p.x, p.y, r + 8.0)
	for a in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
		for b in range(floori((p.y - r) / 8.0), floori((p.y + r) / 8.0) + 1):
			var l = trunks.get(Vector2i(a, b))
			if l: out.append_array(l)
	return out

func near_brush(p: Vector2, r: float) -> Array:
	var out := []; _ready_around(p.x, p.y, r + 8.0)
	for a in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
		for b in range(floori((p.y - r) / 8.0), floori((p.y + r) / 8.0) + 1):
			for q: Vector2 in brush.get(Vector2i(a, b), []):
				if q.distance_to(p) < r: out.append(q)
	return out

## How much of the line between two points is hidden by trunks, brush and ground (0 clear .. 1 hidden)
func cover(a: Vector3, b: Vector3) -> float:
	var d := b - a; var L := Vector2(d.x, d.z).length()
	var hid := 0.0
	var steps := int(L / 4.0) + 1
	for i in range(1, steps):
		var p := a + d * (float(i) / steps)
		var g := height(p.x, p.z)
		if p.y < g: return 1.0
		if p.y - g < 2.6:
			if tight(p.x, p.z) > 0.5: hid += 0.42                          # you can't see into the big thickets
			elif p.y - g < 1.6: var k := thickness(p.x, p.z); hid += (0.30 if k > 0.93 else k * 0.085) * (1.0 - openness(p.x, p.z))   # brush patches hide a lot
		if hid >= 1.0: return 1.0
	if trunk_hit(a, b).size() > 0: hid += 0.6
	return clampf(hid, 0, 1)

## First trunk struck by a segment: {t, pos} or {}
func trunk_hit(a: Vector3, b: Vector3) -> Dictionary:
	var p := Vector2(a.x, a.z); var d := Vector2(b.x - a.x, b.z - a.z); var L := d.length()
	if L < 40.0: _ready_around((a.x + b.x) * 0.5, (a.z + b.z) * 0.5, L * 0.5 + 14.0)
	else:
		for i in int(L / 24.0) + 2: var m := a.lerp(b, minf(i * 24.0 / L, 1.0)); _ready_around(m.x, m.z, 24.0)
	if L < 0.0001: return {}
	var best := 2.0; var seen := {}
	var u := d / L
	var s := 0.0
	while s < L + 8.0:
		var c := p + u * minf(s, L); s += 6.0
		var k := Vector2i(floori(c.x / 8.0), floori(c.y / 8.0))
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				var kk := k + Vector2i(ox, oz)
				if seen.has(kk): continue
				seen[kk] = true
				var l = trunks.get(kk)
				if not l: continue
				for t: Vector3 in l:
					var q := Vector2(t.x, t.y) - p
					var along := q.dot(u)
					var off := absf(q.cross(u))
					if off < t.z and along > -t.z and along < L + t.z:
						var e := (along - sqrt(t.z * t.z - off * off)) / L
						if e >= 0 and e <= 1 and e < best: best = e
	if best > 1.0: return {}
	return {"t": best, "pos": a.lerp(b, best)}
