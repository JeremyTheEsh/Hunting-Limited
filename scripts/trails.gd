extends RefCounted
## Every save has its own deer. Where they bed, which way they walk and where they cross are worked out from the save's number,
## over the real lie of the land: round the water and the worst of the brush, along whatever looks like easy going to these deer.
## From one season to the next it all shifts a little, the way it does when a tree comes down or an old doe dies.
const CELL := 4.0
static func lay(land, sd: int, year: int) -> void:
	if land.first.is_empty(): land.first = {"routes": land.routes, "beds": land.beds, "splat": land.splat.duplicate()}
	var key := "%d_%d" % [sd, year]
	if land.laid == key: return
	land.laid = key; land.routes = land.first.routes; land.beds = land.first.beds; land.splat = land.first.splat.duplicate()
	if sd == 0: return                  # a save from before there were different trails keeps the ones it knows until its next season
	for k in 8:                        # now and then one comes out with nothing near the stand, or nothing away from it: throw it out and draw again
		var got := _plan(land, hash([land.id, sd, k]), hash([land.id, sd, k, year])); var near: int = got.routes.filter(func(r): return r.yd <= 45.0).size()
		if got.routes.size() < 8 or near < 3 or near == got.routes.size(): continue
		land.routes = got.routes; land.beds = got.beds; _wear(land); return

static func _plan(land, sd: int, yr: int) -> Dictionary:
	var A := RandomNumberGenerator.new(); A.seed = sd; var Y := RandomNumberGenerator.new(); Y.seed = yr; var farm: bool = land.id == "farm"
	var m := int(land.half * 2.0 / CELL); var grid := AStarGrid2D.new(); grid.region = Rect2i(0, 0, m, m); grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE; grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE; grid.update()
	var big := FastNoiseLite.new(); big.seed = sd % 1000003; big.frequency = 0.011; big.fractal_octaves = 2; var small := FastNoiseLite.new(); small.seed = yr % 1000003; small.frequency = 0.028; small.fractal_octaves = 1
	var home: Array = land.info.get("home", [0, 0, 0, 0]); var edge: float = land.lim - 10.0
	for j in m:
		for i in m:
			var x: float = (i + 0.5) * CELL - land.half; var z: float = (j + 0.5) * CELL - land.half; var c := Vector2i(i, j)
			if absf(x) > edge or absf(z) > edge or x * x + z * z < 81.0 or land.depth(x, z) > 0.35 or x > home[0] and x < home[2] and z > home[1] and z < home[3]: grid.set_point_solid(c); continue
			var t: float = land.thickness(x, z); var w: float = 1.0 + 2.2 * t * t + 5.0 * land.openness(x, z) + 2.0 * land.tight(x, z) + 1.2 * land.briars(x, z)
			w += 5.5 * smoothstep(-0.18, 0.35, big.get_noise_2d(x, z)) + 1.6 * smoothstep(-0.2, 0.4, small.get_noise_2d(x, z)); grid.set_point_weight_scale(c, w)
	# where they sleep: about half of them favour some other thicket than the ones the last bunch did
	var beds: Array = []; var used := {}
	for b in land.first.beds:
		var at := Vector2(b[0], b[1]); var alt := []
		for t in land.thick:
			var q := Vector2(t[0], t[1]); var d := q.distance_to(at)
			if d > 12.0 and d < (95.0 if farm else 130.0) and q.length() > 45.0 and not used.has(q) and land.depth(q.x, q.y) < 0.05 and absf(q.x) < edge - 8.0 and absf(q.y) < edge - 8.0 and (not farm or q.x < -40.0): alt.append(q)
		var to := at
		var r1 := A.randf(); var r2 := A.randi(); var y1 := Y.randf(); var y2 := Y.randi()
		if not alt.is_empty() and r1 < 0.55: to = alt[r2 % alt.size()]
		if not alt.is_empty() and y1 < 0.15: to = alt[y2 % alt.size()]
		used[to] = true; beds.append([to.x, to.y])
	# where the trails go by the stand, and where they come out
	var pass_ := {}; var ends := {}; var close := []; var names := []
	for r in land.first.routes:
		var k: String = r.name.trim_suffix("_%d" % r.bed)
		if ends.has(k): continue
		names.append(k); var e: Vector2 = r.pts[r.pts.size() - 1]; ends[k] = _near(land, e, A, 15.0); ends[k] = _near(land, ends[k], Y, 3.5)
		if r.yd < 60.0:
			var p := Vector2.ZERO; var bd := 1e9; for q: Vector2 in r.pts: if q.length() < bd: bd = q.length(); p = q
			var a := p.angle() + A.randf_range(-0.60, 0.60) + Y.randf_range(-0.15, 0.15); var l := clampf(p.length() * A.randf_range(0.80, 1.45) * Y.randf_range(0.92, 1.08), 12.5, 60.0); pass_[k] = _near(land, Vector2.from_angle(a) * l, Y, 3.0)
			if r.yd < 45.0: close.append(k)
	var drop := {}; close.sort()
	for i in (2 if farm else 1): if close.size() > 3: var k: String = close[A.randi() % close.size()]; drop[k] = true; close.erase(k)
	if Y.randf() < 0.4 and not drop.is_empty() and not close.is_empty(): drop.erase(drop.keys()[0]); if close.size() > 2: drop[close[Y.randi() % close.size()]] = true
	var out := []
	for r in land.first.routes:
		var k: String = r.name.trim_suffix("_%d" % r.bed); var gone := A.randf() < 0.16
		if drop.has(k) or gone and out.any(func(q): return q.bed == r.bed): continue
		var from := Vector2(beds[r.bed][0], beds[r.bed][1]); var via: Array = [from, pass_[k], ends[k]] if pass_.has(k) else [from, ends[k]]; var pts := _walk(land, grid, m, via)
		if pts.size() > 24: out.append(_route(r.bed, r.name, pts))
	for b in beds.size():                # and here and there one that nobody has used before
		var go := A.randf() < 0.5; var from := Vector2(beds[b][0], beds[b][1]); var can := names.filter(func(k): var d: float = from.distance_to(ends[k]); return d > 60.0 and d < 260.0 and not out.any(func(q): return q.name == "%s_%d" % [k, b])); var pick := A.randi()
		if farm or not go or can.is_empty(): continue
		var k2: String = can[pick % can.size()]; var pts := _walk(land, grid, m, [from, ends[k2]]); if pts.size() > 24: out.append(_route(b, "%s_%d" % [k2, b], pts))
	return {"routes": out, "beds": beds}

