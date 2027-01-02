extends RefCounted
## The deer that live here, what they remember, and how many evenings you have had. Saved between sits.
## Each save is one file. The first keeps the name it had before there were several.
const SLOTS := 12
const Kit := preload("res://scripts/deer_kit.gd"); static var Kin: GDScript = Kit.Kin; static var Horns: GDScript = Kit.Horns
static func size(b: Dictionary) -> float: return Kin.size(looks(b), int(b.get("age", 3)), false)      # how big he is, antlers and all
static func _sum(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0.0)
## What he was born with. Bucks from before 1.6 get it the first time anybody asks
static func looks(b: Dictionary) -> Dictionary:
	if not b.has("look"): b["look"] = Kin.like(str(b.get("rack", "eight")), int(b.get("age", 3)), absi(hash("%s%s" % [b.get("rack", ""), b.get("frame", 1.0)])) % 100000, float(b.get("inch", 0.0)))
	return b.look
## The score sheet: a tape run over the very antlers the game draws
static func sheet(b: Dictionary) -> Dictionary: return Kin.measured(looks(b), int(b.get("age", 3)))
static func _eighth(x: float) -> float: return roundf(x * 8.0) / 8.0
static func inches(x: float) -> String:
	var n := roundi(x * 8.0); return "%d" % (n / 8) if n % 8 == 0 else "%d %d/8" % [n / 8, n % 8]
static func net(q: Dictionary) -> float: return float(q.net) if q.has("net") else float(sheet(q).net)
static func worth(q: Dictionary) -> float: return net(q) if q.has("rack") else float(DOE_POINTS)
static func total(bucks_: Array, does_: Array, over_ := []) -> float: return bucks_.reduce(func(x, q): return x + net(q), 0.0) + does_.size() * DOE_POINTS - over_.reduce(func(x, q): return x + worth(q), 0.0)
## A spike shorter than three inches goes on an antlerless tag, the same as a doe or a button buck
static func antlerless(b) -> bool: return b != null and not bool(b.get("doe", false)) and float(sheet(b).inch) < 3.0
static func file(n: int) -> String: return "user://season.json" if n == 1 else "user://season_%d.json" % n
static func peek(n: int) -> Dictionary:
	if not FileAccess.file_exists(file(n)): return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(file(n))); return j if j is Dictionary and j.has("bucks") else {}
static func all() -> Array: return range(1, SLOTS + 1).filter(func(n): return not peek(n).is_empty())
static func free_slot() -> int:
	for n in range(1, SLOTS + 1): if not FileAccess.file_exists(file(n)): return n
	return 0
