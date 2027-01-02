class_name Buck
extends RefCounted
## His nose, ears, eyes, nerves and habits.
enum { BED, TRAVEL, STAGE, FEED, ALERT, CURIOUS, CHASE, FLEE, HIT, DOWN, GONE, LAID }
const NAMES := ["bed", "travel", "stage", "feed", "alert", "curious", "chase", "flee", "hit", "down", "gone", "laid"]
var land: Land; var air: Air; var body: Node3D; var ears: Ears
var hunter: Callable            # () -> Vector3, eye position
var log_cb: Callable
var rng := RandomNumberGenerator.new()
var state := BED
var pos := Vector3.ZERO; var yaw := 0.0; var speed := 0.0; var want_speed := 0.0
var route: PackedVector2Array; var idx := 0; var route_name := ""
var timer := 60.0               # generic countdown for the current state
var moving := false
var head := "walk"
var look_at_pt = null           # what he is staring at
var alarm := 0.05               # 0 at ease .. 1 out of here
var boldness := 0.5
var goal := Vector2.ZERO; var after_alert := TRAVEL
var calls := 0; var last_call := -999.0; var last_mert := -999.0
var seen := 0.0
var study := 0.0
var clock := 0.0; var _tick := 0.0
var duck := 0.0; var duck_v := 0.0; var duck_max := 0.0; var duck_t := -1.0; var bolt_t := -1.0
var flag := false; var dead := 0.0; var run_left := 0.0; var second_look := false
var hit := {}; var wet := false; var light := 1.0
var scent_now := 0.0
var spook_reason := ""
var closest := 999.0
var snd_db := 0.0
var _n := FastNoiseLite.new()
var pace := 0.9                 # how fast this stretch of walking is
var detour = null               # a bush he has decided to check out
var nib_t := 0.0; var last_nibble := Vector2(999, 999)

var who := "buck"; var kin := {}; var doe := false; var button := false; var young := false; var known_min := -1.0; var rack := "eight"; var info = null      # info: his entry in the season file
var lead: Buck = null; var lag := Vector2.ZERO      # a doe following another
var drip: Callable; var tracks: Callable
var signs := 0; var ear_t := -1.0; var need := INF; var lain := 0.0; var jumped := 0; var bled := 0.0; var tagged := false; var nudged := {}; var hit_at := Vector3.ZERO; var hit_yd := 0.0

func start(l: Land, a: Air, b: Node3D, e: Ears, is_wet: bool, sd: int, opt := {}) -> void:
	who = opt.get("who", "buck"); doe = opt.get("doe", false); button = opt.get("button", false); rack = opt.get("rack", "eight"); info = opt.get("info"); lead = opt.get("lead"); kin = opt.get("kin", {}); young = opt.get("young", false)
	land = l; air = a; body = b; ears = e; wet = is_wet; rng.seed = sd; body.rng.seed = sd + 1
	boldness = clampf(info.bold + float(opt.get("rut", 0.0)) * 0.15, 0, 0.95) if info != null else rng.randf_range(0.25, 0.9); rut = float(opt.get("rut", 0.0)); scrape = opt.get("scrape")
	if button: boldness = rng.randf_range(0.80, 1.0)      # six months old, no mother telling him what to do, and nothing bad has ever happened to him
	elif young: boldness = minf(boldness + 0.15, 0.95)
	var wary: float = info.wary if info != null else 0.0
	# he favours trails that keep the wind in his face or off his shoulder
	var w := air.dir(); var best := -99.0; var pick := 0
	am = opt.get("am", false); lit_at = opt.get("lit_at", 0.0)
	var wide := rng.randf() < clampf((0.60 if land.id != "farm" else 0.0) + (0.26 if land.id != "farm" else 0.44) + 0.5 * wary + (0.05 * float(info.age) if info != null else 0.0), 0, 0.86 if land.id == "farm" else 0.92)        # some evenings he skirts the stand and has to be called in
	var past := {}                        # the trails that go by a scrape he is keeping up
	if scrape != null and rng.randf() < 0.75: for i in land.routes.size(): for q: Vector2 in land.routes[i].pts: if q.distance_to(scrape) < 24.0: past[i] = true; break
	for i in land.routes.size():
		if not past.is_empty() and not past.has(i): continue
		if (land.routes[i].yd > 45) != wide and past.is_empty(): continue
		if info != null and int(info.avoid.get(land.routes[i].name, 0)) > int(opt.get("day", 0)) and rng.randf() < 0.85: continue      # he remembers where it went wrong
		if info != null and land.routes[i].bed != int(info.bed) and rng.randf() < 0.6: continue
		var p: PackedVector2Array = land.routes[i].pts; var d := (p[p.size() - 1] - p[0]).normalized()
		var s := -d.dot(w) * 0.35 + rng.randf_range(0, 1.6)
		if s > best: best = s; pick = i
	route = (land.routes[pick].pts as PackedVector2Array).duplicate(); route_name = land.routes[pick].name
	# he follows the trail loosely, drifting off either side of it
	_n.seed = sd % 100000; _n.frequency = 1.0; _n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var base := route.duplicate(); var m := route.size()
	for i in range(1, m - 1):
		var d := (base[i + 1] - base[i - 1]).normalized(); var ease_ := clampf(minf(i, m - 1 - i) / 8.0, 0, 1); var u := i * 1.5
		route[i] = base[i] + Vector2(-d.y, d.x) * (4.6 * _n.get_noise_1d(u * 0.030) + 2.0 * _n.get_noise_1d(u * 0.085 + 700)) * ease_
	pos = Vector3(route[0].x, 0, route[0].y); pos.y = land.height(pos.x, pos.z)
	var f := route[1] - route[0]; yaw = atan2(-f.x, -f.y)
	if opt.has("bed_at"):                 # lying up in one of the big thickets today
		var at_: Vector2 = opt.bed_at; var near := 0; var nd := 1e9
		for i in route.size() - 1:
			if route[i].distance_to(at_) < nd: nd = route[i].distance_to(at_); near = i
		var own := PackedVector2Array(); var steps := int(nd / 1.5)
		for i in steps: own.append(at_.lerp(route[near], float(i) / maxf(steps, 1)) + Vector2(_n.get_noise_1d(i * 0.09 + 90), _n.get_noise_1d(i * 0.09 + 190)) * 3.0 * minf(1.0, minf(i, steps - i) / 6.0))
		own.append_array(route.slice(near)); route = own; pos = Vector3(at_.x, land.height(at_.x, at_.y), at_.y); f = route[1] - route[0]; yaw = atan2(-f.x, -f.y); say("bedded in a thicket")
	if am: _dawn(opt)
	early = opt.get("early", false); timer = maxf(rng.randf_range(4, 60), float(opt.get("late", 0.0)) + (rng.randf_range(10, 250) + 260.0 * wary) * 1.28)      # careful deer wait for the light to go
	if am: timer = maxf(0.0, _in_at)
	if lead != null and am: _follow_lead()
	elif lead != null:
		route = lead.route.duplicate(); route_name = lead.route_name; lag = Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(-3.5, 3.5)); timer = lead.timer + rng.randf_range(2, 14)
		for i in range(1, route.size() - 1): route[i] += lag * 0.7
		pos = Vector3(route[0].x + lag.x, 0, route[0].y + lag.y); pos.y = land.height(pos.x, pos.z)
	body.hoof.connect(_hoof)
	body.pose(0.016, pos, yaw, 0, "up", 0, 0, false, 0)

## Mornings run backwards: they feed in the open through the dark, and drift back to bed as it gets light
var am := false; var lit_at := 0.0; var leave_at := INF; var _in_at := 0.0; var settled := false; var lamp := 0.0
func _dawn(opt: Dictionary) -> void:
	var back := route.duplicate(); back.reverse(); route = back; idx = 0; var wary: float = info.wary if info != null else 0.0
	_in_at = lit_at + rng.randf_range(-260.0, 40.0) - 120.0 * wary; leave_at = maxf(lit_at + rng.randf_range(20.0, 430.0) * (1.0 - 0.75 * wary) - 60.0 * wary, _in_at + 50.0)
	var spot := route[0]; goal = spot + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	if _in_at <= 0.0: pos = Vector3(goal.x, land.height(goal.x, goal.y), goal.y); state = FEED; moving = false; yaw = rng.randf() * TAU
	else:                                 # still on his way: he comes in from the far side
		var out := (spot - route[route.size() - 1]).normalized().rotated(rng.randf_range(-0.7, 0.7)); var p := spot + out * rng.randf_range(80, 125)
		for k in 8: if land.depth(p.x, p.y) < 0.2 and not _out(p, 6.0): break
		else: p = spot + out.rotated(rng.randf() * TAU) * 85.0
		p = p.clamp(-Vector2(land.lim - 4, land.lim - 4), Vector2(land.lim - 4, land.lim - 4)); pos = Vector3(p.x, land.height(p.x, p.y), p.y); var f := goal - p; yaw = atan2(-f.x, -f.y)