static func _route(bed: int, nm: String, p: PackedVector2Array) -> Dictionary:
	var d := 1e9; for q in p: d = minf(d, q.length())
	return {"bed": bed, "name": nm, "yd": d / 0.9144, "pts": p}
## Somewhere close by that is the same sort of place
static func _near(land, p: Vector2, r: RandomNumberGenerator, reach: float) -> Vector2:
	var o: float = land.openness(p.x, p.y); var best := p; var e: float = land.lim - 14.0; var found := false
	for i in 14:
		var q := (p + Vector2.from_angle(r.randf() * TAU) * reach * sqrt(r.randf())).clamp(Vector2(-e, -e), Vector2(e, e))
		if found or absf(land.openness(q.x, q.y) - o) > 0.35 or land.depth(q.x, q.y) > 0.08: continue      # always draw the same number of times
		best = q; found = true
	return best
static func _walk(land, grid: AStarGrid2D, m: int, via: Array) -> PackedVector2Array:
	var raw := PackedVector2Array()
	for i in via.size() - 1:
		var a := _cell(land, grid, m, via[i]); var b := _cell(land, grid, m, via[i + 1]); var ids := grid.get_id_path(a, b)
		if ids.is_empty(): return PackedVector2Array()
		for k in ids.size():
			var c: Vector2i = ids[k]; raw.append(Vector2((c.x + 0.5) * CELL - land.half, (c.y + 0.5) * CELL - land.half))
			for ox in [-1, 0, 1]: for oy in [-1, 0, 1]: var n := c + Vector2i(ox, oy); if grid.is_in_boundsv(n): grid.set_point_weight_scale(n, maxf(1.0, grid.get_point_weight_scale(n) * (0.72 if ox == 0 and oy == 0 else 0.90)))      # deer use each other's trails
	raw[0] = via[0]; raw[raw.size() - 1] = via[via.size() - 1]
	for it in 7:
		var s := raw.duplicate(); for i in range(1, raw.size() - 1): s[i] = (raw[i - 1] + raw[i] * 2.0 + raw[i + 1]) * 0.25
		raw = s
	var out := PackedVector2Array([raw[0]]); var left := 1.5
	for i in range(1, raw.size()):
		var a := raw[i - 1]; var b := raw[i]; var L := a.distance_to(b); var at := 0.0
		while L - at >= left: at += left; out.append(a.lerp(b, at / L)); left = 1.5
		left -= L - at
	return out