var slot := 1                   # 0 means there is no save yet, and nothing gets written
var title := ""; var fast := true; var fast_ever := true      # may this save speed time up, and has it ever been allowed to
var day := 0
var hunts := 0; var clock := 0; var sky := {}      # hunts so far, the earliest you can head out again today (0 on a fresh day), and today's weather
const LAST := 28                # the season runs November 3 to 30
const TAGS := [[1, 3], [2, 4], [3, 6]]; const TAG_NAMES := ["1 buck, 3 antlerless", "2 bucks, 4 antlerless", "3 bucks, 6 antlerless"]; const DOE_POINTS := 10
var tags := 1; var does: Array = []; var year := 1; var past: Array = []
func closed() -> bool: return day >= LAST
func left(doe: bool) -> int: return maxi(0, int(TAGS[tags][1 if doe else 0]) - (does if doe else taken).size())
var exp_ := 0.0                 # your own nerves: 0 first season .. 1 steady
var bucks: Array = []
var taken: Array = []
var over: Array = []            # deer shot with no tag left for them. Their score comes off
var film: Array = []            # pictures off cameras that have been taken down
var openings: Array = []        # evenings when a new buck may move in
var cams: Array = []; var started := false
var trails := 0                 # the number this save's deer trails grow from. 0: the ones everybody had before 1.6
var marks: Array = []           # what you have pencilled on this property's map: [kind, across, down], 0..1
var place := "farm"; var other := {}      # the deer, cameras and pencil marks of the property you are not on
var rng := RandomNumberGenerator.new()
var ladies: Array = []          # the does whose ground this is, and the fawns still with them
var stands: Array = _standing() # the stands and blinds put up on this property (sets.gd)
var tacks: Array = []           # reflector tacks in the trees (tacks.gd)
var mocks: Array = []           # scrapes you made yourself (mocks.gd)
var signs: Dictionary = {}      # which bucks were about on each of the last days, so the sign they left stays put (sign.gd)
## The ladder stand that is already up when you first come to a property. Saves from before you could move them have it too
static func _standing() -> Array: return [{"kind": "ladder", "home": true}]
const HERE := ["bucks", "ladies", "openings", "cams", "started", "marks", "film", "stands", "tacks", "mocks", "signs"]
## What a save has under this name, or how it starts out if it isn't there or isn't the right sort of thing
static func _sound(o: Dictionary, k: String): var v = o.get(k); return v if typeof(v) == typeof(_none(k)) else _none(k)
static func _none(k: String): return false if k == "started" else _standing() if k == "stands" else {} if k == "signs" else []
func use(id: String) -> void:
	if id == place: return
	var q := {}; for k in HERE: q[k] = get(k)
	other[place] = q; place = id; var o: Dictionary = other.get(id, {}); other.erase(id)
	if o.is_empty(): _stock(); openings = []; cams = []; started = false; marks = []; film = []; stands = _standing(); tacks = []; mocks = []; signs = {}
	else: for k in HERE: set(k, _sound(o, k))
func _stock() -> void:
	bucks = []; ladies = []; for a in [1, 1, 2, 3, 4, 5]: bucks.append(_buck(a))
	for i in 5 if place == "farm" else 9: ladies.append(_lady(rng.randi_range(1, 7)))
func _lady(age: int, look := {}) -> Dictionary:
	var q := {"id": _id(), "age": age, "look": look if not look.is_empty() else Kin.born(rng, true), "kids": []}; _fawns(q); return q
## Most grown does have one or two still at heel in November
func _fawns(q: Dictionary) -> void:
	q.kids = []; if int(q.age) < 2: return
	for i in [0, 1, 2][rng.rand_weighted(PackedFloat32Array([2.2, 4, 3.2]))]: var little := rng.randf() < 0.5; q.kids.append({"id": _id(), "button": little, "look": Kin.born(rng, not little)})
func _id() -> String: return "%08x" % rng.randi()

func fresh() -> void:
	day = 0; hunts = 0; clock = 0; sky = {}; tags = 1; does = []; year = 1; past = []; bucks.clear(); ladies = []; taken.clear(); over = []; film = []; openings.clear(); cams.clear(); started = false; marks = []; stands = _standing(); tacks = []; mocks = []; signs = {}; other = {}; rng.randomize(); trails = rng.randi_range(1, 2000000000); _stock()
func _buck(age, was := 0, look := {}) -> Dictionary:
	# older deer have lived through more: warier, less curious
	if age is String: age = was if was > 0 else 3
	var b := {"id": _id(), "age": age, "look": look if not look.is_empty() else Kin.born(rng, false), "bold": clampf(rng.randf_range(0.45, 0.95) - 0.07 * age, 0.15, 0.9), "wary": clampf(0.05 * age + rng.randf_range(0, 0.12), 0, 0.5), "bed": rng.randi_range(0, 13 if place != "farm" else 2), "scares": 0, "away_until": 0, "avoid": {}, "seen": 0, "last_seen": 0}
	_sort(b, bucks); return b
