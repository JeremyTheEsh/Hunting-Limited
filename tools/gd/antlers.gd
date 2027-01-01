extends SceneTree
## Counts antlers over a few thousand bucks, so a change to them can't quietly make every buck a giant again.
## Inches are gross Boone and Crockett. What it should be: about 41, 76, 99, 113 and 123 from a yearling to a buck of five and a half,
## about 1 in 13 over 130, 1 in 500 over 160 and 1 in 2,000 over 170.      -- --n=4000
const USUAL := [41, 76, 99, 113, 123]
var bad := 0
func say(good: bool, s: String) -> void: print(("ok     " if good else "WRONG  ") + s); bad += int(not good)
func _initialize() -> void:
	var o := {}; for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var K: GDScript = load("res://deer/kin.gd"); var N := int(o.get("n", "4000"))
	for a in [1, 2, 3, 4, 5]:
		var l := []
		for i in range(200, 320): var r := RandomNumberGenerator.new(); r.seed = i; l.append(float(K.measured(K.born(r, false), a).gross))
		l.sort(); say(absf(l[60] - USUAL[a - 1]) < 9.0, "%d and a half years old: usually %.0f inches, from %.0f to %.0f (should be near %d)" % [a, l[60], l[6], l[113], USUAL[a - 1]])
	var big := {130: 0, 150: 0, 160: 0, 170: 0}
	for i in range(1, N + 1):
		var r := RandomNumberGenerator.new(); r.seed = i * 29 + 3; var g: float = K.measured(K.born(r, false), [1, 1, 2, 3, 4, 5][i % 6]).gross
		for k in big: big[k] += int(g >= k)
	var f := func(k: int) -> float: return float(big[k]) / N
	print("       of %d bucks, ages mixed the way the game mixes them: %d over 130, %d over 150, %d over 160, %d over 170" % [N, big[130], big[150], big[160], big[170]])
	say(f.call(130) > 0.03 and f.call(130) < 0.13, "a 130 is a good buck but not every buck"); say(f.call(160) < 0.007, "a 160 is once in a lifetime"); say(f.call(170) < 0.0025, "a 170 is a legend"); quit(bad)
