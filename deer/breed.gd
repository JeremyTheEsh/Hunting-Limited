extends RefCounted
## One number, one deer. The number fixes what he was born with (frame, colour, the way his antlers want to grow); his age then decides
## how much of it shows. The same number at another age is the same animal, younger or older. Numbers match the ones on the web page:
## buck 1234 there is buck 1234 here.

## Numbers drawn from a seed, the same ones every time and on every machine
class Dice:
	var a := 0
	func _init(seed: int) -> void:
		seed &= 0xffffffff; a = (((seed ^ 0x9e3779b9) * 0x85ebca6b) & 0xffffffff) ^ (seed >> 7); for i in 4: u()
	func u() -> float:
		a = (a + 0x6d2b79f5) & 0xffffffff; var t := ((a ^ (a >> 15)) * (1 | a)) & 0xffffffff
		t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xffffffff)) & 0xffffffff) ^ t; return ((t ^ (t >> 14)) & 0xffffffff) / 4294967296.0
	func skip(n_: int) -> void: a = (a + n_ * 0x6d2b79f5) & 0xffffffff
	func n(m := 0.0, s := 1.0, k := 2.3) -> float:      # a bell curve
		var q := 0.0; for i in 6: q += u()
		return m + s * clampf((q - 3.0) / .7071, -k, k)
	func r(lo: float, hi: float) -> float: return lo + (hi - lo) * u()
	func yes(p: float) -> bool: return u() < p
	func pick(o: Array) -> Variant: return o[int(u() * o.size())]
	func odds(o: Array) -> Variant:      # [[thing, weight] ...]
		var all_ := 0.0; for q in o: all_ += q[1]
		var x := u() * all_
		for q in o:
			x -= q[1]
			if x <= 0.0: return q[0]
		return o[0][0]

static func curve(P: Array, x: float) -> float:
	if x <= P[0][0]: return P[0][1]
	for i in range(1, P.size()): if x <= P[i][0]: return lerpf(P[i - 1][1], P[i][1], (x - P[i - 1][0]) / (P[i][0] - P[i - 1][0]))
	return P[-1][1]
const HEIGHT := [[0, .43], [.06, .51], [.12, .58], [.2, .65], [.28, .70], [.5, .79], [1, .885], [1.5, .935], [2.5, .975], [3.5, 1]]      # shoulder height against a grown deer of the same sex, by age in years
const YOUNG := [[0, 1], [.12, .93], [.28, .74], [.5, .50], [1, .28], [1.5, .17], [2.5, .05], [3.2, 0]]                                    # how much of the fawn is left in the build
const PRIME := [[1, -1], [1.5, -.85], [2.5, -.5], [3.5, -.18], [4.5, .05], [5.5, .3], [7, .5], [12, .35]]

## Everything about a deer in his winter coat. year: birthdays he has had, 0 for this year's fawn.
## instead: light, red or build to use in place of what the number would give. Gives back s (his height against a grown buck), the build and the look
static func deer(seed: int, buck: bool, year: int, instead := {}) -> Dictionary:
	var d := Dice.new(seed); var g := {}
	for k in ["size", "build", "neck", "long"]: g[k] = d.n()
	for k in ["light", "red"]: g[k] = d.n(0, 1, 1.9)
	for k in ["brow", "ring"]: g[k] = d.u()
	for k in ["ear", "nose"]: g[k] = d.n()
	d.u(); g["months"] = d.r(5, 7.6); g["pie"] = d.u()
	for k in instead: g[k] = instead[k]
	var age: float = year + .5 if year > 0 else g.months / 12.0; var j := curve(YOUNG, age); var big := 1.0 if buck else lerpf(.985, .895, smoothstep(.25, 2, age))
	var s := big * curve(HEIGHT, age) * (1.0 + clampf(g.size * .032 - .012, -.090, .050) * smoothstep(0, 1.5, age + .5)); var old := clampf((age - (6 if buck else 8)) / 4.0, 0, 1); var prime := curve(PRIME, age) if buck else 0.0; var up := maxf(0, prime); var dn := maxf(0, -prime)
	var slim := (clampf(dn * .95, 0, 1) if year > 0 else 1.0) if buck else 1.0; var leg := .02 * dn if buck else .05 - .03 * j; var B := {
		"s": s, "len": 1 - .20 * j + .010 * g.long + .015 * up, "deep": 1 - .20 * j - .055 * dn + .055 * up + .012 * g.build, "wide": 1 - .26 * j - .06 * dn + .05 * up + .030 * g.build,
		"slim": slim, "stump": (0.0 if year > 0 else .62) if buck else 1.0,      # slim: how far the rutting neck is taken off; stump: the bases of the antlers. A button buck shows two small bumps
		"neck": 1 - .27 * j + (.17 * up + .022 * g.neck if buck else .015 * g.neck), "neck_len": 1 - .08 * j + .012 * g.long, "head": 1 + .150 * j - (0.0 if buck else .01), "ear": 1 + .15 * j + .025 * g.ear, "nose": 1 - .36 * j + .018 * g.nose, "dome": 1.25 * j, "eye": 1 + .11 * j,
		"leg": 1 - .26 * j - leg, "thigh": 1 - .27 * j - (.05 * dn if buck else .05 - .03 * j) + .02 * g.build, "hoof": 1 - .20 * j - (0.0 if buck else .06 - .03 * j), "tail": 1 - .22 * j, "bush": 1 - .22 * j,
		"tuck": 2.5 * slim + .5 * j, "belly": 4.4 * old + 1.3 * up - 1.2 * dn - .8 * j + .5 * g.build, "sway": 2.6 * old + .4 * up}
	var L := {"len": 1 + .22 * j, "light": pow(1.065, g.light), "red": g.red, "brow": g.brow * (lerpf(.35, 1, smoothstep(1, 3.5, age)) if buck else .25), "grey": clampf((age - 5) / 6.0, 0, 1), "musk": smoothstep(1, 4, age) if buck and year > 0 else 0.0, "pie": 1.0 if g.pie < .014 else 0.0}
	return {"seed": seed, "buck": buck, "year": year, "age": age, "s": s, "build": B, "look": L, "born": g}