static func _cell(land, grid: AStarGrid2D, m: int, p: Vector2) -> Vector2i:
	var c := Vector2i(clampi(int((p.x + land.half) / CELL), 0, m - 1), clampi(int((p.y + land.half) / CELL), 0, m - 1)); var best := c; var bd := 1e9
	if not grid.is_point_solid(c): return c
	for i in range(-4, 5): for j in range(-4, 5): var q := c + Vector2i(i, j); if grid.is_in_boundsv(q) and not grid.is_point_solid(q) and Vector2(i, j).length() < bd: bd = Vector2(i, j).length(); best = q
	return best
## The path itself, drawn finer than the rest of the ground: a narrow worn track that wanders, beaten down to dark dirt where trails run together.
## Every save has this, whichever trails it uses. White is bare dirt
const WIDE := 18.0          # inches across, on average
const FINE := 4096
static func paths(land) -> Image:
	var s := FINE; var px: float = land.half * 2.0 / s; var use := {}; var no := FastNoiseLite.new(); no.seed = 4242; no.frequency = 0.11; no.fractal_octaves = 2
	for r in land.routes:
		var p: PackedVector2Array = r.pts; var n := p.size(); var mine := {}
		for i in n - 1:
			var side := (p[i + 1] - p[i]).orthogonal().normalized(); var steps := maxi(1, ceili(p[i].distance_to(p[i + 1]) / 0.3))
			for j in steps:
				var q := p[i].lerp(p[i + 1], float(j) / steps); var sway := no.get_noise_2d(q.x, q.y); var k := minf(1.0, minf(i, n - 1 - i) / 10.0) * (0.86 + 0.3 * no.get_noise_2d(q.x * 2.0 + 300.0, q.y * 2.0)); var wide := WIDE * 0.0127 * (1.0 + 0.45 * no.get_noise_2d(q.y + 90.0, q.x)) / px; var soft := maxf(1.0, wide * 0.7)
				q += side * sway * 0.35; q = (q + Vector2(land.half, land.half)) / px - Vector2(0.5, 0.5); var out := wide + soft * 0.5
				for y in range(maxi(0, floori(q.y - out)), mini(s - 1, ceili(q.y + out)) + 1):
					for x in range(maxi(0, floori(q.x - out)), mini(s - 1, ceili(q.x + out)) + 1):
						var a := clampf((out - Vector2(x, y).distance_to(q)) / soft, 0.0, 1.0) * k; var c := y * s + x
						if a > mine.get(c, 0.0): mine[c] = a
		for c in mine: var was: float = use.get(c, 0.0); use[c] = minf(1.0, maxf(was, mine[c] * 0.80) + minf(was, mine[c]) * 0.25)
	var b := PackedByteArray(); b.resize(s * s)
	for c in use: b[c] = int(use[c] * 255.0)
	var im := Image.create_from_data(s, s, false, Image.FORMAT_L8, b); im.generate_mipmaps(); return im
## The ground shows it: leaves scuffed thin where they walk, more where several trails run together
static func _wear(land) -> void:
	var im: Image = land.splat; var s := im.get_width(); var px: float = land.half * 2.0 / s; var use := PackedFloat32Array(); use.resize(s * s); var wide := 0.55 / px
	for r in land.routes:
		var mine := {}; var n: int = r.pts.size()
		for i in n:
			var q: Vector2 = (r.pts[i] + Vector2(land.half, land.half)) / px - Vector2(0.5, 0.5); var k := minf(1.0, minf(i, n - 1 - i) / 14.0)
			for y in range(floori(q.y - wide), ceili(q.y + wide) + 1):
				for x in range(floori(q.x - wide), ceili(q.x + wide) + 1):
					if x < 0 or y < 0 or x >= s or y >= s: continue
					var a := clampf(1.0 - Vector2(x, y).distance_to(q) / (wide + 0.75), 0.0, 1.0) * k; var c := y * s + x; if a > mine.get(c, 0.0): mine[c] = a
		for c in mine: use[c] += mine[c] * 0.42
	for y in s: for x in s:
		var c := im.get_pixel(x, y); var u := use[y * s + x]
		if c.g > 0.0 or u > 0.0: c.g = minf(0.85, u) * (1.0 - 0.7 * c.b); im.set_pixel(x, y, c)