## The day has gone on past him: from the bed he picked this morning he will head out again the way he came
var early := false              # up in the middle of the day looking for does. He won't stay out long
func afternoon(late: float, soon := false) -> void:
	am = false; settled = false; leave_at = INF; state = BED; moving = false; early = soon; var wary: float = info.wary if info != null else 0.0
	if lead != null and lead.state >= FLEE: lead = null
	route.reverse(); route.insert(0, Vector2(pos.x, pos.z)); idx = 0; timer = late + rng.randf_range(10, 250) + 260.0 * wary
	if lead != null and not lead.am: timer = maxf(5.0, lead.timer + rng.randf_range(2, 14))
	say("will be up again in %.0f s" % timer)
func _follow_lead() -> void:
	route = lead.route.duplicate(); route_name = lead.route_name; idx = 0; lag = Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(-3.5, 3.5)); _in_at = lead._in_at + rng.randf_range(2, 14); leave_at = lead.leave_at + rng.randf_range(1, 10); state = lead.state; timer = maxf(0.0, _in_at)
	for i in range(1, route.size() - 1): route[i] += lag * 0.7
	var p := Vector2(lead.pos.x, lead.pos.z) + lag * 1.6; pos = Vector3(p.x, land.height(p.x, p.y), p.y); goal = lead.goal + lag; yaw = lead.yaw

## On the big property they keep moving all evening: from the grass to a thicket, from the thicket to the next clearing
func _next_leg() -> bool:
	var here := Vector2(pos.x, pos.z); var best: PackedVector2Array; var bs := -1.0; var nm := ""
	for q in land.routes:
		var p: PackedVector2Array = q.pts
		for turned in [false, true]:
			var a := p[p.size() - 1] if turned else p[0]
			if a.distance_to(here) > 45.0 or q.name == route_name or q.yd < 45.0 and rng.randf() < 0.88: continue
			var w := rng.randf() * (1.25 if turned == (land.openness(here.x, here.y) > 0.3) else 0.8)
			if w > bs: bs = w; best = p.duplicate(); nm = q.name; if turned: best.reverse()
	if bs < 0.0: return false
	route = best; route_name = nm; idx = 0; say("moves on along %s" % nm); return true

func say(s: String) -> void:
	if log_cb.is_valid(): log_cb.call(who + ": " + s)

func to_hunter() -> float:
	var h: Vector3 = hunter.call(); return Vector2(h.x - pos.x, h.z - pos.z).length()

func _go(s: int) -> void:
	if state != s: say("%s -> %s  alarm %.2f  %.0f yd" % [NAMES[state], NAMES[s], alarm, to_hunter() / Land.YD])
	state = s; _trek = 0.0

## Nobody can stand in a blind but you: a place in one, or right up against it, means the near side of it. And he doesn't try for ever to get somewhere
var _trek := 0.0
func _short_of(q: Vector2) -> Vector2:
	for b: Vector3 in land.blocks: var c := Vector2(b.x, b.y); if q.distance_to(c) < b.z + 1.8: return c + (Vector2(pos.x, pos.z) - c).normalized() * (b.z + 1.9)
	return q
func _hoof(p: Vector3, run: float) -> void:
	if ears == null: return
	var o := land.openness(p.x, p.z)
	if run > 0.5: ears.at("bound", p, (4.0 if not wet else -3.0) - o * 10 - (2.0 if doe else 0.0)); return
	# no two steps land alike: some crunch, some barely whisper, hind feet fall softer in the front prints
	var db := (-9.0 if not wet else -13.5) + clampf((speed - 0.8) * 7, -4, 4) + clampf(rng.randfn(0, 3.0), -8, 4.5) - (1.8 if body.hind else 0.0)
	if rng.randf() < 0.14: db -= 8.0
	if doe: db -= 2.5
	var wait := rng.randf_range(0, 0.055)
	if wet:
		var d := to_hunter()
		if d > 19.0: db -= (d - 19.0) * 1.2         # damp leaves swallow the sound quickly
	var fl := land.floor_kind(p.x, p.z)
	if fl == "water": ears.at("splash", p, db, wait)
	elif fl in ["needle", "sand"]:
		ears.at("needle", p, db + (1.5 if fl == "needle" else 0.0), wait)
		if rng.randf() < (0.16 if land.thickness(p.x, p.z) > 0.93 else 0.022): ears.at("twig", p, -6 if not wet else -10)
	elif o > 0.5: ears.at("grass", p, -17 + clampf(rng.randfn(0, 2.5), -6, 4), wait)
	else:
		ears.at("wet" if wet else ("rustle" if rng.randf() < 0.65 else "dry"), p, db, wait)          # mostly a soft rustle, now and then a crunch
		if rng.randf() < (0.22 if land.thickness(p.x, p.z) > 0.93 else 0.018): ears.at("twig", p, -5 if not wet else -9)

# ---------------------------------------------------------------- senses
var _stops := 0; var daze := 0.0                  # a buck who has just been after a doe is slow to care about anything else
func _nervous(x: float) -> void:
	if x > 0.0: x *= 0.92 * (0.4 if daze > 0.0 else 1.0)
	alarm = clampf(alarm + x, 0, 1.2)

## Your smell puts him on edge. It is hardly ever enough on its own to send him off: only a nervous deer with a noseful goes
const STRONG := 0.6
func _jumpy() -> bool: return boldness < 0.36 or info != null and float(info.wary) > 0.45
func _smells(x: float) -> void:
	var cap := 1.2 if scent_now > STRONG and _jumpy() else 0.42
	if alarm < cap: alarm = minf(cap, alarm + x * (0.35 if cap > 1.0 else 1.0))

func startle(at_pt, add: float, why: String) -> void:
	if state >= FLEE or state == BED: return
	if button: add *= 0.62
	if state == CHASE:                    # he has one thing on his mind, and she has him to worry about
		_nervous(add * (0.45 if doe else 0.12))
		if alarm > (0.85 if doe else 1.05): flee(why)
		return
	_nervous(add * lerpf(1.25, 0.8, boldness))
	if alarm > 0.85: flee(why); return
	if at_pt != null: look_at_pt = at_pt
	if state != ALERT: after_alert = state if state != CURIOUS else TRAVEL
	say("notices: " + why)
	detour = null; nib_t = 0
	if state != ALERT: alert_at = clock
	_go(ALERT); timer = 4.0 + 22.0 * alarm + rng.randf_range(0, 6); want_speed = 0

func flee(why: String) -> void:
	if state >= FLEE: return
	spook_reason = why; say("SPOOKED: " + why)
	_go(FLEE); flag = rng.randf() < 0.85; want_speed = 9.5; alarm = 1.0
	run_left = 170.0
	var h: Vector3 = hunter.call(); var away := Vector2(pos.x - h.x, pos.z - h.z).normalized()
	var home := (route[0] - Vector2(pos.x, pos.z)).normalized()
	var d := (away * 1.0 + home * 0.55 + Vector2(rng.randf_range(-.4, .4), rng.randf_range(-.4, .4))).normalized()
	goal = Vector2(pos.x, pos.z) + d * 230
	if ears and rng.randf() < (0.32 if why == "scent" else 0.17): _snort()
var _blow_again := -1.0
func _snort() -> void:          # most of them just go
	ears.at("blow", body.nose(), 1.0); _blow_again = rng.randf_range(1.5, 4.0) if rng.randf() < 0.4 else -1.0

func _up_and_out(why: String) -> void:
	if state != BED: return
	say("JUMPED from his bed"); state = STAGE; body.lie = 0.0; if ears: ears.at("crash", pos, -14.0)
	flee(why)

# ---------------------------------------------------------------- the rut: a buck on a doe's tail
var mate: Buck = null; var legs := PackedVector2Array(); var leg := 0; var crumbs: Array = []; var gait := 0.0; var gait_t := 0.0; var halt := 0.0; var grunt_t := 3.0; var grunts := 0; var _stuck := 0.0; var _round := 0.0; var _round_to := Vector2.ZERO; var _was := Vector2.ZERO; var chased := 0.0
func start_chase(other: Buck, path: PackedVector2Array, at_: Vector2) -> void:
	mate = other; legs = path; leg = 0; crumbs.clear(); chased = 0.0; pos = Vector3(at_.x, land.height(at_.x, at_.y), at_.y); _was = at_; var f := path[0] - at_; yaw = atan2(-f.x, -f.y)
	alarm = 0.0; body.lie = 0.0; detour = null; nib_t = 0; lead = null; early = false; am = false; settled = false; flag = false; look_at_pt = null; state = CHASE; gait_t = 0.0; body.pose(0.016, pos, yaw, 0, "up", 0, 0, false, 0)
	say("is being chased by %s" % other.who if doe else "is after %s" % other.who)