## One with a certain kind of rack, for the tests
func _kind(was: String, age: int, inch := 0.0) -> Dictionary: return _buck(age, 0, Kin.like(was, age, rng.randi() % 9999, inch))
## The kind of rack he carries this year, and what you'd call him
static func _sort(b: Dictionary, others: Array) -> void:
	var m := sheet(b); var n := int(m.points); b["rack"] = "spike" if n <= 2 else "fork" if n <= 4 and float(m.gross) < 70 else "six" if n <= 6 else "eight" if n <= 9 and float(m.spread) < 17.0 else "ten" if float(m.spread) < 17.0 else "wide"
	var nm: String = Horns.name_of(Kin.rack(b.look, int(b.age))); var used := others.filter(func(q): return q != b).map(func(q): return str(q.get("name", "")))
	if nm in used:
		var t := float(b.look.tone); for w in [["dark" if t < 0 else "pale", absf(t) > 0.15], ["torn-ear", int(b.look.ear) > 0], ["old" if int(b.age) >= 5 else "young", int(b.age) in [1, 2, 5, 6, 7, 8, 9]], ["other", true], ["gray", true], ["shy", true]]:
			var alt := nm.replace("the ", "the %s " % w[0]); if w[1] and not alt in used: nm = alt; break
	b["name"] = nm

func load_() -> void:
	fresh(); place = "farm"; exp_ = 0.0; title = ""; fast = true; fast_ever = true
	if slot == 0: return
	var j := peek(slot)
	if not j.is_empty():
		title = j.get("title", "First season" if slot == 1 else "Season %d" % slot); fast = j.get("fast", true); fast_ever = j.get("fast_ever", true) or fast      # saves from before there was a choice could always do it
		hunts = int(j.get("hunts", j.day)); clock = int(j.get("clock", 0)); sky = j.get("sky", {}); does = j.get("does", []); year = int(j.get("year", 1)); past = j.get("past", [])
		tags = int(j.get("tags", 1 if (j.get("taken", []) as Array).size() < 2 else 2))      # a save from before there were tags starts with some to spare
		trails = int(j.get("trails", 0)); day = int(j.day); exp_ = j.get("exp", 0.0); bucks = j.bucks; taken = j.get("taken", []); over = j.get("over", []); film = j.get("film", []); openings = j.get("openings", []); cams = j.get("cams", []); started = j.get("started", false); marks = j.get("marks", []); stands = _sound(j, "stands"); tacks = _sound(j, "tacks"); mocks = _sound(j, "mocks"); signs = _sound(j, "signs"); place = j.get("place", "farm"); other = j.get("other", {}); ladies = j.get("ladies", [])
		_bring_up(self); for k in other: _bring_up(other[k])
## A save from before 1.6: give every buck his own look and name, and the place its does. And from before 1.8: work out how far each camera had got. Back then
## only the property you were on was filled in, each night at once, up to nine the next morning
func _bring_up(o) -> void:
	for c in o.get("cams") if o.get("cams") != null else []:
		if c.has("upto"): continue
		var t: int = day * 1440 + maxi(540, clock - 45) if o is Object else int(c.get("set", 0)) * 1440 + 1050
		for p in c.photos: t = maxi(t, int(p.day) * 1440 + int(p.min))
		c["upto"] = t
	for b in o.bucks:
		if b.has("id"): continue
		looks(b); b["id"] = str(b.rack) + _id().left(3); for c in o.cams: for ph in c.photos: if str(ph.who) == str(b.rack): ph.who = b.id
		b.erase("inch"); b.erase("frame"); _sort(b, o.bucks)
	if (o.get("ladies") if o.get("ladies") != null else []).is_empty():
		var l := []; for i in 5 if (o is Object and place == "farm" or o is Dictionary and place != "farm") else 9: l.append(_lady(rng.randi_range(1, 7)))
		if o is Dictionary: o["ladies"] = l
		else: ladies = l
func save() -> void:
	if slot == 0: return
	var f := FileAccess.open(file(slot), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"trails": trails, "title": title, "fast": fast, "fast_ever": fast_ever, "hunts": hunts, "clock": clock, "sky": sky, "tags": tags, "does": does, "year": year, "past": past, "day": day, "exp": exp_, "bucks": bucks, "ladies": ladies, "taken": taken, "over": over, "film": film, "openings": openings, "cams": cams, "started": started, "marks": marks, "stands": stands, "tacks": tacks, "mocks": mocks, "signs": signs, "place": place, "other": other}, "\t"))

