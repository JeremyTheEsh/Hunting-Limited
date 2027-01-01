extends RefCounted
## The score sheet for a rack, and how a hunter would put it in words. The antlers themselves are grown in antler.gd.
const Antler := preload("res://deer/antler.gd")
const COUNT := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
const SIDE := ["left", "right"]
static func _eighth(x: float) -> float: return roundf(x * 8.0) / 8.0

## gross is every inch he grew. net keeps only the regular ones that match, and takes the odd ones off
static func measure(shape: Dictionary) -> Dictionary:
	if shape.has("sheet"): return shape.sheet
	var t := Antler.tape(shape); var beams := []; var gs := []; var hs := []; var pts := []; var odd := 0.0; var best := 0.0; var strays := 0
	for q: Dictionary in t.sides:
		var g := []; var count := 0; beams.append(_eighth(q.beam)); if beams[-1] >= 1.0: count = 1
		var brow: bool = not q.names.is_empty() and q.names[0].kind == "brow"; if not q.names.is_empty() and not brow: g.append(0.0)      # no brow tine: the first one counted is still his G2
		for x: float in q.tines: var ln := _eighth(x); if ln >= 1.0: g.append(ln); count += 1; best = maxf(best, ln)
		for x: float in q.odd: var ln := _eighth(x); if ln >= 1.0: odd += ln; strays += 1; count += 1; best = maxf(best, ln)
		var c: Array = q.circ.map(_eighth); if not q.names.is_empty() and not brow: c = [c[0], c[0], c[1], c[2]]
		gs.append(g); hs.append(c); pts.append(count)
	var spread := _eighth(t.spread); var gross: float = beams[0] + beams[1] + minf(spread, maxf(beams[0], beams[1])); var off := absf(beams[0] - beams[1])
	for i in maxi(gs[0].size(), gs[1].size()): var x: float = gs[0][i] if i < gs[0].size() else 0.0; var y: float = gs[1][i] if i < gs[1].size() else 0.0; gross += x + y; off += absf(x - y)
	for i in 4: gross += hs[0][i] + hs[1][i]; off += absf(hs[0][i] - hs[1][i])
	shape["sheet"] = {"gross": gross + odd, "net": maxf(0.0, gross - off - odd), "points": pts[0] + pts[1], "left": pts[0], "right": pts[1], "beams": beams, "spread": spread, "tine": best, "base": maxf(hs[0][0], hs[1][0]), "g": gs, "h": hs, "inch": maxf(beams[0], beams[1]), "odd": odd, "strays": strays}
	return shape.sheet