func _here() -> Vector2: return Vector2(pos.x, pos.z)
## She will not stand for him: she bolts, trots, stops to look back, and bolts again when he gets close
func _run_from_him(dt: float) -> void:
	chased += dt; gait_t -= dt; halt -= dt; var here := _here(); var gap := 99.0
	if mate != null:
		if mate.state != CHASE: mate = null; gait = 0.0; gait_t = rng.randf_range(4, 9); chased = 0.0
		else: gap = here.distance_to(mate._here())
	if mate == null and chased > 9.0: _lost_her(); return
	if gap < 6.0 and gait < 5.0 and halt <= 0.0: gait = rng.randf_range(6.8, 8.8); gait_t = rng.randf_range(2.0, 4.5)
	elif gait_t <= 0.0:
		var r := rng.randf()
		if mate == null: gait = rng.randf_range(1.0, 1.6); gait_t = 10.0
		elif r < 0.34: gait = rng.randf_range(6.0, 8.4); gait_t = rng.randf_range(2.5, 7.0)
		elif r < 0.70: gait = rng.randf_range(2.6, 3.8); gait_t = rng.randf_range(4.0, 11.0)
		elif r < 0.86: gait = rng.randf_range(1.2, 1.7); gait_t = rng.randf_range(3.0, 8.0)
		elif r < 0.93: gait = 0.0; gait_t = rng.randf_range(1.5, 5.0)
		else: gait = 0.0; gait_t = rng.randf_range(12.0, 30.0); say("stops, winded")
	want_speed = 0.0 if halt > 0.0 else gait; head = "up" if want_speed < 0.1 else "walk"
	look_at_pt = mate.pos if mate != null and want_speed < 0.1 and halt <= 0.0 else null
	if crumbs.is_empty() or here.distance_to(crumbs[-1]) > 1.3: crumbs.append(here); if crumbs.size() > 160: crumbs.pop_front()
	var to := legs[mini(leg, legs.size() - 1)]
	if here.distance_to(to) < 7.0:
		leg += 1
		if leg >= legs.size(): _chase_over(); return
	var side := (to - here).normalized().orthogonal(); goal = to + side * 14.0 * _n.get_noise_1d(clock * 0.9 + 900) * clampf(here.distance_to(to) / 25.0, 0, 1)
	# brush, water or a fence of trees: if she is getting nowhere she picks another way
	_stuck += dt
	if _stuck > 3.0:
		if want_speed > 2.0 and here.distance_to(_was) < 2.5: legs.insert(leg, here + (to - here).normalized().rotated(rng.randf_range(0.8, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0)) * 18.0)
		_stuck = 0.0; _was = here
## Nose to her trail, a few jumps behind, grunting as he goes
func _run_after_her(dt: float) -> void:
	halt -= dt; grunt_t -= dt; var here := _here(); chased = chased + dt if mate != null and mate.state == FLEE else 0.0
	if mate == null or mate.state >= HIT or mate.state == GONE or mate.left_farm or mate.state < CHASE: _lost_her(); return
	var gap := here.distance_to(mate._here()); var tr: Array = mate.crumbs
	var near := 0; var nd := 1e9            # wherever he is, he picks her trail up at the freshest part near him
	for i in tr.size():
		var q := here.distance_to(tr[i]); if q <= nd + 0.4: nd = minf(nd, q); near = i
	if nd < 2.6: near += 1
	if near > 0: tr = tr.slice(mini(near, tr.size() - 1)); mate.crumbs = tr
	goal = tr[0] if not tr.is_empty() and gap > 9.0 else mate._here(); look_at_pt = null
	if gap > (45.0 if chased > 6.0 else 80.0) and mate.state == FLEE or gap > 80.0: _lost_her(); return
	_stuck += dt
	if _stuck > 1.6:                      # hung up on something: he cuts straight to where she went next
		if want_speed > 2.0 and here.distance_to(_was) < 1.6:
			for i in mini(6, tr.size() - 1): tr.pop_front()
			_round = 1.4; _round_to = here + (goal - here).normalized().rotated(1.3 if rng.randf() < 0.5 else -1.3) * 12.0
		_stuck = 0.0; _was = here
	if _round > 0.0: _round -= dt; goal = _round_to
	if halt > 0.0: want_speed = 0.0; head = "up"
	elif gap > 26.0: want_speed = 8.4; head = "trail"
	elif gap > 13.0: want_speed = clampf(mate.speed * 1.10, 3.2, 8.4); head = "trail"
	elif gap > 6.5: want_speed = clampf(mate.speed, 1.3, 7.0); head = "trail"
	else: want_speed = 0.0 if mate.speed < 0.4 and gap < 4.5 else clampf(mate.speed * 0.8, 0.7, 5.0); head = "up" if want_speed < 0.1 else "trail"; look_at_pt = mate.pos if want_speed < 0.1 else null
	if grunt_t <= 0.0:
		if grunts <= 0: grunts = rng.randi_range(1, 5)
		grunts -= 1; grunt_t = rng.randf_range(0.45, 1.1) if grunts > 0 else rng.randf_range(3.0, 12.0)
		if ears: ears.at("grunt", body.nose(), -9.0 + rng.randf_range(-2.5, 1.5))
func _lost_her() -> void:
	if not doe: daze = rng.randf_range(60, 150)
	say("has shaken him" if doe else "has lost her"); mate = null; var here := _here(); var best := 1e9; var r := route; var k := 0
	for q in land.routes:
		for i in range(0, q.pts.size() - 4, 3): var d := here.distance_to(q.pts[i]); if d < best: best = d; r = q.pts; k = i
	var own := PackedVector2Array(); var n := maxi(1, int(best / 1.5))
	for i in n: own.append(here.lerp(r[k], float(i) / n))
	own.append_array(r.slice(k)); route = own; idx = 0; alarm *= 0.5; after_alert = TRAVEL; _go(ALERT); timer = rng.randf_range(4, 12); alert_at = clock; want_speed = 0
## Far enough off that you won't see the end of it
func _chase_over() -> void:
	if to_hunter() > 105.0:
		for d in [self, mate]: if d != null and d.state == CHASE: d.say("runs on out of the area"); d.state = GONE; d.left_farm = true; d.body.visible = false; d.want_speed = 0; d.moving = false
		return
	var h: Vector3 = hunter.call(); var out := (_here() - Vector2(h.x, h.z)).normalized().rotated(rng.randf_range(-0.6, 0.6)); var q := (_here() + out * 60.0).clamp(-Vector2(land.lim - 14, land.lim - 14), Vector2(land.lim - 14, land.lim - 14))
	if q.distance_to(_here()) < 20.0: q = -_here() * 0.8
	legs.append(q)
func _chase_hears(p: Vector3, _d: float, snr: float, kind: String) -> void:
	if kind == "mert":                    # the one thing that will stop him, for a moment
		if rng.randf() < (0.35 if doe else 0.72): halt = rng.randf_range(2.0, 5.0); look_at_pt = p; _stops += 1; say("stops at the mert, %.0f yd" % (to_hunter() / Land.YD))
		_nervous(0.12 if doe else 0.05)
	elif kind == "grunt":
		if not doe and rng.randf() < 0.18: halt = rng.randf_range(1.0, 2.5); look_at_pt = p; say("looks up at the grunt")
	elif kind in ["bleat", "rattle"]:
		if not doe and rng.randf() < 0.12: halt = rng.randf_range(1.0, 2.5); look_at_pt = p; say("looks up at the %s" % kind)
	elif snr > 12.0: startle(p, 0.10 + snr * 0.010, kind)
## A buck in this state will run right under your stand. She is keeping half an eye out for both of them
func _sense_chasing(dt: float, motion: float) -> void:
	if to_hunter() > 200.0 or rider: return
	var care := (0.24 if to_hunter() < 55.0 else 0.07) if doe else (0.05 if to_hunter() < 20.0 else 0.015); scent_now = air.scent_at(body.nose()); alarm = maxf(0.0, alarm - (0.010 if doe else 0.03) * dt)
	if scent_now > 0.018: _smells(dt * 0.85 * care * minf(scent_now / 0.038, 3.0))
	seen = maxf(0, seen + (_sees(hunter.call(), motion) * (0.8 if doe else 0.35) - 0.19) * dt * 2.1)
	if seen > 0.34: seen = 0.0; startle(hunter.call(), 0.34, "movement")
	if alarm > (0.85 if doe else 1.05): flee("scent" if scent_now > 0.018 else "movement")