func label(b: Dictionary) -> String:
	if not b.has("name"): _sort(b, bucks)
	return b.name
func score(b: Dictionary) -> float: return clampf((float(sheet(b).gross) - 15.0) / 130.0, 0.06, 1.0)
func date(n := -99) -> String: return date_of(day if n == -99 else n)
static func date_of(n: int) -> String:
	var d := n + 2                # opening day is November 3
	if d < 1: return "October %d" % (31 + d)
	return "November %d" % d if d <= 30 else "December %d" % (d - 30)

## How hard the bucks are looking for does: hardly at all on opening day, most around the 12th, over by Thanksgiving
func rut(on := -1000) -> float: var d := (day if on == -1000 else on) + 3.0; return smoothstep(3.0, 9.0, d) * (1.0 - smoothstep(17.0, 25.0, d))
## Who comes past this evening. Big deer show themselves less, and a scared one stays away a day or two.
func tonight(r: RandomNumberGenerator, big := false) -> Array:
	_newcomers()
	var pool := bucks.filter(func(b): return int(b.away_until) <= day); var out := []
	var roll := r.randf()                 # some evenings it's only does, or nothing but squirrels for a long while
	for n in ((0 if roll < 0.24 else (2 if roll > 0.80 else 1)) if not big else (2 if roll < 0.35 else (3 if roll < 0.85 else 4))) + (1 if r.randf() < 0.45 * rut() else 0):
		if pool.is_empty(): break
		var w := PackedFloat32Array()
		for b in pool: w.append(clampf(1.20 - 0.75 * b.wary - (0.95 - 0.35 * rut()) * score(b), 0.07, 1.2))
		var i := r.rand_weighted(w); out.append(pool[i]); pool.remove_at(i)
	return out

func scared(b: Dictionary, route: String) -> void:
	b.scares = int(b.scares) + 1; b.wary = clampf(b.wary + 0.12, 0, 0.95); b.away_until = day + (1 if rng.randf() < 0.5 else 2) + 1; b.avoid[route] = day + 6
func quiet_evening() -> void:
	for b in bucks: b.wary = maxf(0.03 * b.age, b.wary - 0.02)
## He died and nobody put a tag on him
func lost(b: Dictionary) -> void: bucks.erase(b); openings.append(day + rng.randi_range(6, 10))
func tagged(b: Dictionary, yd: int, how: String) -> void:
	if antlerless(b): bucks.erase(b); does.append({"kind": "spike", "look": b.look, "age": b.age, "name": b.get("name", ""), "yd": yd, "how": how, "day": day, "fast": fast_ever}); exp_ = minf(1.0, exp_ + 0.03); openings.append(day + rng.randi_range(6, 10)); return
	var s := sheet(b); bucks.erase(b); taken.append({"rack": b.rack, "id": b.get("id", ""), "name": label(b), "look": b.look, "age": b.age, "net": s.net, "gross": s.gross, "yd": yd, "how": how, "day": day, "fast": fast_ever})
	exp_ = minf(1.0, exp_ + 0.06)
	openings.append(day + rng.randi_range(6, 10))          # his ground stays empty a good week before anyone takes it over


## One more than you had tags for. Whether you went and found him or not, he counts against you
func over_limit(b, button: bool, yd: int, how: String) -> Dictionary:
	var q := {"yd": yd, "how": how, "day": day, "fast": fast_ever}
	if antlerless(b): q["kind"] = "spike"; q["look"] = looks(b); q["age"] = b.age
	elif b != null: var s := sheet(b); q.merge({"rack": b.rack, "name": label(b), "look": b.look, "age": b.age, "net": s.net, "gross": s.gross})
	elif button: q["kind"] = "button"
	over.append(q); return q