# everything there is to say about him: [how striking, the words, one word for his name]
static func _say(shape: Dictionary, m: Dictionary) -> Array:
	var o := []; var age := int(shape.age); var spike := int(m.points) <= 2; var sp := float(m.spread); var beam: float = m.inch; var seen := {}; var brows := [0.0, 0.0]
	for s in 2:
		var S: Dictionary = shape.sides[s]; var side: String = SIDE[s]; var L = Antler.limbs(shape)[s]; var plain: Array = L.tines.filter(func(t): return t.kind != "odd"); plain.sort_custom(func(a, b): return a.w < b.w); var first := 1 if not plain.is_empty() and plain[0].kind == "brow" else 2
		var no := func(t) -> String: var n: int = plain.find(t) + first; return "brow" if n == 1 else "G%d" % n
		if first == 1 and not plain.is_empty(): brows[s] = plain[0].long / 2.54
		var tell_ := func(key: String, how: float, one: String, both: String, word: String) -> void:
			if seen.has(key) and seen[key][0] != s: seen[key][1][1] = both; return
			if not seen.has(key): var q := [how, one, word]; seen[key] = [s, q]; o.append(q)
		if S.get("weak", false) and not spike: tell_.call("weak", 9.5, "stunted %s side" % side, "stunted both sides", "crooked")
		if S.cut > 0.0: tell_.call("beam", 7.6, "broken %s beam" % side, "both beams broken", "broken")
		if plain.size() > 1 and first == 2: tell_.call("nobrow", 8, "no %s brow" % side, "no brow tines", "crooked")
		for t: Dictionary in L.tines:
			if t.long < 2.4: continue
			if t.cut > 0.0 and t.kind != "odd": tell_.call("cut" + no.call(t), 7.5, "broken %s %s" % [side, no.call(t)], "broken %ss" % no.call(t), "broken")
			match str(t.what):
				"drop": tell_.call("drop", 10, "drop tine", "two drop tines", "droptine")
				"splitbrow": tell_.call("split", 8.5, "split %s brow" % side, "split brows", "split-brow")
				"kicker": tell_.call("kicker", 6.4, "kicker off the %s %s" % [side, no.call(L.tines[t.on]) if t.on >= 0 else "beam"], "kickers both sides", "kicker")
				"fork": tell_.call("fork", 6.8, "forked %s %s" % [side, no.call(L.tines[t.on]) if t.on >= 0 else "beam"], "forked tines", "forked")
				"sticker": tell_.call("sticker", 6.2, "sticker at the %s base" % side, "trash at both bases", "gnarly")
				"between", "cheater": tell_.call("extra", 6.5, "odd point on the %s beam" % side, "odd points on both beams", "crooked")
	var l: float = m.beams[0] + (m.g[0] as Array).reduce(func(x, y): return x + y, 0.0); var r: float = m.beams[1] + (m.g[1] as Array).reduce(func(x, y): return x + y, 0.0); var gap := absf(l - r) / maxf(maxf(l, r), 0.1)
	if gap > 0.21 and not seen.has("weak") and not seen.has("beam"): o.append([5.2 + 8.0 * (gap - 0.21), "short %s side" % SIDE[0 if l < r else 1], "crooked" if gap > 0.32 else "uneven"])
	if spike: o.append([3, "short spikes" if beam < 3.0 else ("long spikes" if beam > 7.0 else "spikes"), "short" if beam < 3.0 else ("long" if beam > 7.0 else "")]); return o
	if age >= 3 and sp >= 16.9: o.append([5 + (sp - 16.9), "wide", "wide"])
	elif age >= 3 and sp <= 12.2: o.append([5 + (12.2 - sp), "narrow", "narrow"])
	elif sp <= 9.5: o.append([5, "tight basket", "basket"])
	if float(m.tine) > 9.6 or float(m.tine) > beam * 0.48: o.append([4.8 + maxf(0, float(m.tine) - 9.6) * 0.6, "tall", "tall"])
	elif age >= 3 and float(m.tine) < beam * 0.28: o.append([4.6, "short tines", "low"])
	if float(m.base) >= 5.0: o.append([5 + (float(m.base) - 5.0) * 3.0, "heavy", "heavy"])
	elif age >= 4 and float(m.base) < 3.95: o.append([4.2, "thin beams", "thin"])
	if brows[0] > 0 and brows[1] > 0 and brows[0] + brows[1] > beam * 0.44: o.append([4.7, "long brows", "long-brow"])
	elif age >= 3 and brows[0] > 0 and brows[1] > 0 and brows[0] + brows[1] < beam * 0.20: o.append([4.1, "short brows", ""])
	if float(shape.dark) > 0.80: o.append([3.5, "dark antlers", "dark"])
	elif float(shape.dark) < 0.20: o.append([3.5, "white antlers", "white"])
	return o
## Up to four things you would remember about his antlers, the most striking first
static func words(shape: Dictionary) -> Array:
	var m := measure(shape); var o := _say(shape, m); o.sort_custom(func(a, b): return a[0] > b[0]); var out := []
	for q in o: if out.size() < 4 and not q[1] in out: out.append(q[1])
	return out if not out.is_empty() else (["clean and even"] if float(m.net) > 0.93 * float(m.gross) else ["ordinary %s" % _num(m.points)])
static func _num(n) -> String: return COUNT[clampi(int(n), 0, 20)]
## What you would call him
static func name_of(shape: Dictionary) -> String:
	var m := measure(shape); var o := _say(shape, m); o.sort_custom(func(a, b): return a[0] > b[0]); var w := ""
	for q in o: if str(q[2]) != "": w = str(q[2]); break
	if int(m.points) <= 2: return "the %sspike" % (w + " " if w != "" else "")
	if int(m.left) == 2 and int(m.right) == 2: return "the forkhorn" if w in ["", "basket", "tall"] else "the %s forkhorn" % w
	return "the %s %s" % [w if w != "" else ("clean" if float(m.net) > 0.93 * float(m.gross) else "plain"), _num(m.points)]