## Any sound that isn't a deer call or the shot itself
func hear(p: Vector3, db: float, kind: String) -> void:
	if (state >= FLEE and state != GONE) or left_farm: return
	var d := p.distance_to(pos)
	var level := db - 20.0 * log(maxf(d, 1)) / log(10.0) - 0.04 * d
	var mask := 19.0 + 4.5 * air.now() + (7.0 if speed > 0.2 and not wet else 0.0) + (4.0 if head in ["graze", "nibble"] else 0.0)
	var snr := level - mask
	if snr < 2: return
	if state == BED:
		if d < 75.0 and snr > 6.0 and kind not in ["grunt", "mert", "bleat", "rattle"]:
			_nervous(0.05 + (snr - 6.0) * 0.022); look_at_pt = p
			if alarm > 0.62: _up_and_out(kind)
		return
	if state == GONE:
		look_at_pt = p; moving = false; hide_t = maxf(hide_t, 12)
		if snr > 13 and d < 55: _bust(kind)
		return
	if state == CHASE: _chase_hears(p, d, snr, kind); return
	match kind:
		"grunt": _grunt(p, d, snr)
		"mert": _mert(p, d, snr)
		"bleat": _bleat(p, d)
		"rattle": _rattle(p, d)
		_: 
			if snr > 9 or (state == ALERT and snr > 5): startle(p, 0.12 + snr * 0.012, kind)
			else: _nervous(0.03); 

func _staring(p: Vector3) -> bool:
	if head in ["graze", "nibble"]: return false
	var a := atan2(-(p.x - pos.x), -(p.z - pos.z)); return absf(angle_difference(yaw + body.look, a)) < 0.6

func _grunt(p: Vector3, d: float, snr: float) -> void:
	if doe:                                    # a doe hears a buck and mostly wants nothing to do with him
		look_at_pt = p; detour = null; nib_t = 0; after_alert = state if state != ALERT else TRAVEL; _go(ALERT); timer = rng.randf_range(3, 8); _nervous(0.06); return
	var since := clock - last_call; last_call = clock
	if since < 120: calls += 1
	else: calls = 1
	say("hears grunt (%d) at %.0f yd" % [calls, d / Land.YD])
	if d < 45 and _staring(p) and state != FEED: startle(p, 0.22, "called while he was looking"); return
	if calls > 3: startle(p, 0.10 * (calls - 2), "too much calling"); return
	if state == ALERT: look_at_pt = p; timer = maxf(timer, 5); _nervous(-0.03); return
	if d < 9: startle(p, 0.3, "call from right on top of him"); return
	if rng.randf() < 0.45 + 0.45 * boldness - 0.7 * alarm - 0.14 * (calls - 1):
		detour = null; nib_t = 0; _go(CURIOUS); timer = rng.randf_range(2.5, 6); moving = false; want_speed = 0; look_at_pt = p; head = "peer"
		# he'd rather come in from downwind, where his nose can check the story
		var toward := Vector2(pos.x - p.x, pos.z - p.z).normalized(); var w := air.dir()
		var turn := clampf(toward.angle_to(w), -1.1, 1.1) * lerpf(0.9, 0.35, boldness)
		goal = Vector2(p.x, p.z) + toward.rotated(turn) * rng.randf_range(11, 20); eager = 0.85
	else:
		detour = null; nib_t = 0; look_at_pt = p; after_alert = state; _go(ALERT); timer = rng.randf_range(4, 9); want_speed = 0

## What he makes of any call before he decides about this one. True: that settled it
func _heard_call(p: Vector3, d: float, kind: String, close: float) -> bool:
	var since := clock - last_call; last_call = clock; calls = calls + 1 if since < 120 else 1
	say("hears %s (%d) at %.0f yd" % [kind, calls, d / Land.YD])
	if d < 45 and _staring(p) and state != FEED: startle(p, 0.22, "called while he was looking"); return true
	if calls > 3: startle(p, 0.10 * (calls - 2), "too much calling"); return true
	if state == ALERT: look_at_pt = p; timer = maxf(timer, 5); _nervous(-0.03 if kind != "rattle" else 0.02); return true
	if d < close: startle(p, 0.3, "call from right on top of him"); return true
	return false
## How he goes about it: straight in or round by the downwind side, quickly or a few steps at a time
func _come_in(p: Vector3, round_: float, near_: float, far_: float, pace_: float) -> void:
	detour = null; nib_t = 0; _go(CURIOUS); timer = rng.randf_range(1.5, 5); moving = false; want_speed = 0; look_at_pt = p; head = "peer"; eager = pace_
	var toward := Vector2(pos.x - p.x, pos.z - p.z).normalized(); goal = Vector2(p.x, p.z) + toward.rotated(clampf(toward.angle_to(air.dir()), -1.1, 1.1) * round_) * rng.randf_range(near_, far_)
func _only_listens(p: Vector3) -> void: detour = null; nib_t = 0; look_at_pt = p; after_alert = state if state != CURIOUS else TRAVEL; _go(ALERT); timer = rng.randf_range(4, 9); want_speed = 0

## A doe bleating. Other does and fawns come to see who it is, and so will a buck who isn't looking for a fight, most of all in the rut
func _bleat(p: Vector3, d: float) -> void:
	if _heard_call(p, d, "bleat", 7.0): return
	var want := 0.62 if doe else 0.58 - 0.50 * boldness + 0.22 * rut
	if rng.randf() < want - 0.7 * alarm - 0.15 * (calls - 1): _come_in(p, 0.25 if doe else 0.7, 10, 19, 0.75 if doe else 0.9)
	else: _only_listens(p)

## Two bucks fighting. An old, bold one comes to see who they are, and quickly. A young or timid one wants no part of it, and does keep clear
func _rattle(p: Vector3, d: float) -> void:
	if _heard_call(p, d, "rattle", 20.0): return
	if doe:
		_only_listens(p); _nervous(0.10 if not button else 0.0)
		if d < 60.0 and rng.randf() < 0.45 and not button: look_at_pt = null; _sneak_off(); pace = 1.1
		return
	var years := float(info.age) if info != null else 3.0; var want := minf(0.02 + 0.80 * (boldness - 0.40) + 0.05 * (years - 2.0) + 0.30 * rut, 0.75)
	if rng.randf() < want - 0.7 * alarm - 0.20 * (calls - 1): say("comes looking for the fight"); _come_in(p, lerpf(0.85, 0.25, boldness), 12, 22, rng.randf_range(1.5, 2.6)); timer = rng.randf_range(0.8, 2.5)
	elif boldness < 0.42 or years < 2.0:
		_only_listens(p); _nervous(0.14); if rng.randf() < 0.55: look_at_pt = null; _sneak_off(); pace = 1.1
	else: _only_listens(p)
var eager := 0.85; var rut := 0.0
var scrape = null; var _dug := false; var _digging := false      # a scrape he keeps up that isn't one of the ones laid out with the trails: the one you made, if he took to it

func _mert(p: Vector3, d: float, snr: float) -> void:
	var again := clock - last_mert < 40; last_mert = clock
	say("hears mert at %.0f yd" % (d / Land.YD))
	startle(p, 0.42 if again else (0.24 if d > 14 else 0.32), "mert")
	if state == ALERT: alarm = maxf(alarm, 0.36); timer = rng.randf_range(4.0, 9.0)

func mood() -> String:
	if state >= FLEE: return "spooked"
	if state == ALERT or alarm > 0.5: return "alert"
	if state == CURIOUS or alarm > 0.28 or state == STAGE: return "curious"
	return "relaxed"

## The bow's noise has just reached him
func hears_shot() -> void:
	if state == GONE:
		if to_hunter() < 130: _bust("the shot")
		return
	if state >= FLEE: return
	if to_hunter() > 125.0 or state == BED and to_hunter() > 60.0:       # a bow is quiet: from this far it is only a small sound in the woods
		if to_hunter() < 200.0 and state != BED: _nervous(0.08)
		return
	var m := mood(); var r: float
	match m:
		"alert": r = rng.randf_range(0.09, 0.13); duck_max = rng.randf_range(0.36, 0.46)
		"curious": r = rng.randf_range(0.15, 0.20); duck_max = rng.randf_range(0.26, 0.36)
		_: r = rng.randf_range(0.24, 0.33); duck_max = rng.randf_range(0.14, 0.24)
	if head in ["graze", "nibble"]: r += 0.03
	duck_t = r; bolt_t = r + rng.randf_range(0.30, 0.42)
	say("hears the bow, mood %s, reacts in %.2f s" % [m, r])