func tagged_doe(yd: int, how: String, button := false, she := {}) -> void:
	does.append({"kind": "button" if button else "doe", "yd": yd, "how": how, "day": day, "fast": fast_ever}.merged({"look": she.look, "age": she.get("age", 0), "young": she.get("young", false)} if not she.is_empty() else {})); exp_ = minf(1.0, exp_ + 0.03); buried(she)
## She's gone for good; if she had fawns they stay on
func buried(she) -> void:
	if she == null or she.is_empty(): return
	ladies = ladies.filter(func(q): return q.id != she.get("id", "")); for q in ladies: q.kids = q.kids.filter(func(k): return k.id != she.get("id", ""))
## A year goes by. Everyone who made it through is older and carries more; the oldest are gone, and yearlings fill in
func next_year() -> void:
	past.append({"year": year, "taken": taken, "does": does, "over": over, "score": total(taken, does, over), "fast": fast_ever}); year += 1; over = []; day = 0; clock = 0; sky = {}; hunts = 0; taken = []; does = []
	if trails == 0: trails = rng.randi_range(1, 2000000000)
	_grow(self); if not other.is_empty(): for k in other: _grow(other[k])
	save()
func _grow(o) -> void:
	var out: Array = []; var girls: Array = []; var was: Array = o.ladies if o is Object else o.get("ladies", []); var home: int = o.bucks.size()
	o["mocks"] = []; o["signs"] = {}      # by next year they have grown over
	for e in o.stands if o is Object else o.get("stands", []): if e.has("day"): e["day"] = -30      # the deer have had a year to get used to it
	for b in o.bucks:
		var a := int(b.age); if rng.randf() < [0.0, 0.20, 0.10, 0.08, 0.10, 0.22, 0.40, 0.65, 0.9, 1.0][mini(a, 9)]: continue      # a car, a neighbour, a hard winter, or he just moves off
		looks(b); b["was"] = b.get("name", ""); b["knew"] = int(b.seen) > 0; b.erase("last_min"); b.erase("last_by"); b.age = a + 1; b.scares = 0; b.away_until = 0; b.avoid = {}; b.seen = 0; b.last_seen = 0; b.wary = clampf(b.wary * 0.7 + 0.04, 0, 0.6); b["new"] = false; out.append(b)
	for q in was:
		for k in q.kids:      # last year's fawns: the little bucks are yearlings now, with the first antlers they'll ever carry
			if bool(k.button): if rng.randf() < 0.5 and out.size() < home + 1: var y := _buck(1, 0, k.look); y["id"] = k.id; y["was"] = "a button buck"; out.append(y)
			elif rng.randf() < 0.45: girls.append(_lady(1, k.look)); girls[-1].id = k.id
		if rng.randf() < (0.10 if int(q.age) < 7 else 0.40): continue
		q.age = int(q.age) + 1; _fawns(q); girls.append(q)
	var most := 5 if was.size() <= 6 else 9; while girls.size() > most + 1: girls.remove_at(rng.randi_range(0, girls.size() - 1))
	while girls.size() < most: girls.append(_lady(rng.randi_range(1, 4)))
	for a in [1, 1, 2, 3, 4]: if out.size() < 6 and out.filter(func(b): return int(b.age) == a).size() < (2 if a == 1 else 1): out.append(_buck(a))
	while out.size() < 6: out.append(_buck(rng.randi_range(1, 4)))
	for b in out: b.erase("name")
	for b in out: _sort(b, out)
	if o is Object: ladies = girls
	else: o["ladies"] = girls
	o.bucks = out; o.openings = []; o["film" if o is Dictionary else &"film"] = []
	for c in o.cams: c.photos = []; c["set"] = 0; c["upto"] = 300
## A young buck moves in from next door once there is room for him, and not the kind you just tagged if there is a choice
func _newcomers() -> void:
	while not openings.is_empty() and int(openings[0]) <= day: openings.remove_at(0); bucks.append(_buck([1, 2, 3][rng.rand_weighted(PackedFloat32Array([3, 3, 1.6]))]))