func struck(h: Dictionary) -> void:
	hit = h; var o: Dictionary = h.organs; bolt_t = -1; duck_t = -1
	var solid := o.has("shoulder") and int(o.shoulder) > 3
	var lungs := int(o.has("lungL")) + int(o.has("lungR"))
	var fatal := ""
	if o.has("spine"): fatal = "spine"
	elif o.has("heart") and not solid: fatal = "heart"
	elif lungs == 2 and not solid: fatal = "lungs"
	hit["fatal"] = fatal
	hit["kind"] = fatal if fatal != "" else ("lung1" if lungs > 0 else ("liver" if o.has("liver") else ("gut" if o.has("gut") else ("shoulder" if solid else "flesh"))))
	say("HIT %s organs %s" % [hit.kind, o.keys()])
	detour = null; nib_t = 0; look_at_pt = null
	_go(HIT); duck_max = 0.12; hit_at = pos; hit_yd = to_hunter() / Land.YD
	# how he takes it is the first clue
	match hit.kind:
		"heart", "lungs": body.jolt = 1.0; flag = false; want_speed = 10.5; run_left = rng.randf_range(11, 36) if fatal == "heart" else rng.randf_range(45, 105)
		"lung1": body.jolt = 0.7; flag = false; want_speed = 9.0; run_left = rng.randf_range(110, 170); need = rng.randf_range(200, 320)
		"liver": flag = false; want_speed = 4.6; run_left = rng.randf_range(60, 110); need = rng.randf_range(150, 240)
		"gut": flag = false; want_speed = 3.2; run_left = rng.randf_range(45, 90); need = rng.randf_range(420, 600)
		"spine": want_speed = 0; speed = 0
		_: body.jolt = 0.6; flag = rng.randf() < 0.6; want_speed = 9.5; run_left = 300.0
	var hh: Vector3 = hunter.call(); var away := Vector2(pos.x - hh.x, pos.z - hh.z).normalized(); var home := (route[0] - Vector2(pos.x, pos.z)).normalized()
	var f := Vector2(-sin(yaw), -cos(yaw)); goal = Vector2(pos.x, pos.z) + (away * 0.4 + f * 0.7 + home * 0.5).normalized() * 300
	if fatal == "spine": _go(DOWN)

## Sign left behind while a hit deer moves
const SIGN := {"heart": [0.8, .075, Color(.23, .008, .006)], "lungs": [1.1, .065, Color(.30, .022, .020)], "lung1": [2.6, .045, Color(.28, .022, .020)], "liver": [3.0, .045, Color(.105, .006, .006)], "gut": [5.5, .035, Color(.12, .055, .018)], "shoulder": [4.0, .035, Color(.24, .010, .008)], "flesh": [4.5, .035, Color(.25, .010, .008)], "spine": [9, .05, Color(.22, .01, .01)]}
func _bleed(dist: float) -> void:
	bled += dist
	if not drip.is_valid() or hit_at.distance_to(pos) < 5.0: return
	var q: Array = SIGN[hit.kind]; var gap: float = q[0] * (1.0 + 1.6 * jumped); var gone := hit_at.distance_to(pos)
	if hit.kind in ["flesh", "shoulder"]: gap *= 1.0 + gone / 45.0
	if bled > gap * rng.randf_range(0.5, 1.6): bled = 0; signs += 1; drip.call(pos, q[1] * rng.randf_range(0.5, 1.5), q[2])

## Minutes go by. A deer that is left alone where he lay down will die there.
func pass_time(minutes: float) -> void:
	lain += minutes
	if state == LAID and lain >= need: say("died in his bed"); hit["fatal"] = hit.kind; _go(DOWN)

func bump() -> void:
	jumped += 1; say("JUMPED from his bed, had lain %.0f of %.0f min" % [lain, need]); need = lain + (need - lain) * 0.8 + 60
	_go(HIT); body.lie = 0; want_speed = 8.0; run_left = rng.randf_range(150, 260); flag = false
	var h: Vector3 = hunter.call(); goal = Vector2(pos.x, pos.z) + (Vector2(pos.x - h.x, pos.z - h.z).normalized() + Vector2(rng.randf_range(-.6, .6), rng.randf_range(-.6, .6))).normalized() * 300

# ---------------------------------------------------------------- each step
func step(dt: float, motion: float) -> void:
	clock += dt; timer -= dt; _tick -= dt; daze -= dt
	if _blow_again > 0:
		_blow_again -= dt
		if _blow_again <= 0 and state == FLEE and ears: ears.at("blow", body.nose(), 0.0)
	if ear_t > 0:
		ear_t -= dt
		if ear_t <= 0: hears_shot()
	if _tick <= 0: _tick = 0.1; _sense(0.1, motion)
	# the drop
	if duck_t > 0:
		duck_t -= dt
		if duck_t <= 0: duck_v = 0.001
	if duck_v != 0:
		if duck_v > 0:
			duck_v += 8.6 * dt; duck += duck_v * dt
			if duck >= duck_max: duck_v = -1.6
		else:
			duck += duck_v * dt
			if duck <= 0: duck = 0; duck_v = 0
	if bolt_t > 0:
		bolt_t -= dt
		if bolt_t <= 0 and state < FLEE:
			var calm := mood() == "relaxed"; flee("the shot")
			if calm and rng.randf() < 0.35: second_look = true; run_left = rng.randf_range(22, 40)
	if state == HIT and run_left < 9.0 and str(hit.get("fatal", "")) != "" and want_speed > 5.5: want_speed = 5.5      # his legs go before he does
	match state:
		BED:
			head = "up"; want_speed = 0; if not am or settled: body.lie = 1.0 if to_hunter() < 90.0 else body.lie
			if timer <= 0 and not settled:
				body.lie = 0.0
				if am: _go(FEED); moving = true; timer = 6
				else: _go(TRAVEL); moving = true; timer = 8
		TRAVEL: _travel(dt)
		STAGE:
			want_speed = 0; head = "up" if fmod(clock, 9.0) < 6.5 else "down"
			if timer <= 0:
				if am: _go(BED); settled = true; timer = INF; say("beds down")
				elif land.id != "farm" and land.openness(pos.x, pos.z) < 0.3 and _next_leg(): _go(TRAVEL); moving = true; timer = 8
				else: _go(FEED); goal = _feed_spot(); moving = true; fed = rng.randf_range(90, 330)
		FEED: _feed(dt)
		ALERT:
			want_speed = 0; head = "peer"; alarm = maxf(0.0, alarm - 0.008 * dt)
			if alarm > 0.42 and ears and rng.randf() < dt * 0.10: ears.at("stomp", pos, -5); body.stamp()
			if timer <= 0:
				look_at_pt = null
				if button and alarm < 0.75 and rng.randf() < 0.45:      # what IS that? He comes a little closer to find out
					var hp: Vector3 = hunter.call(); var me := Vector2(pos.x, pos.z); alarm *= 0.6; _go(TRAVEL); detour = me + (Vector2(hp.x, hp.z) - me).normalized().rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(4, 11); moving = true; timer = 0; pace = 0.6; say("wanders over for a look")
				elif alarm > 0.62 and rng.randf() < 0.6: _sneak_off()
				else: alarm *= 0.75; _go(after_alert if after_alert != ALERT else TRAVEL); timer = 6; moving = true
		CURIOUS: _curious(dt)
		CHASE:
			if doe: _run_from_him(dt)
			else: _run_after_her(dt)
		FLEE:
			if second_look and run_left <= 0:
				second_look = false; flag = false; alarm = 0.72; state = ALERT; say("stops to look back"); after_alert = TRAVEL; timer = rng.randf_range(9, 20); look_at_pt = hunter.call(); want_speed = 0
			elif run_left <= 0: _go_quiet()
		GONE: _hide(dt)
		HIT:
			if run_left <= 0:
				if hit.fatal != "":
					_go(DOWN); want_speed = 0
					if ears: ears.at("crash", pos, 1.0)
				elif need < INF and jumped < 3: _go(LAID); want_speed = 0
				else: _go_quiet()
		LAID:
			want_speed = 0; head = "up" if fmod(clock, 11.0) < 6.0 else "walk"; body.lie = move_toward(body.lie, 1.0, dt * 0.9); pass_time(dt / 60.0)
			if state == LAID and to_hunter() < 26.0 + 14.0 * boldness: bump()
		DOWN: body.lie = move_toward(body.lie, 0.0, dt * 2); dead = move_toward(dead, 1.0, dt * (2.6 if hit.get("kind", "") == "spine" else 1.5)); head = "down"; look_at_pt = null
	_wait_for_him(dt); _move(dt)
	closest = minf(closest, to_hunter() / Land.YD)
	var lk := 0.0
	if look_at_pt != null and state != FLEE and state != HIT:
		var p: Vector3 = look_at_pt; lk = angle_difference(yaw, atan2(-(p.x - pos.x), -(p.z - pos.z)))
	elif not moving and head in ["up", "peer"]: lk = 1.1 * sin(clock * 0.31 + 2 * sin(clock * 0.13))
	if to_hunter() > 250.0 and dead < 0.5: body.visible = false; body.position = pos; return
	if not left_farm: body.visible = true
	body.pose(dt, pos, yaw, speed, head, lk, duck, flag, dead)

## He has given up on this evening, but he is still out there: he watches his back trail, then works his way
## to thick cover or off the farm. Walk up on him and he will know it.
var hide_t := 0.0; var left_farm := false; var busts := 0; var alert_at := -99.0
var known := false; var spot := 0.0; var spot_yd := 99.0; var spot_lag := randf_range(0.2, 1.2); var spot_t := 99.0      # how far the hunter has got in picking him out, and how long since he was last in plain view
func _go_quiet() -> void:
	_go(GONE); want_speed = 0; flag = false; moving = false; detour = null; nib_t = 0; leaving = false; second_look = false
	hide_t = rng.randf_range(15, 45); alarm = 1.0; look_at_pt = hunter.call()
	var here := Vector2(pos.x, pos.z); var h: Vector3 = hunter.call(); var away := (here - Vector2(h.x, h.z)).normalized(); var best := -99.0; goal = here
	for i in 24:                              # thick, wooded, and farther from you
		var q := here + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(25, 80)
		if _out(q, -10.0) if to_hunter() > 95.0 else _out(q, 14.0): continue
		var sc := away.dot((q - here).normalized()) * 1.2 + land.thickness(q.x, q.y) * 0.9 - land.openness(q.x, q.y) * 3.0 + rng.randf() * 0.5
		if sc > best: best = sc; goal = q

func _hide(dt: float) -> void:
	if left_farm: want_speed = 0; return
	hide_t -= dt; var here := Vector2(pos.x, pos.z)
	if moving:
		want_speed = 0.85 if fmod(clock, 17.0) < 11.0 else 0.0; head = "walk" if want_speed > 0 else "up"
		if here.distance_to(goal) < 2.0 or hide_t < -110: moving = false; hide_t = rng.randf_range(60, 200)
	else:
		want_speed = 0; head = "up"
		if hide_t <= 0:
			look_at_pt = null
			if here.distance_to(goal) > 4.0: moving = true; hide_t = 0
			else: _go_quiet(); hide_t = rng.randf_range(60, 200); moving = false
	if _out(here, 5.0) and to_hunter() > 95.0: left_farm = true; body.visible = false; say("leaves the farm")

## Jumped a second time: he does not stop to work it out
func _bust(why: String) -> void:
	if left_farm: return
	busts += 1; say("JUMPED again: " + why); _go(FLEE); second_look = false; moving = false; look_at_pt = null; head = "walk"
	flag = rng.randf() < 0.85; want_speed = 9.8; alarm = 1.0; run_left = rng.randf_range(110, 190)
	var h: Vector3 = hunter.call(); goal = Vector2(pos.x, pos.z) + (Vector2(pos.x - h.x, pos.z - h.z).normalized() + Vector2(rng.randf_range(-.5, .5), rng.randf_range(-.5, .5))).normalized() * 260
	if ears and rng.randf() < 0.15: _snort()

## Someone on a bike. Deer see farm machines, bikes and dogs go by all the time, and as long as it keeps rolling most of them only watch it past. rider is set by the game
var rider := false; var _rode_by := false; var _leave_in := 0.0; var _quick := 1.0; var _minds := -1; var _watched := false
func _rolls_by(dt: float) -> void:
	var d := to_hunter(); scent_now = 0.0; alarm = maxf(0.0, alarm - 0.01 * dt)
	if d > 110.0: _rode_by = false; _watched = false; return
	if d > 90.0 or state == BED and d > 50.0: return
	if not _rode_by: _rode_by = true; _leave_in = rng.randf_range(3.0, 11.0); _quick = rng.randf_range(0.4, 2.2)
	if _minds < 0: _minds = 1 if rng.randf() < (0.08 if not _jumpy() else 0.22) + 0.5 * maxf(0.0, alarm - 0.3) else 0
	if state == BED:
		if d < (26.0 if _minds == 1 else 7.0): _up_and_out("the bike")
		return
	if leaving or state == ALERT: return
	if d < (50.0 if _minds == 1 else 10.0): say("moves off from the bike"); look_at_pt = null; _sneak_off(); pace = 1.3; return
	if d < 65.0 and not _watched: _watched = true; if rng.randf() < 0.6: say("watches the bike go by"); _only_listens(hunter.call()); timer = rng.randf_range(3.0, 7.0)
## It stopped, and a person got off or sat there. That's a hunter
func _stopped(dt: float) -> void:
	if to_hunter() < 40.0: _leave_in = minf(_leave_in, _quick)      # that close there's nothing to think over
	_leave_in -= dt; if _leave_in > 0.0: return
	_rode_by = false; var d := to_hunter(); if d > 90.0: return
	say("doesn't like that the bike stopped")
	if state == BED: _up_and_out("the bike stopping")
	elif d < 38.0: flee("the bike stopping")
	elif not leaving: look_at_pt = null; _sneak_off(); pace = 1.3

func _sense(dt: float, motion: float) -> void:
	if state == GONE: _sense_hiding(dt, motion); return
	if state == CHASE: _sense_chasing(dt, motion); return
	if state >= FLEE: return
	if to_hunter() > 260.0: return
	if rider: _rolls_by(dt); return
	if _rode_by: _stopped(dt)
	if state >= FLEE: return
	var nose: Vector3 = body.nose(); scent_now = air.scent_at(nose)
	if state == BED:                      # lying down he sees little through the cover, but his nose never sleeps
		alarm = maxf(0.0, alarm - 0.004 * dt); if scent_now > 0.02: _smells(dt * 0.5 * minf(scent_now / 0.02, 4.0))
		var hb: Vector3 = hunter.call(); var db := hb.distance_to(nose)
		if alarm > 0.62: _up_and_out("scent")
		elif db < 26.0 and motion > 0.15 and rng.randf() < dt * 1.6 * (1.0 - db / 26.0) * (1.0 - 0.7 * land.cover(body.eyes(), hb)) * lerpf(0.3, 1.0, light): _up_and_out("movement")
		return
	if scent_now > 0.038: _smells(dt * 0.35 * minf(scent_now / 0.038, 3.0))
	elif scent_now > 0.007: _smells(dt * 0.05 * scent_now / 0.007)
	if state == CURIOUS and scent_now > 0.15 and rng.randf() < dt * 0.35: say("smells a rat and loses interest"); look_at_pt = null; _rejoin()
	if scent_now > 0.007 and alarm > 0.45 and state != ALERT and state != FLEE: startle(null, 0.02, "faint human scent")
	if scent_now > 0.018 and alarm > 0.8: flee("scent"); return
	# eyes
	var h: Vector3 = hunter.call(); var vis := _sees(h, motion)
	var far_off := clampf((h.distance_to(nose) - 45.0) / 55.0, 0.0, 1.0)      # 0 inside 50 yd, 1 past 110
	seen = maxf(0, seen + (vis - lerpf(0.185, 0.235, far_off)) * dt * lerpf(1.85, 0.85, far_off))
	if state == ALERT and clock < study: seen = minf(seen, 0.29)          # each thing she sees she looks over before it adds to the last
	if state == ALERT and clock - alert_at < lerpf(0.4, 2.6, clampf((h.distance_to(nose) - 18.0) / 65.0, 0, 1)): seen = minf(seen, 0.29)      # she has to work out what she is looking at: your moment to freeze
	if seen > 0.30:
		seen = 0.05; study = clock + rng.randf_range(0.5, 1.1); startle(h, (0.20 + 0.25 * clampf(vis, 0, 1)) * lerpf(1.0, 0.42, far_off), "movement")
	if state != ALERT: alarm = maxf(0.0, alarm - 0.006 * dt)
	# your boots leave scent where you walked
	if tracks.is_valid():
		var c := Vector2i(floori(nose.x / 1.5), floori(nose.z / 1.5))
		if tracks.call(c) and not nudged.has(Vector2i(c.x >> 2, c.y >> 2)):
			nudged[Vector2i(c.x >> 2, c.y >> 2)] = true
			if rng.randf() < 0.55 - 0.3 * boldness: startle(Vector3(nose.x, land.height(nose.x, nose.z), nose.z), 0.16, "boot tracks")
			else: _nervous(0.05)

## How plainly he sees you. Movement counts most. On the ground your upright shape gives you away up close even if you freeze.
var upright := 0.0               # set by the game: 0 up in the stand, 1 standing on the ground, less when crouched
func _sees(h: Vector3, motion: float) -> float:
	if button: motion *= 0.7
	var e: Vector3 = body.eyes(); var d: float = e.distance_to(h)
	var a := absf(angle_difference(yaw + body.look, atan2(-(h.x - e.x), -(h.z - e.z))))
	var fov := 1.0 if a < 0.9 else (0.88 if a < 1.9 else (0.6 if a < 2.6 else 0.05))      # nearly all the way round
	var up := {"graze": 0.28, "down": 0.4, "nibble": 0.5, "walk": 0.85, "trail": 0.7}.get(head, 1.0) as float
	if state == ALERT or state == GONE: up = 1.6
	var steep := lerpf(1.0, 0.45, clampf((atan2(h.y - e.y, Vector2(h.x - e.x, h.z - e.z).length()) - 0.12) / 0.4, 0, 1))
	var above := clampf((h.y - e.y - 2.0) / 5.0, 0.0, 1.0); steep *= lerpf(1.0, 0.58 if state != ALERT else 0.80, above)      # danger comes along the ground: they seldom look up into the trees
	var shape := upright * (0.34 if state != ALERT else 0.10) * clampf(1.0 - (d - 8.0) / 34.0, 0, 1)
	var vis := (motion * lerpf(1.0, 1.35, upright) + shape) * fov * up * steep * pow(22.0 / maxf(d, 8.0), 0.9) * lerpf(0.35, 1.0, light)
	if lamp > 0.0 and light < 0.5: vis += 0.9 * lamp * fov * clampf(1.0 - d / (120.0 if lamp > 0.5 else 35.0), 0, 1)      # a white light gives you away from a long way off. Red they barely see
	if vis > 0.12: vis *= 1.0 - land.cover(e, h)
	return vis

func _sense_hiding(dt: float, motion: float) -> void:
	if left_farm: return
	scent_now = air.scent_at(body.nose()); var h: Vector3 = hunter.call()
	var far_off := clampf((h.distance_to(body.nose()) - 45.0) / 55.0, 0.0, 1.0)
	seen = maxf(0, seen + (_sees(h, motion) - lerpf(0.17, 0.42, far_off)) * dt * lerpf(2.1, 1.0, far_off))
	if scent_now > STRONG and _jumpy() and rng.randf() < dt * 0.5: _bust("scent")
	elif seen > 0.42: seen = 0; _bust("movement")

## Walking is a string of small decisions: amble, stop, listen, wander over to a bush, move on, or just keep going.
func _new_pace() -> void:
	var r := rng.randf(); var calm := 1.0 - clampf(alarm * 1.6, 0, 1)
	if r < 0.25: pace = rng.randf_range(0.35, 0.55); timer = rng.randf_range(3, 9)               # a few careful steps
	elif r < 0.70: pace = rng.randf_range(0.65, 0.95); timer = rng.randf_range(5, 18)            # ambling
	else: pace = rng.randf_range(0.95, 1.3); timer = rng.randf_range(14, 45)                     # going somewhere
	pace *= lerpf(0.75, 1.0, calm); timer *= lerpf(0.5, 1.0, calm)

func _pick_bush() -> bool:
	var here := Vector2(pos.x, pos.z); var f := Vector2(-sin(yaw), -cos(yaw)); var best = null; var bs := -99.0
	for q: Vector2 in land.near_brush(here + f * 3.0, 8.5):
		var d := here.distance_to(q)
		if d < 1.6 or q.distance_to(last_nibble) < 4.0 or (q - here).normalized().dot(f) < -0.2 or q.length() < 5.0: continue
		var s := rng.randf() * 1.5 - d * 0.10
		if s > bs: bs = s; best = q
	if best == null: return false
	detour = best; return true

func _travel(dt: float) -> void:
	var here := Vector2(pos.x, pos.z)
	if scrape != null and not _dug and detour == null and not leaving and here.distance_to(scrape) < 26.0 and alarm < 0.3: _dug = true; _digging = true; detour = scrape; timer = 0; pace = 0.75; say("turns off to his scrape")
	if _digging and detour != null:
		if nib_t > 0:                         # he works the branch over with his face, then paws the dirt under it
			nib_t -= dt; want_speed = 0; moving = false; var k := fmod(nib_t, 11.0); head = "up" if k > 6.5 else "graze" if k > 3.5 else "down"
			if k < 3.5 and fmod(nib_t, 1.1) < dt: body.stamp(false); if ears: ears.at("rustle", pos, -7.0)
			if nib_t <= 0: _digging = false; detour = null; _catch_up(); moving = true; _new_pace()
			return
		moving = true; want_speed = clampf(pace, 0.4, 0.85); head = "walk"
		if here.distance_to(detour) < 1.3: nib_t = rng.randf_range(16, 38); say("works his scrape")
		elif timer <= -50: _digging = false; detour = null; _catch_up(); _new_pace()
		return
	if detour != null:
		if nib_t > 0:                         # sniffing and nibbling, with the odd look around
			nib_t -= dt; want_speed = 0; moving = false; head = "nibble" if fmod(nib_t, 7.0) > 1.7 else "up"
			if fmod(nib_t, 3.1) < dt: body.nib = clampf(body.nib + rng.randf_range(-0.35, 0.35), 0, 1)
			if nib_t <= 0: last_nibble = detour; detour = null; _catch_up(); moving = true; _new_pace()
			return
		moving = true; want_speed = clampf(pace, 0.4, 0.85); head = "walk"
		var gap := here.distance_to(detour)
		if gap < 1.12: nib_t = rng.randf_range(4, 24); body.nib = rng.randf(); say("nibbles")
		elif timer <= -16: last_nibble = detour; detour = null; _catch_up(); _new_pace()     # couldn't get to it
		return
	if timer <= 0:
		if moving:
			var r := rng.randf()
			if button and not leaving and rng.randf() < 0.55: _wander(); return
			if r < 0.34 - alarm * 0.5 and not leaving and _pick_bush(): timer = 0; return
			elif r < 0.62: _new_pace()                                     # changes speed without stopping
			else: moving = false; _browse = rng.randf() < 0.4 - alarm; timer = rng.randf_range(1.2, 9) * lerpf(0.8, 2.2, clampf(alarm * 1.6, 0, 1))
		else: moving = true; _new_pace()
	if here.distance_to(route[mini(idx, route.size() - 1)]) < 1.8:
		idx += 1
		if idx >= route.size(): _go(STAGE); moving = false; timer = rng.randf_range(8, 40) * (1.0 + alarm); return
	if lead != null and lead.state == TRAVEL:       # does string along behind the lead doe, never quite in step
		var gap := lead.idx - idx
		if gap > 5: moving = true; pace = 1.15
		elif gap < 1 and moving: moving = false; timer = rng.randf_range(1, 5)
	want_speed = pace if moving else 0.0
	head = "walk" if moving else ("down" if _browse else "up")

## pick the trail back up a little ahead of where he left it
func _catch_up() -> void:
	var here := Vector2(pos.x, pos.z); var best := 1e9; var k := idx
	for i in range(idx, mini(idx + 14, route.size())):
		var d := here.distance_to(route[i])
		if d < best: best = d; k = i
	idx = mini(k + 1, route.size() - 1)
var _browse := false
## A button buck has nowhere to be: off to one side, back the way he came, stop and stare at a tree
func _wander() -> void:
	var here := Vector2(pos.x, pos.z)
	for k in 8:
		var p := here + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 19.0)
		if not _out(p, 6.0) and land.depth(p.x, p.y) < 0.1: detour = p; timer = 0; pace = [0.45, 0.7, 1.0, 1.6][rng.rand_weighted(PackedFloat32Array([3, 4, 2, 0.6]))]; say("wanders off"); return
	_new_pace()

func _feed_spot() -> Vector2:
	for k in 20:
		var g := Vector2(pos.x, pos.z) + (Vector2(rng.randf_range(2, 14), rng.randf_range(-10, 10)) if land.id == "farm" and not am else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3, 13))
		if land.id == "farm" and not am and k < 14 and g.length() < pos.x * 0.6 + 14.0 and rng.randf() < 0.75: continue        # they drift out into the field, not along your end of it
		if land.openness(g.x, g.y) > 0.8: return g
	return Vector2(45, 0) if land.id == "farm" and not am else Vector2(pos.x, pos.z) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))

var fed := INF
func _feed(_dt: float) -> void:
	fed -= _dt
	if early and fed <= 0.0: early = false; am = true; leave_at = clock; route.reverse(); idx = 0; lead = null; say("heads back to bed")
	if am and clock > leave_at and (lead == null or lead.state != FEED): _go(TRAVEL); idx = 0; moving = true; _new_pace(); return
	if not am and fed < 0.0 and land.id != "farm":
		fed = rng.randf_range(60, 200)
		if _next_leg(): _go(TRAVEL); moving = true; timer = 8; return
	if moving:
		want_speed = 0.6; head = "walk"; goal = _short_of(goal); _trek += _dt
		if Vector2(pos.x, pos.z).distance_to(goal) < 1.0 or _trek > 75.0: _trek = 0.0; moving = false; timer = rng.randf_range(7, 22); _browse = true
	else:
		want_speed = 0; head = "graze" if _browse else "up"
		if timer <= 0:
			if _browse: _browse = false; timer = rng.randf_range(1.5, 6)
			elif rng.randf() < 0.45: moving = true; goal = _feed_spot()
			else: _browse = true; timer = rng.randf_range(7, 20)

func _curious(_dt: float) -> void:
	if timer <= 0:
		moving = not moving; timer = rng.randf_range(3, 9) * (1.6 if eager > 1.2 else 1.0) if moving else rng.randf_range(2, 7) * (0.6 if eager > 1.2 else 1.0)
	var here := Vector2(pos.x, pos.z); goal = _short_of(goal); _trek += _dt; if _trek > 300.0: look_at_pt = null; _rejoin(); return
	if here.distance_to(goal) < 1.5:
		if moving: moving = false; timer = rng.randf_range(9, 24); _arrived = true
		elif _arrived and timer < 0.1:
			_arrived = false; look_at_pt = null; alarm += 0.05; _rejoin(); return
	want_speed = minf(eager, 1.0 + here.distance_to(goal) * 0.05) if moving else 0.0; head = "walk" if moving else "peer"      # he slows as he gets close
var _arrived := false

func _rejoin() -> void:
	var here := Vector2(pos.x, pos.z); var best := 1e9
	for i in range(idx, route.size()):
		var d := here.distance_to(route[i])
		if d < best: best = d; idx = i
	_go(TRAVEL); moving = true; detour = null; _new_pace()

func _sneak_off() -> void:
	say("slips away uneasy"); var here := Vector2(pos.x, pos.z); var k := 0; var best := 1e9
	for i in route.size():
		var d := here.distance_to(route[i])
		if d < best: best = d; k = i
	var back := PackedVector2Array()
	for i in range(k, -1, -1): back.append(route[i])
	route = back; idx = mini(2, back.size() - 1); _go(TRAVEL); moving = true; timer = 14; pace = 0.75; detour = null; leaving = true
var leaving := false

var wetfoot := false; var _side := 1.0; var _wade := 0.0
func wading_near(h: Vector2, d: Vector2) -> bool: return land.depth(h.x + d.x * (2.5 + speed * 0.8), h.y + d.y * (2.5 + speed * 0.8)) > 0.45
func _out(q: Vector2, inside: float) -> bool: return absf(q.x) > land.lim - inside or absf(q.y) > land.lim - inside
## He can't walk off while he is still folding his legs or getting them under him. Running for his life is another matter. A deer too far off to be
## drawn isn't being moved through it either, so he is never held; and nothing holds him longer than getting up could take
var _held := 0.0
func _wait_for_him(dt: float) -> void:
	if not body.visible or state in [FLEE, HIT, DOWN] or not body.busy(): _held = 0.0; return
	_held = 0.0 if body.lie > 0.5 else _held + dt      # the wait is counted from when he starts to get up, not from when he lay down
	if _held < 9.0: want_speed = 0.0; speed = 0.0
func _move(dt: float) -> void:
	var ws := want_speed * (1.0 + 0.30 * _n.get_noise_1d(clock * 0.45 + 50)) if want_speed < 3 else want_speed
	# his own legs have the last word on how fast he really goes and how quickly he comes round. The old deer had no say in it
	var legs := body.has_method("drive")
	if not legs: speed = move_toward(speed, ws, dt * (18.0 if state == DOWN else 8.0 if state == CHASE else 14.0 if state == FLEE or (state == HIT and want_speed > 5) else (5.0 if state == HIT else 1.6)))
	if leaving and state == STAGE: _go_quiet()
	if speed < 0.02 and (not legs or ws < 0.02): return
	var here := Vector2(pos.x, pos.z); var tgt := goal
	if state == TRAVEL or (state == ALERT and after_alert == TRAVEL): tgt = route[mini(idx + 1, route.size() - 1)]
	if detour != null and state == TRAVEL: detour = _short_of(detour); tgt = detour
	var d := (tgt - here).normalized()
	if speed < 3 and detour == null: d = d.rotated(0.55 * _n.get_noise_1d(clock * 0.22 + 400))
	for b: Vector3 in land.blocks:            # a blind is too big to sidestep at the last moment: he picks a side early and walks past it
		var to := Vector2(b.x, b.y) - here; var far := to.length(); var wide_ := b.z + 0.8; if far > wide_ + 7.0 + speed: continue
		var need := asin(minf(1.0, wide_ / maxf(far, 0.01))) + (0.5 if far < wide_ else 0.0); var off_ := to.angle_to(d); if absf(off_) < need: d = to.normalized().rotated(need * (1.0 if to.angle_to(Vector2(-sin(yaw), -cos(yaw))) >= 0.0 else -1.0))
	for t: Vector3 in land.near_trunks(here + d * 1.5, 3.0):
		var q := here - Vector2(t.x, t.y); var r := q.length()
		if r < 2.2 + speed * 0.12 and d.dot(-q) > -0.3: d += q / r * (2.4 + speed * 0.12 - r) * 0.8 + Vector2(-q.y, q.x) / r * signf(q.cross(d)) * -0.25
	_wade -= dt
	if land.id != "farm" and _wade <= 0.0 and land.depth(here.x + d.x * (3.0 + speed), here.y + d.y * (3.0 + speed)) > 0.45:      # he skirts the pond and the deep channels
		_wade = 0.25; _side = -1.0 if land.depth(here.x + d.rotated(-0.9).x * 5.0, here.y + d.rotated(-0.9).y * 5.0) < land.depth(here.x + d.rotated(0.9).x * 5.0, here.y + d.rotated(0.9).y * 5.0) else 1.0
	if _wade > -1.0 and land.id != "farm" and wading_near(here, d): d = d.rotated(1.2 * _side)
	d = d.normalized()
	if legs: var r: Vector2 = body.drive(dt, speed, yaw, ws, atan2(-d.x, -d.y), 6.0 if speed > 3 else 1.7); speed = r.x; yaw = r.y
	else: yaw = rotate_toward(yaw, atan2(-d.x, -d.y), dt * (6.0 if speed > 3 else 1.7))
	var f := Vector2(-sin(yaw), -cos(yaw)); here += f * speed * dt
	if speed > 3 or state == FLEE or state == HIT: run_left -= speed * dt
	if state == HIT and speed > 0.3: _bleed(speed * dt)
	if state == HIT and (_out(here, 22.0) or wetfoot) and here.dot(goal) > 0:      # a hit deer turns back along the boundary rather than running off the map
		goal = here * 0.5 + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)); wetfoot = false
	if state == FLEE and _out(here, 6.0) and to_hunter() < 95.0 and here.dot(goal - here) > 0:      # you're close, so he can't just slip off the edge of the world: he cuts along the line
		var hq: Vector3 = hunter.call(); var side := Vector2(-here.y, here.x).normalized(); var off := here - Vector2(hq.x, hq.z)
		goal = here * 0.86 + side * (signf(side.dot(off)) if absf(side.dot(off)) > 1.0 else 1.0) * 200.0
	if land.depth(here.x, here.y) > 0.75: here -= f * speed * dt; wetfoot = true; yaw += dt * 5.0 * _side; run_left -= speed * dt      # too deep to run through: he turns along the edge
	if _out(here, 0.0): run_left = 0; here = here.clamp(-Vector2(land.lim, land.lim), Vector2(land.lim, land.lim))
	pos = Vector3(here.x, land.height(here.x, here.y), here.y)
