extends Node3D
const Kit := preload("res://scripts/deer_kit.gd")
## One evening on the farm.
const VERSION := "1.8"
const SIT := 1080.0             # the last hour and three quarters of light takes this many seconds, and the first does too: just under six times real speed
const EYE := 6.62
var land: Land; var air: Air
var herd: Array[Buck] = []; var buck: Buck; var hurt: Buck = null      # everyone out tonight, the main buck, and one you've hit
var body: Node3D:
	get: return buck.body if buck else null
var season := preload("res://scripts/season.gd").new(); var trail := preload("res://scripts/trail.gd").new(); var lamp := SpotLight3D.new(); var cams := preload("res://scripts/cams.gd").new(); var tacks := preload("res://scripts/tacks.gd").new(); var mocks := preload("res://scripts/mocks.gd").new(); var sets := preload("res://scripts/sets.gd").new(); var bike := preload("res://scripts/bike.gd").new(); var sign_ := preload("res://scripts/sign.gd").new()
var mode := "stand"; var packed := false; var rig_t := 0.0; var _sag := 0.0; var _pull_ := 0.0; var pieces := {}; var haul := 0.0; var _haul_t := 0.0; var _clink := 0.0; var _snag := 0.0
var feet := Vector2.ZERO; var climb := 0.0; var climb_dir := 1; var crouch := 0.0      # stand, ground or climb
var prints := {}; var stride := 0.0; var foot := 1; var warm_walk := 0.0
var chill := 0.0; var sweat := 0.0; var told_cold := 0; var fever := 0.0; var beat_t := 0.0; var still := 0.0; var breath_t := 2.0; var since_seen := 99.0
var waiting := false; var heard_at := Vector3(999, 0, 0); var heard_t := -99.0; var clock_shift := 0.0; var night := false; var weather := "clear"; var rain := 0.0
var ears := Ears.new(); var scenery := Scenery.new()
var cam := Camera3D.new(); var rig := Node3D.new(); var bow := Bow.new(); var gear := preload("res://scripts/gear.gd").new(); var hud := Hud.new(); var ui := CanvasLayer.new(); var panel: Control
var squirrels: Array[Squirrel] = []
var playing := false; var paused := false; var over := false
var t := 0.0; var light := 1.0; var wet := false; var temp := 40.0
var yaw := -PI / 2; var pit := -0.12; var lean := Vector2.ZERO
var turn := Vector2.ZERO; var motion := 0.0; var turn_rate := 0.0; var stir := 0.0      # stir: how lately you moved fast in the stand, 1 just now, 0 after about five still seconds
var glass := 0.0; var ranging := 0.0; var range_yd := 0.0; var range_t := 0.0
var off := Vector2.ZERO           # degrees the sight has drifted from the centre of the peep
var hold := 0.0; var drawing := false; var renock := 0.0; var arrows_left := 4
var flying: Array = []; var stuck: Array = []; var shots: Array = []; var pending_ear := -1.0
var puffs: Array = []; var puff_cd := 0.0; var call_cd := 0.0
var hint := ""; var hint_t := 0.0; var end_t := -1.0; var bird_t := 6.0; var end_text := ""
var rng := RandomNumberGenerator.new(); var wob := FastNoiseLite.new()
var cfg := {"sens": 1.0, "vol": 0.9, "quality": 1, "leaves": 0, "view": 60.0, "start": 0, "clothes": 1, "updates": 1, "place": 0, "when": 0, "hour": 1, "stand": 0, "go": -1, "ease_v": "", "go_am": 330, "tags_now": 1, "testing": -1, "glare": 1.0, "deer": 0, "invert": 0, "smooth": 1, "ease": 0, "slot": 1, "fast_now": 0, "binds": {}}
const PLACES := ["farm", "pocomoke"]; const PLACE_NAMES := ["The farm", "Pocomoke woods"]
var chart := preload("res://scripts/chart.gd").new(); var view_edge := ColorRect.new()
const LIGHT := 365.0            # 6:05 AM, light enough to shoot
const FULL := 470.0; const LOWER := 935.0; const DARK := 1040.0      # broad day from 7:50 to 3:35, too dark to shoot from 5:20
var am := false; var lit := 0.0       # before noon, and how many seconds into the hunt it gets light enough to shoot
var go_at := 930.0; var day_temp := 40.0; var _rose := false; var _early := false
var updater: Node = preload("res://scripts/updater.gd").new()
var speed := 1; var skip := false      # testing only: T cycles the speed, Y runs ahead until he is close
var logf: FileAccess; var test := {}
const K := preload("res://scripts/keys.gd"); var pages = preload("res://scripts/pages.gd").new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.trim_prefix("--").split("="); test[q[0]] = q[1] if q.size() > 1 else "1"
	rng.randomize(); wob.frequency = 1.0
	var c := ConfigFile.new()
	if test.is_empty() and c.load("user://settings.cfg") == OK:
		for k in cfg: cfg[k] = c.get_value("s", k, cfg[k])
		if int(cfg.go) < 0: cfg.go = [300, 330, 345, 360, 405][clampi(int(cfg.hour), 0, 4)] if int(cfg.when) == 1 else 930
		if int(cfg.testing) < 0: cfg.testing = 1          # whoever has been helping test keeps the testing keys
	elif int(cfg.testing) < 0: cfg.testing = 0
	K.load_(cfg.binds); pages.g = self; mocks.g = self
	if int(cfg.go) < 0: cfg.go = 930
	if test.has("map"): cfg.place = PLACES.find(test.map)
	for k in ["when", "hour", "stand", "place", "start", "quality", "go"]: if test.has("cfg-" + k): cfg[k] = int(test["cfg-" + k])
	land = Land.new(PLACES[int(cfg.place)])
	if OS.has_feature("template") and OS.get_processor_count() < 8:          # with only a few processor threads the engine can lock up while it prepares the graphics; this gives it more, from the next start on
		var ov := OS.get_executable_path().get_base_dir().path_join("override.cfg")
		if not FileAccess.file_exists(ov):
			var of := FileAccess.open(ov, FileAccess.WRITE)
			if of:
				of.store_string("[threading]\nworker_pool/max_threads=12\n"); of.close()
				if test.is_empty(): OS.create_process(OS.get_executable_path(), []); get_tree().quit(); return
	if test.has("version"): print("running version ", VERSION); get_tree().quit(); return
	if test.has("after"): season.fresh(); _after_test(int(test.after)); get_tree().quit(); return
	if test.has("lanes"): _lanes(); get_tree().quit(); return
	if test.has("farlook"): season.fresh(); _far_look(); get_tree().quit(); return
	if test.has("stalk"): season.fresh(); _stalk(int(test.stalk)); get_tree().quit(); return
	if test.has("census"): season.fresh(); season.use(land.id); test["season"] = "1"; test["beds"] = "1"; add_child(gear); gear.setup(self); ears.muted = true; _census(int(test.census)); get_tree().quit(); return
	if test.has("skit"): _skit(); get_tree().quit(); return
	if test.has("sim"): season.fresh(); _simulate(int(test.sim)); get_tree().quit(); return
	if not test.is_empty() and c.load("user://settings.cfg") == OK and test.has("cfg"):
		for k in cfg: cfg[k] = c.get_value("s", k, cfg[k])
	add_child(ears); add_child(scenery); scenery.build(land, false)
	Kit.Body.in_woods(land)
	add_child(cam); cam.near = 0.04; cam.far = 900; cam.current = true; cam.add_child(rig); rig.add_child(bow); ears.cam = cam; ears.land = land
	rig.add_child(gear); gear.setup(self)
	add_child(ui)
	var em := ShaderMaterial.new(); em.shader = load("res://shaders/eyes.gdshader"); view_edge.material = em; view_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); view_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(view_edge); ui.add_child(hud); hud.g = self; ui.add_child(chart); chart.setup(self)
	add_child(trail); trail.setup(land); _pick_save(); season.load_(); season.use(land.id); add_child(cams); cams.setup(self); add_child(tacks); tacks.setup(self); sets.g = self; add_child(sets); add_child(bike); bike.setup(self); add_child(sign_); sign_.g = self; _open_season(); ears.noticed.connect(_noticed)
	cam.add_child(lamp); lamp.spot_range = 46; lamp.spot_angle = 36; lamp.spot_angle_attenuation = 1.6; lamp.spot_attenuation = 0.9; lamp.light_energy = 6.0; lamp.light_color = Color(0.92, 0.96, 1.0); lamp.shadow_enabled = true; lamp.visible = false; lamp.position = Vector3(0, 0.12, 0)
	gear.in_hand(rig); _on_layer(rig, 4); lamp.light_cull_mask = 0xFFFFF & ~4; lamp_near.light_cull_mask = 4; lamp_near.omni_range = 1.6; lamp_near.position = Vector3(0.05, 0.22, 0.10); lamp_near.visible = false; cam.add_child(lamp_near)
	if str(cfg.ease_v) != "1.6": cfg.ease_v = "1.6"; cfg.ease = 0; if test.is_empty(): _save()          # this version draws faster, so start from the top again
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	scenery.ease_ = clampi(int(cfg.ease), 0, 5); scenery.quality(int(cfg.quality), get_viewport()); AudioServer.set_bus_volume_db(0, linear_to_db(cfg.vol))
	scenery.time_of_day(0.45); bow.visible = false; _eyes()
	if test.has("ears"): _ear_test(); return
	if test.has("probe"): _probe(); return
	if test.has("saves"): add_child(updater); updater.setup(self); _saves_test(); return
	if test.has("days"): _days_test(); return
	if test.has("trails"): _trail_test(); get_tree().quit(); return
	if test.has("rules"): _rules_test(); get_tree().quit(); return
	if test.has("fourcams"): _four_cams(); get_tree().quit(); return
	if test.has("opensave"): _open_old(); get_tree().quit(); return
	if test.has("bench"): _bench(); return
	if test.has("line"): for p in scenery.posted.slice(0, 400): print("sign %.1f %.1f" % [p.x, p.y])
	if test.has("line"): get_tree().quit(); return
	if test.has("casters"):
		scenery.quality(2, get_viewport()); cam.position = Vector3(-20, 2, 10); scenery.follow(cam.position, true); var tot := {}
		for k in scenery.live: for mi: MultiMeshInstance3D in scenery.live[k]: if mi.cast_shadow != 0: var f: String = "%s %s" % [scenery._fam(land.names[int(k.split("|")[1])]), k[0]]; var ix: int = (mi.multimesh.mesh as ArrayMesh).surface_get_array_index_len(0) / 3; var o: Array = tot.get(f, [0, 0, 0]); tot[f] = [o[0] + ix * mi.multimesh.instance_count, o[1] + mi.multimesh.instance_count, o[2] + 1]
		var ks := tot.keys(); ks.sort_custom(func(a, b): return tot[a][0] > tot[b][0]); for f in ks: print("cast %-10s %7d tris  %5d plants  %3d draws" % [f, tot[f][0], tot[f][1], tot[f][2]])
		get_tree().quit(); return
	if test.has("crit"): RenderingServer.directional_shadow_atlas_set_size(4096, true); get_viewport().msaa_3d = Viewport.MSAA_2X; scenery.sun.directional_shadow_blend_splits = false
	if test.has("fsr2"): get_viewport().msaa_3d = Viewport.MSAA_DISABLED; get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2; get_viewport().scaling_3d_scale = float(test.fsr2)
	if test.has("crit"): pass      # nearly High, at a speed a machine without a graphics card can manage
	if test.has("oldshade"): scenery.lean_shadows = false; scenery.live.clear(); scenery._last = Vector2(1e9, 0)
	if test.has("shot"): _shots(); return
	if test.has("play"): new_hunt(int(test.get("seed", 1))); playing = true; return
	DisplayServer.window_set_title("Hunting Limited"); add_child(updater); updater.setup(self)
	if int(cfg.updates) == 1: updater.check()
	_menu()

## Go to the other property. The old one is put away first.
func travel(id: String) -> void:
	if land.id == id: return
	_no_deer(); buck = null
	for n in squirrels: n.queue_free()
	squirrels.clear(); trail.clear(); _drop_climber()
	land = Land.new(id); scenery.build(land, false); scenery.quality(int(cfg.quality), get_viewport()); trail.land = land; ears.land = land; Kit.Body.in_woods(land); season.use(id); perch = _built_stand(); _mount_hook(); cams.last.clear(); _open_season()

## a new season starts with every camera still in your pack
## The save you played last, or the first there is, or none yet
func _pick_save() -> void:
	if not test.is_empty() and not test.has("saves") and not test.has("slots"): return
	var a: Array = season.all(); season.slot = int(cfg.slot) if int(cfg.slot) in a else (a[0] if not a.is_empty() else 0)
func _use_save(n: int) -> void:
	season.slot = n; season.load_(); season.use(land.id); _shown.clear(); cams.last.clear(); cfg.slot = n; _save(); _open_season()
func _open_season() -> void:
	if not season.started: if test.has("cam1"): cams.first_camera()
	if not season.started: season.started = true; season.save()
	_lay_trails(); cams.show_all(); tacks.show_all(); sets.show_all(); perch = _built_stand(); _mount_hook()
## This save's trails, and this season's changes to them
func _lay_trails() -> void:
	var t0 := Time.get_ticks_msec(); preload("res://scripts/trails.gd").lay(land, season.trails if test.is_empty() or test.has("trails") else 0, season.year); scenery.wear(land.splat, preload("res://scripts/trails.gd").paths(land))
	if test.has("trails"): printerr("trails laid in %d ms, %d of them" % [Time.get_ticks_msec() - t0, land.routes.size()])

func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not paused and not over and test.is_empty(): _pause()

## The log lives beside the game so it is easy to find. The first time, earlier sits are carried over.
func _open_log() -> void:
	logf = null
	var here := OS.get_executable_path().get_base_dir().path_join("hunt_log.txt") if OS.has_feature("template") else "user://hunt_log.txt"
	if not FileAccess.file_exists(here):
		var old := FileAccess.get_file_as_string("user://hunt_log.txt") if FileAccess.file_exists("user://hunt_log.txt") else ""
		var n := FileAccess.open(here, FileAccess.WRITE)
		if n: n.store_string(old); n.close()
		else:                      # folder is read-only: fall back to the old place
			here = "user://hunt_log.txt"
			if not FileAccess.file_exists(here): FileAccess.open(here, FileAccess.WRITE).close()
	logf = FileAccess.open(here, FileAccess.READ_WRITE)

func note(s: String) -> void:
	if logf: logf.store_line("%6.1f  %s" % [t, s]); logf.flush()

func tell(s: String, secs := 3.5) -> void: hint = s; hint_t = secs

## Puts the deer away. A chasing pair hold on to each other, and so do a fawn and the doe she follows once one has set the other running: if they don't
## let go first, none of them is ever cleared from memory, nor the land they stood on
func _no_deer() -> void:
	_part(); for d in herd: d.body.queue_free()
	herd.clear()
func _part() -> void: for d in herd: d.mate = null; d.lead = null; d.nudged.clear()
func _exit_tree() -> void: _part()

# ------------------------------------------------------------------ a new evening
func new_hunt(sd := -1) -> void:
	if sd >= 0: rng.seed = sd
	for n in squirrels: n.queue_free()
	squirrels.clear()
	for a in flying + stuck: a.node.queue_free()
	flying.clear(); stuck.clear(); shots.clear()
	for p in puffs: p.n.queue_free()
	puffs.clear()
	_no_deer(); hurt = null; cross = {}; trail.clear(); prints.clear()
	if season.bucks.is_empty(): season.fresh()
	if test.has("rutday"): season.day = int(test.rutday)
	go_at = float(cfg.go) if test.is_empty() or test.has("cfg-go") else ([305.0, 335.0, 350.0, 365.0, 402.0][int(cfg.hour)] if int(cfg.when) == 1 else LOWER)
	clock_shift = 0; t = 0; am = go_at < 720.0; _rose = go_at >= 600.0
	_drop_climber(); packed = int(cfg.stand) == 1; perch = _built_stand(); sets.holding = ""; sets.door(null, false); chart.visible = false; chore = {}
	lit = (LIGHT - go_at) * SIT / 105.0
	# weather: whatever the forecast on the planning page said
	var k := _forecast(); weather = k.weather; day_temp = int(k.temp); temp = _warmth(); wet = k.wet; rain = float(k.rain)
	scenery.cover = {"clear": rng.randf_range(0.12, 0.38), "clouds": rng.randf_range(0.42, 0.55)}.get(weather, 0.97); scenery.haze = {"clear": 0.8, "clouds": 1.0, "overcast": 1.4, "fog": 4.5, "drizzle": 2.4}[weather]
	air = Air.new(land); air.rng.seed = rng.randi(); air._n.seed = rng.randi() % 9999; air.from_deg = float(k.from); air.speed = float(k.speed); no_tag = false
	t = 0; speed = 1; skip = false; waiting = false; over = false; end_t = -1; arrows_left = 4; hold = 0; renock = 0; yaw = -PI / 2; pit = -0.12; lean = Vector2.ZERO; bow.nocked = true; bow.pull = 0; motion = 0; stir = 0; drawing = false; off = Vector2.ZERO
	chill = 0; sweat = 0; _chase_t = _next_chase(); _dark_told = false; _slow_clock = 0; told_cold = 0; fever = 0; still = 0; since_seen = 99; night = false; _lamp(0); crouch = 0
	var in_stand: bool = not test.is_empty() and not test.has("walk") and not packed; var st: Array = land.info.start
	mode = "stand" if in_stand else "ground"; feet = Vector2.ZERO if in_stand else Vector2(st[0], st[1])
	if not in_stand: yaw = st[2]; pit = -0.04
	_mount_hook(); bike.park()
	gear.reset(not in_stand)
	cams.catch_up(season.day * 1440 + int(minute()))
	# who is out tonight
	var tag = null if test.has("sim") or test.has("census") else ears; var main: Array = season.tonight(rng, land.id != "farm") if test.is_empty() or test.has("season") else [season._buck(3)]
	if not test.is_empty() and not test.has("season"): main[0].wary = 0.0; main[0].bold = rng.randf_range(0.25, 0.9); main[0].bed = rng.randi_range(0, 2)
	for b in main: _add_deer(tag, {"who": season.label(b), "rack": b.rack, "info": b, "kin": b, "scrape": mocks.of(str(b.get("id", ""))), "day": season.day, "rut": season.rut(), "late": _later(b), "early": _early, "am": not _rose, "lit_at": lit}.merged(_bed_today(0.34)))
	var does: int = 0 if test.has("solo") else ([0, 1, 2, 3][rng.rand_weighted(PackedFloat32Array([3, 2, 3, 2]))] if land.id == "farm" else rng.randi_range(3, 6)); var boss: Buck = null
	if main.is_empty(): does = maxi(does, 1)
	# the does that live here come out as families: an old doe, maybe a grown daughter, and this year's fawns at heel. A button buck soon drifts off on his own
	var about: Array = season.ladies.duplicate(); about.shuffle(); var n := 0; var home := {}
	while n < does and not about.is_empty():
		var she: Dictionary = about.pop_back(); home = _bed_today(0.30); _add_deer(tag, {"who": "doe %d" % (n + 1), "doe": true, "kin": she, "late": rng.randf_range(0, 200) + _later(null), "am": not _rose, "lit_at": lit}.merged(home)); boss = herd[-1]; n += 1
		for fw in she.kids:
			if n >= does + 1 or test.has("solo"): break
			_add_deer(tag, {"who": ("button buck %d" if fw.button else "fawn %d") % (n + 1), "doe": true, "button": bool(fw.button), "young": true, "kin": fw, "lead": boss if not bool(fw.button) or rng.randf() < 0.55 else null, "late": rng.randf_range(0, 200) + _later(null), "am": not _rose, "lit_at": lit}); n += 1
		if n < does and not about.is_empty() and rng.randf() < 0.35: var aunt: Dictionary = about.pop_back(); _add_deer(tag, {"who": "doe %d" % (n + 1), "doe": true, "kin": aunt, "lead": boss, "late": rng.randf_range(0, 200) + _later(null), "am": not _rose, "lit_at": lit}); n += 1
	buck = herd[0]
	for d in herd: if d.info != null and (buck.info == null or season.score(d.info) > season.score(buck.info)): buck = d
	if test.has("sim") or test.has("census"): return
	for i in (1 if rng.randf() < 0.3 else 2):
		var s := Squirrel.new(); add_child(s); s.home = Vector2.ZERO if in_stand else feet; s.am = am; s.setup(land, ears, wet, rng.randi()); squirrels.append(s)
	scenery.set_wet(wet); scenery.set_rain(rain); ears.rain = rain
	_open_log(); sign_.lay(land, season.day, season.bucks)
	if logf: logf.seek_end()
	_best_ease = 0; _easy = 0; _fps_n = 0; _fps_t = 0.0; _fps_worst = 0.0
	note("==== v" + VERSION + " %s  day %d  %s %dF  wind %s %.1f m/s  %s leaves  start %s  %s, %s" % [Time.get_datetime_string_from_system(), season.day, weather, temp, air.label(), air.speed, "damp" if wet else "dry", mode, land.id, "out from %s" % cams.clock(int(minute()))])
	note("  drawn by %s at %s" % [RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size])
	for d in herd: note("  out tonight: %s  trail %s  leaves bed in %.0f s  boldness %.2f" % [d.who, d.route_name, d.timer, d.boldness])

## Afternoon deer stay in bed until the light starts to drop. In the rut a buck may be on his feet at any hour
func _later(b) -> float:
	_early = false; if not _rose: return 0.0
	var wait := (LOWER - minute()) * SIT / 105.0
	if wait > 300.0 and b != null and rng.randf() < 0.55 * season.rut(): _early = true; return rng.randf_range(40.0, wait - 250.0)
	return wait + (60.0 if mode == "ground" and wait > -60.0 else 0.0)
## Stay past mid-morning and the day carries on: bedded deer will get up again toward evening, and others drift back in
func _midday() -> void:
	_rose = true; var gone := 0
	for d in herd: if d.state == Buck.GONE and d.hit.is_empty(): gone += 1
	_up_again()
	for i in mini(gone, 2):
		_add_deer(ears, {"who": "doe %d" % (20 + i), "doe": true, "kin": _any_lady(), "late": rng.randf_range(0, 250) + _later(null), "am": false})
		if herd[-1].to_hunter() < 110.0: herd[-1].state = Buck.GONE; herd[-1].left_farm = true; herd[-1].body.visible = false          # nobody appears out of thin air
	note("  midday: %d gone, %d deer about" % [gone, herd.filter(func(d): return d.state < Buck.FLEE).size()])
func _up_again() -> void:
	for d in herd:
		if not d.am or d.state != Buck.BED: continue
		var w := _later(d.info); d.afternoon(w, _early)
## The rut: now and then a doe comes through with a buck on her tail
var _chase_t := INF
func _chase_ok() -> bool: return test.is_empty() or test.has("season") or test.has("chase")
func _next_chase() -> float: var r: float = season.rut() if not test.has("chase") else 1.0; return INF if r < 0.12 else -log(maxf(rng.randf(), 0.02)) * 1400.0 / r
## Often she won't leave: she swings around and brings him back through
func _loop(h: Vector2, by: Vector2) -> Array:
	if rng.randf() > 0.45: return []
	var out := []; var c := by + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(24, 42); var a := (by - c).angle(); var way := 1.0 if rng.randf() < 0.5 else -1.0
	for i in rng.randi_range(4, 9): a += way * rng.randf_range(0.7, 1.1); out.append(c + Vector2.from_angle(a) * c.distance_to(by) * rng.randf_range(0.8, 1.25))
	return out
func _start_chase() -> bool:
	if herd.any(func(d): return d.state == Buck.CHASE) or herd.filter(func(d): return not d.left_farm).size() > 14: return false
	var h := feet if mode in ["ground", "ride"] else Vector2(perch.tree.x, perch.tree.y); var edge: float = land.lim - 14.0; var from := Vector2.ZERO; var ok := false
	for k in 40:                           # they come from beyond where you can see
		from = h + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(125, 185); if absf(from.x) < edge and absf(from.y) < edge and land.openness(from.x, from.y) < 0.3 and land.depth(from.x, from.y) < 0.1: ok = true; break
	if not ok: return false
	var who = null; var out: Array = herd.map(func(d): return d.info); var pool: Array = season.bucks.filter(func(b): return int(b.away_until) <= season.day and not b in out)
	if not pool.is_empty(): var w := PackedFloat32Array(); for b in pool: w.append(0.35 + season.score(b)); who = pool[rng.rand_weighted(w)]
	var he: Buck = null
	if who != null: _add_deer(ears, {"who": season.label(who), "rack": who.rack, "info": who, "kin": who, "day": season.day, "rut": season.rut()}); he = herd[-1]
	else:
		for d in herd: if not d.doe and d.state in [Buck.BED, Buck.TRAVEL, Buck.FEED] and d.to_hunter() > 125.0: he = d; break
		if he == null: return false
	_add_deer(ears, {"who": "chased doe", "doe": true, "kin": _any_lady()}); var she: Buck = herd[-1]
	# past you, or well wide of you, and away on the far side
	var line := (h - from).normalized(); var near := rng.randf_range(10, 48) if rng.randf() < 0.65 else rng.randf_range(65, 120); var by := h + line.orthogonal() * near * (1.0 if rng.randf() < 0.5 else -1.0); var far := by + line.rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(130, 180); var path := PackedVector2Array()
	for q in [from.lerp(by, 0.45) + line.orthogonal() * rng.randf_range(-32, 32), by] + _loop(h, by) + [by.lerp(far, 0.5) + line.orthogonal() * rng.randf_range(-35, 35), far]:
		var p: Vector2 = q.clamp(-Vector2(edge, edge), Vector2(edge, edge)); for k in 12: if land.depth(p.x, p.y) < 0.2: break
		else: p = p.lerp(h, 0.12)
		path.append(p)
	she.start_chase(he, path, from); he.start_chase(she, path, from - (path[0] - from).normalized() * rng.randf_range(9, 20)); note("  a chase: %s after a doe, from %.0f yd, passing at %.0f yd" % [he.who, from.distance_to(h) / Land.YD, near / Land.YD])
	if test.has("allday"): print("CHASE %s %s" % [cams.clock(int(minute())), he.who])
	return true
## Coldest before sunrise, warmest early in the afternoon
func _warmth() -> float: return _temp_at(day_temp, minute())
## Today's weather. It is settled when the day begins, so you can dress for it; by the afternoon it may have turned a little
func _forecast() -> Dictionary:
	var real_ := test.is_empty() or test.has("season"); var k: Dictionary = season.sky if real_ else {}; var later: bool = season.clock > 0 and real_
	if k.has("speed") and k.has("rain") and not (later and not k.get("later", false)): return k
	var fresh_ := not k.has("speed") or not k.has("rain")
	if fresh_ or rng.randf() < 0.3:
		var w: String = ["clear", "clouds", "overcast", "fog", "drizzle"][rng.rand_weighted(PackedFloat32Array([4, 3, 2, 0.8, 1.1]))]; var damp: bool = rng.randf() < 0.25 or w in ["fog", "drizzle"] or not fresh_ and bool(k.wet)
		k = {"weather": w, "temp": rng.randi_range(24, 50) if fresh_ else int(k.temp), "wet": damp, "rain": rng.randf_range(0.35, 0.8) if w == "drizzle" else 0.0, "from": k.get("from", 0.0)}
	if fresh_ or rng.randf() < 0.35: k["from"] = [270.0, 315.0, 225.0, 0.0, 180.0, 292.0, 247.0, 90.0][rng.rand_weighted(PackedFloat32Array([3, 3, 2, 2, 1.5, 3, 2, 0.6]))]
	k["speed"] = [0.5, 1.2, 2.2, 3.6][rng.rand_weighted(PackedFloat32Array([2, 3, 3, 1.4] if k.weather != "fog" else [5, 2, 0, 0]))]; k["later"] = later
	if real_: season.sky = k; season.save()
	return k
static func _temp_at(day: float, at: float) -> float: var m := fposmod(at, 1440.0); return day - 8.0 + 16.0 * smoothstep(400.0, 840.0, m) * (1.0 - 0.55 * smoothstep(900.0, 1200.0, m))
## Some evenings a deer lies up in one of the thickets, closer than you would think
func _bed_today(chance: float) -> Dictionary:
	if not _rose or not test.is_empty() and not test.has("beds") or rng.randf() > chance or land.thick.is_empty(): return {}
	var near: Array = land.thick.filter(func(q): return Vector2(q[0], q[1]).length() > 45.0 and (land.id != "farm" or q[0] < 20.0)); if near.is_empty(): return {}
	var q: Array = near[rng.randi() % near.size()]; return {"bed_at": Vector2(q[0], q[1]) + Vector2.from_angle(rng.randf() * TAU) * q[2] * rng.randf_range(0.0, 0.5)}

## A doe from around here who isn't already out
func _any_lady() -> Dictionary:
	var out: Array = herd.map(func(d): return d.kin.get("id", "")); var l: Array = season.ladies.filter(func(q): return not q.id in out); return l[rng.randi() % l.size()] if not l.is_empty() else season._lady(2)
func _add_deer(e, opt: Dictionary, _size := 0.0) -> void:
	var k: Dictionary = opt.get("kin", {}); if k.is_empty(): k = opt.info if opt.get("info") != null else (season._lady(3) if opt.get("doe", false) else season._buck(3))
	season.looks(k); var b := Kit.new_body(); add_child(b); b.setup(land, {"look": k.look, "age": int(k.get("age", 0)), "doe": opt.get("doe", false) and not opt.get("button", false), "young": opt.get("young", false), "button": opt.get("button", false)}, season.rut(), season.day); opt["kin"] = k
	var d := Buck.new()
	d.hunter = _eye
	d.log_cb = note
	d.drip = trail.drop
	d.tracks = _printed
	opt["late"] = opt.get("late", 0.0); d.start(land, air, b, e, wet, rng.randi(), opt); herd.append(d)

func _printed(c: Vector2i) -> bool: return prints.has(c)

func _route_yd() -> float:
	var b := 999.0
	for p in buck.route: b = minf(b, p.length() / Land.YD)
	return b

const LADDER := Vector2(-0.15, 0.85)      # the foot of the stand that comes with the place
## Where you are up a tree: which trunk, how thick, how high the platform is, which way it faces (0 is east), and whether it is your climber
var perch := {"tree": Scenery.STAND_TREE, "r": 0.22, "up": 5.0, "face": 0.0, "own": false}
## With nothing under you yet it's the stand that came with the place. If you have taken that down there's no hook on its tree either
func _built_stand() -> Dictionary:
	var h = sets.home() if sets.g else null
	return sets.perch(h) if h != null else {"tree": Scenery.STAND_TREE, "r": 0.22, "up": 5.0, "face": 0.0, "own": false, "gone": true}
## Ground level under whatever you are up in
func _foot_y() -> float: return land.height(perch.tree.x, perch.tree.y) if perch.own else float(perch.get("gy", land.height(0, 0)))
func _mount_hook() -> void:
	var kind := str(perch.get("kind", ""))
	if sets.is_blind(kind): var c2 := _on_platform(Vector2(-0.80, 0.62)); gear.mount_in(Vector3(c2.x, _foot_y() + float(perch.up) + (1.70 if kind == "tower" else 1.42), c2.y), -float(perch.face), 0.41 if kind == "tower" else 0.17); return
	if kind == "ladder" and perch.e.has("tx"):
		var m := _tree_mesh(Vector3(perch.e.tx, perch.e.tz, 0.2)); var a: Array = [] if m.is_empty() else Stands.trunk_at(m[0], m[1], _foot_y() + 6.72)
		if not a.is_empty(): gear.mount(a[0], a[1], -float(perch.face), a[2]); return
	var y: float = _foot_y() + float(perch.up) + 1.72; var c := _trunk(y); gear.mount(Vector3(c.x, y, c.y), 0.178 if not perch.own else float(perch.r) * 0.86, -float(perch.face))
const Stands := preload("res://scripts/stands.gd")
func _on_platform(l: Vector2) -> Vector2: return _trunk(land.height(perch.tree.x, perch.tree.y) + float(perch.up)) + (l - Scenery.STAND_TREE).rotated(perch.face)
func _eye() -> Vector3:
	var on := _on_platform(lean); var up := Vector3(on.x, _foot_y() + float(perch.up) + float(perch.get("eye", EYE - 5.0)), on.y)
	if mode in ["rig", "hoist"]: return up + Vector3(0, -0.42 * _sag, 0)
	if mode == "stand": return up
	var g := Vector3(feet.x, land.height(feet.x, feet.y) + lerpf(1.64, 1.02, crouch), feet.y)
	if mode == "ground": return g
	if mode == "ride": return bike.eye()
	var k := smoothstep(0.0, 1.0, climb)
	if perch.get("kind") == "tower": var top := _on_platform(Vector2(-1.35, 0)); var sill := Vector3(top.x, up.y, top.y); return g.lerp(sill, smoothstep(0.0, 0.74, climb)) if climb < 0.74 else sill.lerp(up, smoothstep(0.74, 1.0, climb))      # up the back, then in at the door
	return g.lerp(up, k)

func make_noise(db: float, kind: String) -> void:
	for d in herd: d.hear(_eye(), db, kind)

# ------------------------------------------------------------------ controls
func _unhandled_input(e: InputEvent) -> void:
	if not playing:
		if pages.stage != null: pages.spin(e)
		return
	if e.is_action_pressed("ui_cancel") and not chart.visible:
		if not over: _pause() if not paused else _resume()
		return
	if chart.visible:
		if e is InputEventKey and e.pressed and not e.echo: chart.put_away()
		return
	if paused or over: return
	if e is InputEventMouseMotion: turn += e.relative
	elif (e is InputEventMouseButton or e is InputEventKey) and e.pressed and not e.is_echo():
		var w := K.which(e)
		if waiting and w != "wait" and e is InputEventKey: _stop_waiting()
		match w:
			"use":
				if bow.pull > 0.0: _loose()
				else: gear.press()
			"draw": if not gear.has_bow and not gear.busy(): tell(("Your bow is on the hook. %s takes it down." if mode == "stand" else "Your bow is on your back. %s brings it round.") % K.nm("bow"))
			"bow", "grunt", "range", "binos", "powder", "compass", "bleat", "rattle": chore = {}; gear.ask(w)
			"mert": _call("mert", "mert", 71)      # your own voice, so it works even at full draw
			"wait": if _may_speed(): _wait()
			"act": _act()
			"camera": if mode == "ground" and chore.is_empty(): tell(cams.hang(feet, yaw), 6.0)
			"tack": _tack()
			"mock": _mock()
			"stand": _stands()
			"map": if not mode in ["climb", "rig", "hoist"] and (mode != "ride" or absf(bike.speed) < 0.3) and bow.pull <= 0.0: chore = {}; _stop_waiting(); chart.show_map(); motion += 0.3; make_noise(44, "the map")
			"lamp":                      # red first. Again within five seconds for bright; after that it just goes off
				if lamp_mode == 0: _lamp(1); _lamp_at = Time.get_ticks_msec()
				else: _lamp(2 if lamp_mode == 1 and Time.get_ticks_msec() - _lamp_at <= 5000 else 0)
				motion += 0.2; ears.mine("nock", -30, 1.7)
			"":
				if e is InputEventKey and int(cfg.testing) == 1 and e.physical_keycode in [KEY_T, KEY_Y] and _may_speed():
					if e.physical_keycode == KEY_T: _speed({1: 2, 2: 4, 4: 8, 8: 1}.get(speed, 1))
					else: _skip()

## Red light keeps your eyes used to the dark and deer hardly see it, but it doesn't reach far
var lamp_near := OmniLight3D.new()      # what the lamp does to things in your hands, kept soft so your watch is readable
static func _on_layer(n: Node, l: int) -> void:
	if n is VisualInstance3D and not n is Light3D: n.layers = l
	for c in n.get_children(): _on_layer(c, l)
var lamp_mode := 0; var _lamp_at := 0
func _lamp(m: int) -> void:
	lamp_mode = m; lamp.visible = m > 0; var red := m == 1
	lamp.light_color = Color(1.0, 0.055, 0.02) if red else Color(0.92, 0.96, 1.0); lamp.light_energy = 7.0 if red else 15.0; lamp.spot_range = 17.0 if red else 46.0; lamp.spot_angle = 35.0 if red else 36.0; lamp.spot_attenuation = 0.8
	Bow.spark().set_shader_parameter("beam", [Vector3.ZERO, Vector3(5.0, 0.35, 0.15), Vector3(9.0, 8.2, 7.6)][m]); Bow.spark().set_shader_parameter("reach", 40.0 if red else 95.0)
	tacks.paint().set_shader_parameter("beam", [Vector3.ZERO, Vector3(2.6, 0.10, 0.04), Vector3(9.0, 8.3, 7.4)][m]); tacks.paint().set_shader_parameter("reach", 60.0 if red else 140.0)
	lamp_near.visible = m > 0; lamp_near.light_color = lamp.light_color; lamp_near.light_energy = 0.30 if red else 0.22
func _no_fast() -> void: tell("Speeding up time is off for this save. You can turn it on in Settings.", 6.0)
func _may_speed() -> bool:
	if not season.fast: _no_fast()
	return season.fast
## Let time run until you hear something move. It could be anything.
func _wait() -> void:
	if waiting: _stop_waiting(); return
	if mode in ["climb", "rig", "hoist", "ride"] or bow.pull > 0 or gear.busy() or not chore.is_empty(): return
	waiting = true; speed = 12; note("waiting")
func _stop_waiting() -> void:
	if waiting: waiting = false; speed = 1
func _noticed(_n: String, p: Vector3) -> void:
	if not waiting: return
	# once you've decided to sit through a sound, the same one won't stop the clock again until it has been quiet
	if p.distance_to(heard_at) < 9.0 and t - heard_t < 12.0: heard_at = p; heard_t = t; return
	heard_at = p; heard_t = t; _stop_waiting()

## Whatever is within reach: the ladder, an arrow, a deer on the ground. Nothing, while your hands are busy with a job
func _reach() -> Array:
	if not chore.is_empty(): return []
	if mode == "stand": return ["climb", "Climb down" if perch.get("kind") != "ground" else "Go out of the blind"] if not perch.own else ["down", "Lower your bow and climb down"]
	if mode == "rig":
		if rig_t > 0: return []
		if float(perch.up) >= 2.3: return ["set", "Set the stand here"]
		return ["off", "Take the climber off the tree"] if float(perch.up) < 0.5 else []
	if mode == "ride":                  # you can look at a camera without getting off
		if absf(bike.speed) > 0.9: return []
		var c2 = cams.near(feet, 3.0); if c2 != null and not (bike.seen_cam != null and is_same(c2, bike.seen_cam)): return ["cam", "Check the trail camera", c2]
		return ["unride", "Get off the bike"]
	if mode != "ground": return []
	if hurt and hurt.state == Buck.DOWN and Vector2(hurt.pos.x, hurt.pos.z).distance_to(feet) < 2.6: return ["tag", ("Tag %s%s" % ["her" if hurt.doe and not hurt.button else "him", ", antlerless" if _antlerless(hurt) and (hurt.button or not hurt.doe) else ""]) if season.left(_antlerless(hurt)) > 0 else "You have no %s tags left" % ("antlerless" if _antlerless(hurt) else "buck")]
	var cm = cams.near(feet); var st = sets.near(feet)
	if cm != null and (st == null or feet.distance_to(Vector2(cm.x, cm.z)) < feet.distance_to(sets.foot(st))): return ["cam", "Check the trail camera", cm]
	for a in stuck:
		if Vector2(a.p.x, a.p.z).distance_to(feet) < 1.8: return ["arrow", "Look at your arrow", a]
	if bike.near(feet): return ["ride", "Get on the bike"]
	if st != null: return ["climb", {"ladder": "Climb into the stand", "tower": "Climb into the blind", "ground": "Go into the blind"}[st.kind], st]
	if sets.holding != "" and bow.pull <= 0:
		var f = sets.fits(sets.holding, feet, yaw)
		if f is Dictionary: return ["put", "Put the %s %s" % [sets.WORDS[sets.holding], "on this tree" if sets.holding == "ladder" else "up here"], f]
	if packed and bow.pull <= 0:
		var tr = _climbable()
		if tr != null: return ["on", "Put the climber on this tree", tr]
	if land.info.fence and absf(feet.x - fence(feet.y)) < 0.9 and cross.is_empty(): return ["fence", "Climb over the fence"]
	if t > 25 and feet.x > land.info.home[0] and feet.x < land.info.home[2] and feet.y > land.info.home[1] and feet.y < land.info.home[3]: return ["home", "Head home"]
	return []
## A trunk you can get a climber round: not too thin, not too fat, no limbs low down, and right in front of you
func _climbable():
	var best = null; var bd := 1.25
	for q: Vector3 in land.near_trunks(feet, 2.2):
		var d := Vector2(q.x, q.y) - feet
		if d.length() - q.z < bd and absf(angle_difference(yaw, atan2(-d.x, -d.y))) < 0.6 and q.z > 0.10 and q.z < 0.33 and sets.on_tree(Vector2(q.x, q.y)) == null: bd = d.length() - q.z; best = q
	return best
## The trunk you are standing at and looking at, or null
func _tree_ahead(far := 1.1):
	var best = null; var bd := far
	for q: Vector3 in land.near_trunks(feet, 2.4) + ([Vector3(Scenery.STAND_TREE.x, Scenery.STAND_TREE.y, 0.24)] if feet.length() < 6.0 else []):
		var d := Vector2(q.x, q.y) - feet; if d.length() - q.z < bd and absf(angle_difference(yaw, atan2(-d.x, -d.y))) < 0.6: bd = d.length() - q.z; best = q
	return best
## The mesh of the tree that stands here and how it is turned and sized, as [mesh, transform]
func _tree_mesh(q: Vector3) -> Array:
	var at := Vector2(q.x, q.y); if at.distance_to(Scenery.STAND_TREE) < 0.01: return [scenery.meshes["t11_n_w"], Transform3D(Basis(Vector3.UP, 0.7), Vector3(q.x, land.height(q.x, q.y), q.y))]
	var what: Array = land.what_at(q.x, q.y); return [] if what.is_empty() else [scenery.meshes[what[0] + "_n_w"], Transform3D(Basis(Vector3.UP, what[2]).scaled(Vector3.ONE * float(what[1])), Vector3(q.x, land.height(q.x, q.y), q.y))]
## Where the bark is on the side facing you, this high up: [place, which way it faces]
func _bark(q: Vector3, y: float) -> Array:
	var c := Vector2(q.x, q.y); var r := q.z; var m := _tree_mesh(q); var hull := PackedVector2Array()
	if not m.is_empty(): var a: Array = Stands.trunk_at(m[0], m[1], y); if not a.is_empty(): c = Vector2(a[0].x, a[0].z); r = a[1]; hull = a[2]
	var o := (feet - c).normalized()
	for i in hull.size(): var hit = Geometry2D.segment_intersects_segment(Vector2.ZERO, o * 2.0, hull[i], hull[(i + 1) % hull.size()]); if hit != null: r = (hit as Vector2).length()
	return [Vector3(c.x + o.x * r, y, c.y + o.y * r), o]

## A job that takes a while, standing still. Walking off, drawing, or reaching for something else gives it up
var chore := {}
func _chore(words: String, secs: float, then: Callable, move := 0.5, sounds := [], loud := 48.0, every := 1.7) -> void:
	_speed(1); _stop_waiting(); chore = {"words": words, "t": 0.0, "len": secs, "then": then, "move": move, "sounds": sounds, "loud": loud, "every": every, "next": 0.15, "mode": mode}
func _work(mv: Vector2, slow: bool, dt: float) -> float:
	if chore.is_empty(): return 0.0
	chore.age = float(chore.get("age", 0.0)) + dt
	if over or drawing or chart.visible or mode != chore.mode or mv != Vector2.ZERO and chore.age > 0.3: chore = {}; return 0.0
	if gear.busy(): return 0.0
	chore.t += dt * (0.62 if slow else 1.0); chore.next -= dt
	if chore.next <= 0.0 and not chore.sounds.is_empty():
		chore.next = chore.every * rng.randf_range(0.75, 1.25) * (1.5 if slow else 1.0); var s: Array = chore.sounds[rng.randi() % chore.sounds.size()]
		ears.mine(s[0], s[1] - (6.0 if slow else 0.0), rng.randf_range(0.92, 1.08)); make_noise(float(chore.loud) - (8.0 if slow else 0.0), str(chore.words).to_lower())
	var m: float = chore.move * (0.55 if slow else 1.0)
	if chore.t >= chore.len: var f: Callable = chore.then; chore = {}; f.call()
	return m

## Rake the leaves back under a limb and leave it looking like a buck did it
func _mock() -> void:
	if mode != "ground" or bow.pull > 0 or not chore.is_empty(): return
	if mocks.out() >= mocks.MOST: tell("You've got %d of these going already. Give them a few days." % mocks.MOST); return
	var at = mocks.spot(feet, yaw)
	if at is String: tell(at, 5.0); return
	gear.stow(); _chore("Raking the leaves back", 6.0, func(): mocks.make(at, rng); tell("It looks like a buck's work. Come back in a day or two and see if anything has touched it." if season.mocks.size() < 2 else "Done.", 6.0), 0.8, [["rake0", -15], ["rake1", -15], ["rake2", -15]], 60.0, 0.75)

## Get out the next stand you are carrying, or at the foot of one that is up, take it down
func _stands() -> void:
	if mode != "ground" or bow.pull > 0 or not chore.is_empty(): return
	var e = sets.near(feet, 1.8)
	if e == null or sets.holding != "": tell(sets.cycle(), 6.0); return
	gear.stow(); var w: String = sets.WORDS[e.kind]
	_chore("Taking down the %s" % w, {"ladder": 12.0, "tower": 15.0, "ground": 6.0}[e.kind], func(): sets.take(e); perch = _built_stand(); _mount_hook(); tell("You've got the %s with you now. %s gets it out." % [w, K.nm("stand")], 6.0), 0.85, _stand_sounds(e.kind), 56.0 if e.kind == "ground" else 64.0, 1.5)
func _stand_sounds(k: String) -> Array: return [["zip0", -16], ["brushing", -20]] if k == "ground" else [["ratchet0", -15], ["ratchet1", -15], ["rung0", -17], ["rung2", -17], ["climb_attach", -18]]
func _put_up(e: Dictionary) -> void:
	gear.stow(); var w: String = sets.WORDS[e.kind]
	_chore("Putting up the %s" % w, {"ladder": 14.0, "tower": 18.0, "ground": 7.0}[e.kind], func(): sets.put(e); note("put up a %s" % w); tell("The %s is up." % w if e.kind == "ladder" else "The %s is up. Deer get used to it in a few days." % w, 6.0), 0.9, _stand_sounds(e.kind), 56.0 if e.kind == "ground" else 65.0, 1.5)

## Push a reflector tack into the tree in front of you, at eye height, facing you. At one that is already there: pull it out
func _tack() -> void:
	if mode != "ground" or bow.pull > 0 or not chore.is_empty(): return
	var tr = _tree_ahead()
	if tr == null: tell("Stand close to a tree and look at it to push in a reflector tack."); return
	if gear.tool != "" and not gear.busy(): gear.ask(gear.tool)      # it takes a free hand
	var i: int = tacks.on(tr, feet)
	if i >= 0: _chore("Pulling out the tack", 1.0, func(): tacks.pull(i); ears.mine("nock", -24, 1.3); tell("You've got %d tacks left." % (tacks.MOST - tacks.list().size())), 0.3); return
	if tacks.list().size() >= tacks.MOST: tell("You've used all %d of your tacks here. Pull one out first." % tacks.MOST); return
	_chore("Pushing in a tack", 1.3, func():
		var b := _bark(tr, land.height(feet.x, feet.y) + 1.55); tacks.put(b[0], b[1]); ears.mine("nock", -20, 0.9); make_noise(44, "a tack")
		tell("It faces where you're standing. At night it shines back when your headlamp is on it." if tacks.list().size() <= 3 else "%d tacks left." % (tacks.MOST - tacks.list().size()), 5.0), 0.4)
func _drop_climber() -> void:
	for k in pieces: pieces[k].queue_free()
	pieces.clear()
func _show_climber() -> void:
	if pieces.is_empty(): return
	var tr: Vector2 = perch.tree; var g := land.height(tr.x, tr.y)
	for q in [["foot", 0.0], ["seat", 0.62 + 0.40 * _pull_]]:
		var n: Node3D = pieces[q[0]]; var y: float = g + float(perch.up) + q[1]; var c := _trunk(y); n.position = Vector3(c.x, y, c.y); n.rotation = Vector3(0, -float(perch.face), 0)
## Trees lean. Where the middle of the trunk is at this height
func _trunk(y: float) -> Vector2:
	if not perch.own or not perch.has("mesh"): return perch.tree
	var k := snappedf(y, 0.2); if not perch.lean.has(k): perch.lean[k] = (Stands.trunk_at(perch.mesh, perch.xf, y)[0] as Vector3)
	var v: Vector3 = perch.lean[k]; return Vector2(v.x, v.z)
## Inch-worm up the trunk: sit, lift your feet, stand, lift the seat
func _rig(mv: Vector2, slow: bool, dt: float) -> float:
	if mode == "hoist":
		_haul_t -= dt; var pulling := K.held("act") or K.held("use") or test.has("walk")
		if pulling and haul < 1.0:
			haul = minf(1.0, haul + dt * (0.55 if slow else 1.15) / maxf(2.5, float(perch.up)))
			if _haul_t <= 0: _haul_t = 1.25 if slow else 0.85; ears.mine("rope%d" % (rng.randi() % 3), -26 if slow else -20); make_noise(42 if slow else 50, "pulling up the bow")
			if haul >= 1.0: mode = "stand"; _mount_hook(); ears.mine("nock", -14, 0.62); tell("Your bow is on the hook. %s takes it down." % K.nm("bow")); note("in a climber at %.0f ft, %.0f %.0f" % [float(perch.up) / 0.3048, perch.tree.x, perch.tree.y])
		return 0.35 if pulling else 0.0
	if gear.busy(): return 0.2         # hands empty first
	if rig_t > 0:                      # getting it round the trunk, or off it
		rig_t -= dt; return 0.4
	if _pull_ > 0.0 or mv.y != 0.0:
		var was := _pull_
		if _pull_ <= 0.0: _step_dir = signf(mv.y); if _step_dir > 0 and float(perch.up) >= 8.6 or _step_dir < 0 and float(perch.up) <= 0.36: return 0.0
		_pull_ += dt / (2.5 if slow else 1.55); _sag = sin(clampf(_pull_, 0, 1) * PI)
		if was < 0.42 and _pull_ >= 0.42: ears.mine("climb_bite%d" % (rng.randi() % 4), -27 if slow else -19, rng.randf_range(0.94, 1.06)); make_noise(52 if slow else 61, "the climber biting")
		if _pull_ > 0.42: perch.up = clampf(float(perch.up) + _step_dir * 0.36 * dt / (2.5 if slow else 1.55) / 0.58, 0.32, 8.7)
		if _pull_ >= 1.0: _pull_ = 0.0; _sag = 0.0
		_show_climber(); return 0.7 if not slow else 0.4
	return 0.0
var _step_dir := 1.0; var _rode := false
func _act() -> void:
	var r := _reach()
	if r.is_empty() and mode == "ground" and sets.holding != "" and bow.pull <= 0 and chore.is_empty():
		var why = sets.fits(sets.holding, feet, yaw); if why is String: tell(why, 4.0)
	if r.is_empty() or bow.pull > 0: return
	match r[0]:
		"put": _put_up(r[2])
		"on":
			var q: Vector3 = r[2]; var away := feet - Vector2(q.x, q.y); perch = {"tree": Vector2(q.x, q.y), "r": q.z, "up": 0.34, "face": away.angle(), "own": true}; var what: Array = land.what_at(q.x, q.y)
			if not what.is_empty(): perch["mesh"] = scenery.meshes[what[0] + "_n_w"]; perch["lean"] = {}; perch["xf"] = Transform3D(Basis(Vector3.UP, what[2]).scaled(Vector3.ONE * float(what[1])), Vector3(q.x, land.height(q.x, q.y), q.y))
			mode = "rig"; rig_t = 3.2; lean = Vector2(-0.12, 0); yaw = atan2(-away.x, -away.y); _pull_ = 0.0; _sag = 0.0; haul = 0.0
			gear.stow()
			_drop_climber(); pieces = (load("res://scripts/stands.gd") as GDScript).climber(q.z); for k in pieces: add_child(pieces[k])
			_show_climber(); packed = false; _speed(1); ears.mine("climb_attach", -16); make_noise(56, "putting the climber on"); tell("%s climbs, %s comes down. %s goes slower and quieter. %s sets the stand when you're high enough." % [K.nm("fwd"), K.nm("back"), K.nm("quiet"), K.nm("act")], 9.0)
		"set": mode = "hoist"; haul = 0.0; _pull_ = 0.0; _sag = 0.0; _show_climber(); ears.mine("climb_set", -17); make_noise(52, "setting the stand"); tell("Hold %s to pull your bow up on its rope." % K.nm("act"), 6.0)
		"down":
			gear.stow()
			mode = "rig"; rig_t = 2.6; ears.mine("rope1", -20); make_noise(48, "lowering the bow"); lean = Vector2(-0.12, 0); tell("S climbs down.", 4.0)
		"off": ears.mine("climb_attach", -17); make_noise(55, "taking the climber off"); feet = _on_platform(Vector2(0.35, 0)); mode = "ground"; packed = true; perch = _built_stand(); _drop_climber(); _mount_hook()
		"climb":
			chore = {}; if mode == "ground": perch = sets.perch(r[2]); _mount_hook(); lean = Vector2.ZERO
			if perch.get("kind") != "ground": gear.stow()      # you can carry a bow in at the door of a ground blind
			else: ears.mine("zip0", -15); make_noise(50, "the zip")
			climb_dir = -1 if mode == "stand" else 1; climb = 1.0 if mode == "stand" else 0.0
			feet = perch.get("foot", LADDER); mode = "climb"; sets.door(perch.get("e"), true); _speed(1)
		"arrow":
			var a: Dictionary = r[2]; tell(a.get("sign", "Clean. Not a drop of blood or a hair on it."), 6.0); a.node.queue_free(); stuck.erase(a); arrows_left += 1
			if not bow.nocked and renock <= 0: renock = 3.6
		"tag":
			if season.left(_antlerless(hurt)) <= 0: no_tag = true; note("no tag for %s" % hurt.who)
			else:
				hurt.tagged = true; var yds := roundi(hurt.hit_yd)
				if hurt.doe: season.tagged_doe(yds, hurt.hit.kind, hurt.button, hurt.kin.merged({"young": hurt.young}))
				elif hurt.info != null: season.tagged(hurt.info, yds, hurt.hit.kind)
			over = true
		"cam": bike.seen_cam = r[2]; bike.speed = 0.0; _look_photos(r[2], 0)
		"ride": gear.stow(); _chore("Getting on the bike", 1.2, func(): mode = "ride"; bike.get_on(); ears.mine("bike_stand", -15); tell("%s goes, %s stops. It goes where you look. %s is quicker." % [K.nm("fwd"), K.nm("back"), K.nm("fast")] if not _rode else "", 7.0); _rode = true, 0.5)
		"unride": bike.still = maxf(bike.still, bike.GRACE); bike.ran = 0.0; _chore("Getting off the bike", 1.3, func(): bike.get_off(); mode = "ground"; ears.mine("bike_stand", -13); make_noise(48, "the kickstand"), 0.5)
		"fence": var sd := signf(fence(feet.y) - feet.x); cross = {"a": feet, "b": Vector2(fence(feet.y) + 0.7 * sd, feet.y), "t": 0.0}; ears.mine("creak1", -16, 0.8); make_noise(57, "the fence")
		"home": over = true

func _speed(n: int) -> void:
	if n == speed and not skip or n > 1 and not chore.is_empty(): return
	speed = n; skip = false; note("testing speed %dx" % n)
func _skip() -> void:
	if skip: _speed(1); return
	if not chore.is_empty(): return
	if herd.all(func(d): return d.state >= Buck.FLEE): tell("They're gone. T still speeds up the clock."); return
	if _near_deer(): tell("There's a deer within %d yards already." % SKIP_YD); return
	skip = true; speed = 16; note("testing skip")
const SKIP_YD := 80
func _near_deer() -> bool: return herd.any(func(d): return d.state < Buck.FLEE and d.to_hunter() < SKIP_YD * Land.YD)

var _mert_was := 0
func _call(snd: String, kind: String, db: float) -> void:
	if call_cd > 0: return
	_speed(1); call_cd = 1.4
	if snd == "mert":                     # recorded for this game, never the same one twice running
		_mert_was = (_mert_was + rng.randi_range(1, 5)) % 6; ears.mine("mert%d" % _mert_was, -5.0, rng.randf_range(0.98, 1.03))
	elif snd in ["bleat", "rattle"]: _mert_was = (_mert_was + rng.randi_range(1, 2)) % 3; ears.mine(snd + str(_mert_was), -9.0 if snd == "bleat" else -6.0, rng.randf_range(0.97, 1.04))
	else: ears.mine(snd, -7.0, rng.randf_range(0.96, 1.05))
	make_noise(db, kind)
	if kind in ["grunt", "bleat"] and drawing == false: motion += 0.25

func _puff() -> void:
	if puff_cd > 0: return
	puff_cd = 1.2; motion += 0.3
	var o := _eye() + _fwd() * 0.75 + Vector3(0, -0.12, 0)
	for i in 22: _wisp(o, rng.randf_range(0.02, 0.05), _fwd() * 0.6, 0.6, 13.0, 0.035)
func _wisp(o: Vector3, size: float, v: Vector3, alpha: float, life: float, spread: float) -> void:
	var n := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * size; n.mesh = q
	var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.95, 0.95, 0.92, alpha); m.albedo_texture = _soft(); m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; m.roughness = 1
	n.material_override = m; n.cast_shadow = 0; add_child(n); n.position = o + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * spread
	puffs.append({"n": n, "a": 0.0, "v": v + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.12, "al": alpha, "life": life})
var _soft_t: GradientTexture2D
func _soft() -> Texture2D:
	if _soft_t == null:
		_soft_t = GradientTexture2D.new(); _soft_t.fill = GradientTexture2D.FILL_RADIAL; _soft_t.fill_from = Vector2(.5, .5); _soft_t.fill_to = Vector2(1, .5); _soft_t.width = 64; _soft_t.height = 64
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); _soft_t.gradient = g
	return _soft_t

func _fwd() -> Vector3: return Vector3(-sin(yaw) * cos(pit), sin(pit), -cos(yaw) * cos(pit))

func _loose() -> void:
	if bow.pull < 0.985 or not bow.nocked: return
	# the arrow goes where the bow points. Pins off-centre in the peep mean your eye is off line, which adds to the error
	var b := cam.global_transform.basis; var e := off * deg_to_rad(1.5); var dir := (-b.z).rotated(b.x, bow.launch + e.y).rotated(b.y, -e.x).normalized()
	var a := {"p": cam.global_position - b.y * Bow.NOCK_BELOW_EYE - b.z * 0.4, "v": dir * Bow.V0, "node": Bow.make_arrow(2.5 * clampf(light, 0.1, 1.0)), "age": 0.0, "from": cam.global_position}
	add_child(a.node); flying.append(a); bow.nocked = false; bow.pull = 0; drawing = false; hold = 0; arrows_left -= 1; renock = 3.6
	motion += 0.5; ears.mine("shot", -5.0)
	var near: Buck = buck; fever = minf(1.0, fever + 0.15)
	for d in herd:
		d.ear_t = d.pos.distance_to(_eye()) / 343.0 + 0.0001
		if d.state < Buck.FLEE and (near.state >= Buck.FLEE or _aim_angle(d) < _aim_angle(near)): near = d
	shots.append({"yd": near.to_hunter() / Land.YD, "hit": {}})
	note("SHOT  at %s, %.0f yd, %s, mood %s, sight %.1f deg off, fever %.2f, chill %.2f" % [near.who, shots[-1].yd, Buck.NAMES[near.state], near.mood(), off.length(), fever, chill])
	for s in squirrels: s.scare()

func _aim_angle(d: Buck) -> float: return (-cam.global_transform.basis.z).angle_to(d.body.heart() - cam.global_position)

func _range() -> float:
	var o := cam.global_position; var f := -cam.global_transform.basis.z; var s := 1.0
	var tr := land.trunk_hit(o + f * 1.2, o + f * 180); var lim: float = (180.0 - 1.2) * tr.t + 1.2 if tr.has("t") else 180.0
	var wall = sets.stops(o, o + f * lim); if wall != null: lim = o.distance_to(wall)
	while s < lim:
		var p := o + f * s
		var on := false
		for d in herd:
			var f2 := Vector3(-sin(d.yaw), 0, -cos(d.yaw)); var m := d.pos + Vector3(0, .8, 0)
			if Geometry3D.get_closest_point_to_segment(p, m - f2 * .5, m + f2 * .4).distance_to(p) < .24: on = true
		if on: break
		if p.y < land.height(p.x, p.z): break
		s += 0.15
	return s * Vector2(f.x, f.z).length() / Land.YD if s < 179 else 0.0

# ------------------------------------------------------------------ every frame
func _process(dt: float) -> void:
	var real := dt; dt = minf(dt, 0.05)
	if not playing or paused: ears.bike(0.0, 0.0, real)          # nobody is riding while you're reading a menu
	if not playing:
		if pages.stage != null: pages.show_stage(dt); _shader_wind(1.2, Vector2(1, 0.2)); ears.wind(1.0, dt, 6.0); return
		if panel and not test.has("shot") and not cams.busy:          # a camera picture being taken needs the woods round the camera, not round this view
			var a := Time.get_ticks_msec() * 0.00002; cam.position = Vector3(3, land.height(0, 0) + 7.4, 3); cam.rotation = Vector3(-0.10, -PI / 2 + 0.35 * sin(a * 6.0) - 0.15, 0); cam.fov = 60; scenery.follow(cam.position)
			_shader_wind(1.2, Vector2(1, 0.2)); ears.wind(1.0, dt, 6.0)
		return
	if paused: return
	hint_t -= dt; call_cd -= dt; puff_cd -= dt
	var dusk := _dusk(); var _p0 := Time.get_ticks_usec()
	if roof_of != land.id: roof_of = land.id; roof = Land.picture("res://tex/canopy_%s.png" % land.id)
	Bow.shade(lerpf(1.0, 0.76, land._px(roof, feet.x, feet.y).r))
	_hands(dt)
	# normally one step a frame; when time is sped up, several, so the deer behave exactly as they would in real time
	var left := dt * speed; var fast := speed > 1
	while left > 0.0001:
		var h := minf(left, dt if not fast else 0.034); left -= h; t += h
		dusk = _dusk(); air.dusk = minf(dusk, 1.0)
		var hid: float = sets.hides(perch) if mode == "stand" else 0.0; air.strength = (1.9 if mode == "ground" or perch.get("kind") == "ground" else 1.0) * (0.7 if hid > 0.0 else 1.0) * (0.25 if bike.rolling() and mode == "ride" else 1.0); air.step(h, _eye() + Vector3(0, -0.4, 0))
		for d in herd: d.light = light; d.lamp = [0.0, 0.09, 1.0][lamp_mode] * (1.0 - 0.5 * hid); d.upright = 1.0 if mode == "ride" else 0.0 if mode != "ground" else lerpf(1.0, 0.45, crouch); d.rider = mode == "ride" and bike.rolling(); d.step(h, 0.0 if fast else maxf(motion, 0.30 * stir) * (1.0 - 0.35 * crouch) * (1.0 - hid))
		_flock(h); cams.watch(h); _day_goes_on(h)
		for s in squirrels: s.step(h, dusk)
		_arrows(h); _air_puffs(h); _birds(h, dusk); _body_heat(h)
		if fast and (speed == 1 or herd.any(func(d): return d.state in [Buck.HIT, Buck.DOWN] and not d.tagged) and not waiting or (skip and (_near_deer() or herd.any(func(d): return d.state == Buck.ALERT and d.to_hunter() < 100)))):
			_speed(1); break
	if waiting and speed == 1: waiting = false
	if test.has("prof"): _pt += Time.get_ticks_usec() - _p0; _pn += 1; if _pn % 3000 == 0: printerr("PROF us/frame ", _pt / _pn, " deer ", herd.size(), " t ", int(t))
	light = scenery.time_of_day(minf(dusk, 1.5), am, _across()); (view_edge.material as ShaderMaterial).set_shader_parameter("dark", scenery.dim); ears.night = smoothstep(0.95, 1.12, dusk); ears.dawn = (smoothstep(1.12, 0.95, dusk) * smoothstep(0.25, 0.75, dusk)) if am else 0.0
	for d in herd: d.body.dress(d.body.visible and cam.global_position.distance_to(d.pos) * cam.fov / 60.0 < 16.0, _hairy())
	_nerves(dt); _breath(dt); scenery.follow(cam.global_position); sign_.clear_leaves(cam.global_position, scenery.carpet_mats)
	_shader_wind(air.now(), air.dir()); ears.wind(air.now(), dt); ears.bike(bike.speed if mode == "ride" else 0.0, 1.0 if K.held("fwd") else 0.25, dt)
	_ending(dt, dusk)
	_keep_up(real)
	_fps_n += 1; _fps_t += real; _fps_worst = maxf(_fps_worst, real)
	if _fps_t > 45.0 and speed == 1: note("smoothness: %.0f frames a second on average, slowest frame %.0f ms, card %.1f ms, processor %.1f ms, graphics %s%s" % [_fps_n / _fps_t, _fps_worst * 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, ["low", "medium", "high"][int(cfg.quality)], "" if scenery.ease_ == 0 else ", eased %d" % scenery.ease_]); _fps_n = 0; _fps_t = 0.0; _fps_worst = 0.0
	if test.has("play"): _bot()
var _fps_n := 0; var _fps_t := 0.0; var _fps_worst := 0.0

var _pt := 0; var _pn := 0
## 0 in broad light, 1 when it is too dark to shoot, 1.4 deep in the night
## Below about 48 frames a second for a few seconds running, ease the picture off a little and remember it
var _slow_t := 0.0; var _slow_n := 0; var _gpu := 0.0; var _gpu_n := 0; var _easy := 0; var _best_ease := 0
func _keep_up(real: float) -> void:
	if int(cfg.smooth) == 0 or speed > 1 or not test.is_empty() and not test.has("ease"): return
	if real > 0.25 or t < 10.0: return                         # a hitch, or still laying out the woods: not a slow picture
	_slow_t += real; _slow_n += 1; _gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()); _gpu_n += 1
	if _slow_t < 5.0: return
	var fps := _slow_n / _slow_t; _slow_t = 0.0; _slow_n = 0
	var gpu := _gpu / maxi(_gpu_n, 1); _gpu = 0.0; _gpu_n = 0
	if scenery.ease_ > 0 and gpu > 0.0 and (fps >= 58.0 and gpu < 9.5 and scenery.ease_ > _best_ease or fps >= 72.0 and gpu < 8.5):          # plenty of room again, so give some back
		_easy += 1
		if _easy >= 3: _easy = 0; scenery.ease_off(scenery.ease_ - 1); cfg.ease = scenery.ease_; _save(); note("  picture back up to step %d, card busy %.1f ms" % [scenery.ease_, gpu])
		return
	_easy = 0
	if fps < 48.0: _best_ease = mini(scenery.ease_ + 1, 5)          # this step was too much today: don't climb back to it
	if fps < 48.0 and scenery.ease_ < 5: scenery.ease_off(scenery.ease_ + 1); cfg.ease = scenery.ease_; _save(); note("  picture eased to step %d at %.0f frames a second" % [scenery.ease_, fps])
var roof: Image; var roof_of := ""
func _dusk() -> float: return dusk_at(minute())
static func dusk_at(at: float) -> float:
	var m := fposmod(at, 1440.0)
	if m < LIGHT: return 1.0 + (LIGHT - m) / 60.0 * 0.4
	return clampf(1.0 - (m - LIGHT) / 105.0, 0.0, 1.0) if m < 720.0 else maxf(0.0, (m - LOWER) / 105.0)
## How far the sun has gone across the middle of the day, from the end of the morning (0) to the start of evening (1)
func _across() -> float: return clampf((fposmod(minute(), 1440.0) - FULL) / (LOWER - FULL), 0.0, 1.0)
## The time of day in minutes past midnight. The clock runs just under six times faster than yours
func minute() -> float: return go_at + (t + clock_shift) * 105.0 / SIT
var _slow_clock := 0.0; var _dark_told := false
func _day_goes_on(dt: float) -> void:
	_slow_clock -= dt; if _slow_clock > 0: return
	_slow_clock = 2.0; var m := fposmod(minute(), 1440.0); am = m < 720.0; temp = _warmth()
	for s in squirrels: s.am = am
	if not _rose and m >= 600.0 and m < LOWER: _midday()
	elif _rose and m < DARK: _up_again()       # still on his feet at mid-morning, bedded since
	_chase_t -= 2.0
	if _chase_t <= 0.0: _chase_t = _next_chase(); if _dusk() < 1.2 and hurt == null and _chase_ok(): _start_chase()
	if not _dark_told and not am and _dusk() >= 1.0 and hurt == null and test.is_empty(): _dark_told = true; tell("It's too dark to shoot. Walk back out the way you came, or press Esc to head home.", 9.0)

## A spooked deer spooks the ones around it
var _alarm_t := 0.0
func _flock(dt: float) -> void:
	_alarm_t -= dt
	if _alarm_t > 0: return
	_alarm_t = 0.25
	for a in herd:
		if a.state != Buck.FLEE or a.run_left < 130: continue
		for b in herd:
			if b == a or b.state >= Buck.FLEE or b.state == Buck.BED: continue
			var d := a.pos.distance_to(b.pos)
			if d < 60 and not b.nudged.has(a): b.nudged[a] = true; b.startle(a.pos, 0.62 if d < 25 else 0.38, a.who + " running off")

## Cold builds slowly. Sweat from hurrying in makes it bite sooner.
func _body_heat(dt: float) -> void:
	var c := int(cfg.clothes); var ins: float = [0.12, 0.62, 0.86][c]
	var bite := clampf((56.0 - temp) / 30.0, 0, 1.2) * (1.0 + 0.10 * air.now()) * (1.0 - ins) * (1.0 + 1.6 * sweat) * (1.0 + 0.5 * rain) * 1.9
	if warm_walk > 0.05: chill = maxf(0, chill - warm_walk * dt / 60.0); sweat = minf(1.0, sweat + maxf(0, warm_walk - 0.55) * [0.4, 0.9, 1.6][c] * clampf((temp - 10) / 30.0, 0.2, 1.3) * dt / 90.0)
	else: var worst := minf(1.0, bite * 1.35); chill = minf(worst, chill + bite * dt / SIT) if chill < worst else move_toward(chill, worst, 0.6 * dt / SIT); sweat = maxf(0, sweat - dt / 900.0)
	if told_cold == 0 and chill > 0.38: told_cold = 1; tell("Your fingers are getting stiff. Walking warms you up.", 6.0)
	elif told_cold == 1 and chill > 0.70: told_cold = 2; tell("You're shivering. Drawing and holding steady will be hard.", 6.0)

## Picking a deer out of the woods takes a moment: he has to be in front of you, not hidden, and big enough to notice.
## Nothing on your side of the glass may react to a deer before this says so, or it would give him away.
func _pick_out(d: Buck, dt: float) -> bool:
	var eye := _eye(); var r := d.to_hunter(); var a := _aim_angle(d); var clear := 0.0
	if d.body.visible and a < deg_to_rad(cam.fov) * 0.75:
		for p: Vector3 in [d.body.heart(), d.body.eyes(), d.pos + Vector3(sin(d.yaw) * 0.5, 0.9, cos(d.yaw) * 0.5)]: clear += maxf(0, 1.0 - land.cover(eye, p) * 1.9) / 3.0
	# The heart must not find the deer for you. It waits until you plainly have: your eyes stop on him and stay with him.
	# Sweeping past him counts for nothing, a deer standing still takes a good long look, and one far off or in poor light longer still
	var yd := r / Land.YD; var close := glass > 0.5 or ranging > 0.5 or bow.pull > 0.4; var width := deg_to_rad(3.0 if close else clampf(9.0 - yd * 0.05, 4.5, 8.5)); var held := clear > 0.5 and a < width and _view_turn < deg_to_rad(9.0) + (d.speed / maxf(r, 2.0)) * 1.6
	if held: d.spot = minf(1.0, d.spot + dt / (clampf(yd / 30.0, 0.6, 2.6) / maxf(light, 0.25) * (0.5 if close else (1.8 if d.speed > 0.2 else 4.5)) + d.spot_lag))
	elif d.spot < 1.0: d.spot = maxf(0.0, d.spot - dt * 0.25)
	if clear > 0.40 and a < deg_to_rad(cam.fov) * 0.45: d.spot_t = 0.0; d.spot_yd = yd
	else: d.spot_t += dt; if d.spot_t > 25.0: d.spot = minf(d.spot, 0.5); if d.spot_t > 60.0: d.spot = 0.0
	if d.spot >= 1.0: d.known = true; if d.spot_t < 1.0: d.known_min = minute()
	return d.spot >= 1.0
var _view_turn := 0.0; var _view_was := Vector2.ZERO          # how fast you are looking around, in radians a second

## Buck fever: the heart goes, the pin jumps. Sitting still and breathing settles it, and so does having done this before.
func _nerves(dt: float) -> void:
	var want := 0.0; var now_ := Vector2(yaw, pit); _view_turn = lerpf(_view_turn, Vector2(angle_difference(_view_was.x, now_.x), now_.y - _view_was.y).length() / maxf(dt, 0.001), 1.0 - exp(-dt * 6.0)); _view_was = now_
	for d in herd:
		if not _pick_out(d, dt) or d.state >= Buck.FLEE or d.state == Buck.BED: continue
		var r: float = d.spot_yd; if r > 85: continue          # where you last saw him, not where he has got to since: your heart can't see through brush
		var worth: float = 0.25 if d.doe else (0.45 + 0.55 * season.score(d.info) if d.info != null else 0.7)
		var seen := d.spot_t < 1.0
		if seen: since_seen = 0.0
		want = maxf(want, worth * clampf((92.0 - r) / 55.0, 0, 1) * (1.0 if seen else 0.6 * exp(-d.spot_t / 7.0)))
	since_seen += dt; still = still + dt if motion < 0.12 else 0.0
	want *= 1.0 - 0.55 * season.exp_
	if still > 5.0: want *= lerpf(1.0, 0.5, clampf((still - 5.0) / 12.0, 0, 1))
	fever = move_toward(fever, want, dt * (0.16 if want > fever else 0.05))
	beat_t -= dt
	if beat_t <= 0:
		beat_t = 60.0 / (66.0 + 86.0 * fever)
		if fever > 0.16 and speed == 1:
			ears.mine("heart", lerpf(-27.0, -9.0, clampf(fever, 0, 1)), 1.0 + 0.12 * fever)
			if bow.pull > 0.9: off += Vector2(rng.randfn(0, 1), absf(rng.randfn(0, 1)) + 0.3) * 0.17 * fever

func _breath(dt: float) -> void:
	breath_t -= dt
	if breath_t > 0 or speed > 1: return
	breath_t = lerpf(4.2, 1.9, maxf(fever, warm_walk)) * rng.randf_range(0.9, 1.1)
	if temp > 36: return                  # only a faint fog on a cold day, gone before it could show you the wind. That is what the powder is for
	for i in 2: _wisp(cam.global_position + _fwd() * 0.34 + Vector3(0, -0.15, 0), rng.randf_range(0.03, 0.05), _fwd() * rng.randf_range(0.5, 0.8), 0.035 * clampf((40 - temp) / 16.0, 0.3, 1), 0.7, 0.02)

var _told_deep := 0.0
var _auto_mv := Vector2.ZERO
var cross := {}                  # part way over the fence
func fence(z: float) -> float: return 128.0 + 1.5 * sin(z * 0.03)
## On foot. Every step makes a sound and leaves a little scent on the ground. Returns how hard you're moving, 0 to 1.
var _told_line := 0.0
func _walk(mv: Vector2, slow: bool, dt: float) -> float:
	if not cross.is_empty():
		cross.t += dt / 1.6; feet = (cross.a as Vector2).lerp(cross.b, smoothstep(0.0, 1.0, cross.t))
		if cross.t >= 1.0: cross = {}
		return 0.7
	if mv == Vector2.ZERO or bow.pull > 0.5: return 0.0
	var fast := not slow and mv.y >= 0.0 and K.held("fast") or test.has("fast")
	var pace := (0.42 if slow else (2.3 if fast else 1.4)) * (0.75 if mv.y < 0 else 1.0); mv = mv.normalized()
	var d := (Vector2(-sin(yaw), -cos(yaw)) * mv.y + Vector2(cos(yaw), -sin(yaw)) * mv.x) * pace * dt
	var slope := land.slope(feet.x, feet.y).dot(d.normalized()); d *= clampf(1.0 - slope * 0.9, 0.5, 1.1)
	var fl := land.floor_kind(feet.x, feet.y); var br := maxf(land.briars(feet.x, feet.y), land.tight(feet.x, feet.y)); var deep := land.depth(feet.x, feet.y)
	d *= lerpf(1.0, 0.34, br) * lerpf(1.0, 0.40, clampf(deep / 0.5, 0, 1)) * (0.94 if packed else 1.0)
	var side := signf(feet.x - fence(feet.y)); var was := feet; feet = (feet + d).clamp(-Vector2(land.walk, land.walk), Vector2(land.walk, land.walk))
	if maxf(absf(feet.x), absf(feet.y)) >= land.walk - 0.01 and _told_line <= 0.0: _told_line = 45.0; tell("That's the property line. It's posted.")
	_told_line -= dt
	if land.info.fence and (feet.x - fence(feet.y)) * side < 0.35: feet.x = fence(feet.y) + 0.35 * side
	if land.depth(feet.x, feet.y) > 0.62 and land.depth(feet.x, feet.y) > deep:
		feet = was; if _told_deep <= 0: _told_deep = 20.0; tell("Too deep here. Find another way round.")
	_told_deep -= dt; _snag -= dt; _clink -= d.length()
	if br > 0.35 and _snag <= 0: _snag = rng.randf_range(0.7, 1.1) * (1.6 if slow else 1.0); ears.play_dir("brushing", rng.randf_range(-45, 45), -20, (-21.0 if slow else -13.0)); make_noise((56.0 if slow else (71.0 if fast else 67.0)) + 3.0 * br, "pushing through brush")
	if packed and _clink <= 0: _clink = rng.randf_range(3.0, 7.0); ears.mine("clink%d" % (rng.randi() % 3), -30 if slow else -23)
	for tr: Vector3 in land.in_the_way(feet, 1.0) + [Vector3(Scenery.STAND_TREE.x, Scenery.STAND_TREE.y, 0.26)]:
		var q := feet - Vector2(tr.x, tr.y)
		if q.length() < tr.z + 0.30: feet = Vector2(tr.x, tr.y) + q.normalized() * (tr.z + 0.30)
	stride += d.length()
	if stride > (0.46 if slow else (0.92 if fast else 0.74)):
		stride = 0; foot = -foot; prints[Vector2i(floori(feet.x / 1.5), floori(feet.y / 1.5))] = t
		var o := land.openness(feet.x, feet.y); var brushy := land.thickness(feet.x, feet.y) > 0.93 and o < 0.3
		var soft := -11.0 if slow else (5.0 if fast else 0.0); var kind: String = {"water": "bootwater", "sand": "bootsand", "needle": "bootneedle", "grass": "bootgrass"}.get(fl, "bootwet" if wet else "boot"); var heavy: float = [0.0, 1.0, 3.0][int(cfg.clothes)] + (2.5 if packed else 0.0)
		ears.play_dir(kind, 25.0 * foot, -40, -15.0 + soft + rng.randf_range(-2, 2) - (5.0 if o > 0.5 else 0.0))
		make_noise(({"water": 64.0, "sand": 50.0, "needle": 54.0 if not wet else 47.0, "grass": 46.0}.get(fl, 50.0 if wet else 63.0) as float) + soft * 1.15 + heavy + rng.randf_range(-3, 3), "footsteps")
		if brushy and rng.randf() < (0.12 if slow else (0.6 if fast else 0.4)): ears.play_dir("twig", 25.0 * foot, -20, -13 + soft * 0.5); make_noise(62 + soft * 0.6, "a snapped twig")
	return pace / 1.4

var _wv := Vector2(1.0, 0.2); var _roll := Vector2.ZERO
func _shader_wind(s: float, d: Vector2) -> void:
	if test.has("blow"): s = float(test.blow)
	var dt := minf(get_process_delta_time(), 0.1); _wv = _wv.lerp(d * s, 1.0 - exp(-dt * 1.6)); _roll += _wv * dt * 1.5
	RenderingServer.global_shader_parameter_set("wind_vec", Vector4(_wv.x, _roll.x, _wv.y, _roll.y))

func hid_in() -> bool: return sets.is_blind(str(perch.get("kind", "")))
func _hands(dt: float) -> void:
	var slow := K.held("quiet")
	var k: float = _sens() * (0.3 if slow else 1.0)
	var dy := -turn.x * k; var dp := -turn.y * k; turn = Vector2.ZERO
	yaw += dy; pit = clampf(pit + dp * (-1.0 if int(cfg.invert) == 1 else 1.0), -1.35, 0.9)
	var rate := rad_to_deg(Vector2(dy, dp).length()) / maxf(dt, 0.001); turn_rate = lerpf(turn_rate, rate, 1.0 - exp(-dt * 10))
	if waiting and (rate > 25.0 or K.held("draw")): _stop_waiting()
	var mv := Vector2.ZERO
	if not over and not chart.visible:
		if K.held("left"): mv.x -= 1
		if K.held("right"): mv.x += 1
		if K.held("fwd"): mv.y += 1
		if K.held("back"): mv.y -= 1
	if test.has("walk"): mv = _auto_mv
	if mv != Vector2.ZERO and waiting: _stop_waiting()
	var step := Vector2.ZERO; var going := 0.0
	if mode == "stand":                      # small steps on the platform, to see round the trunk
		if mv != Vector2.ZERO:
			mv = mv.normalized() * (0.16 if slow else 0.5) * dt
			step = (Vector2(-sin(yaw), -cos(yaw)) * mv.y + Vector2(cos(yaw), -sin(yaw)) * mv.x).rotated(-float(perch.face))
			var q := Vector2(clampf(lean.x + step.x, -0.42, 0.34), clampf(lean.y + step.y, -0.52, 0.52)) if not perch.own else Vector2(clampf(lean.x + step.x, -0.42, 0.02), clampf(lean.y + step.y, -0.24, 0.24))
			if hid_in(): q = Vector2(clampf(lean.x + step.x, -0.22, 0.20), clampf(lean.y + step.y, -0.20, 0.20))
			var tr := q - Scenery.STAND_TREE
			if tr.length() < 0.40: q = Scenery.STAND_TREE + tr.normalized() * 0.40
			step = q - lean; lean = q
	elif mode == "ground": going = _walk(mv, slow, dt)
	elif mode == "ride":
		if speed > 1 and mv != Vector2.ZERO: _speed(1)
		going = bike.ride(mv, slow, K.held("fast") or test.has("fast"), dt)
	elif mode in ["rig", "hoist"]: going = _rig(mv, slow, dt)
	elif not gear.busy():                    # nobody climbs a ladder with a grunt tube in his hand
		climb = clampf(climb + climb_dir * dt / float(perch.get("secs", 6.0)), 0, 1); going = 0.5; stride += dt
		if stride > 0.62 and perch.get("kind") != "ground": stride = 0; ears.mine("rung%d" % rng.randi_range(0, 3), -19, rng.randf_range(0.8, 1.1)); make_noise(51, "climbing")
		if climb >= 1.0:
			mode = "stand"; sets.door(null, false)
			if not gear.has_bow: tell("Your bow is on the hook. %s takes it down." % K.nm("bow"))
		elif climb <= 0.0: mode = "ground"; sets.door(null, false)
	crouch = move_toward(crouch, 1.0 if mode == "ground" and slow else 0.0, dt * 2.0)          # Shift gets you low, slow and quiet all at once
	warm_walk = lerpf(warm_walk, going, 1.0 - exp(-dt * 0.5))
	var want := turn_rate / 75.0 + step.length() / maxf(dt, 0.001) * 1.5 + going * 0.95
	# hands
	want += gear.step(dt, slow, K.held("use") and not over and not chart.visible) + _work(mv, slow, dt)
	bow.low = 1.0 - gear.shown.bow
	var rmb := K.held("draw") and not over and not chart.visible
	if renock > 0 and gear.ready_to_draw():
		renock -= dt; want += 0.35
		if renock <= 0:
			if arrows_left > 0: bow.nocked = true; ears.mine("nock", -14); make_noise(40, "nock")
			else: tell("Quiver's empty.")
	if rmb and gear.has_bow and gear.tool != "" and not gear.busy() and gear.blow_t <= 0: gear.ask(gear.tool)      # free the hand first
	var most := 24.0 - 15.0 * chill                 # cold muscles give out sooner
	if rmb and mode in ["stand", "ground"] and bow.nocked and gear.ready_to_draw() and hold < most and not (_spent and hold > 0):
		if not drawing:
			if _dusk() >= 1.0 and not _told_dark: _told_dark = true; tell("It's past shooting light." if not am else "It's not shooting light yet.")
			drawing = true; _speed(1); ears.mine("draw", -17, 0.8); make_noise(51, "draw")
		if bow.pull < 1:
			want += 0.75; bow.pull = move_toward(bow.pull, 1.0, dt / (DRAW_TIME * (1.0 + 0.7 * smoothstep(0.35, 1.0, chill))))
			if bow.pull >= 1: off = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.1, -0.3))      # settle in and find the peep
		else: hold += dt
		if hold >= most: _spent = true; tell("Can't hold it any longer.")
	else:
		if drawing: drawing = false; ears.mine("letdown", -19); make_noise(48, "let-down")
		if bow.pull > 0: want += 0.55
		bow.pull = move_toward(bow.pull, 0.0, dt / 0.9); hold = maxf(0, hold - dt * 1.6)
		if hold <= 0.01 and not rmb: _spent = false
	# the sight lags behind your head when you swing, and never sits perfectly still
	var tired := clampf(hold - 5.0 + 3.0 * chill, 0, 20)
	var drift := Vector2(wob.get_noise_1d(t * 0.55 + 300), wob.get_noise_1d(t * 0.6 + 1300)) * (0.22 + 0.035 * tired)
	off = (off + Vector2(rad_to_deg(dy), -rad_to_deg(dp)) * 0.45).lerp(drift, 1.0 - exp(-dt * 2.6)).limit_length(2.3)
	bow.float_px = off * deg_to_rad(1.0)
	# binoculars and rangefinder
	glass = gear.use if gear.tool == "binos" else 0.0
	ranging = gear.use if gear.tool == "range" else 0.0
	if ranging > 0.9:
		range_t -= dt
		if range_t <= 0: range_t = 0.35; range_yd = _range()
	else: range_yd = 0
	motion = lerpf(motion, clampf(want, 0, 2.2), 1.0 - exp(-dt * (12.0 if want > motion else 5.0)))
	# up in a stand, moving too fast makes no sound. It only leaves you a little easier to see until you've been still a few seconds
	stir = maxf(stir - dt / 5.0, clampf((want - 0.9) / 0.5, 0.0, 1.0) if mode == "stand" else 0.0)
	# camera
	var target: float = cfg.view            # drawing the bow never zooms
	if glass > 0.6: target = 10.5
	if ranging > 0.6: target = 16.0
	cam.fov = lerpf(cam.fov, target, 1.0 - exp(-dt * 11.0))
	var amp := 0.10 if glass > 0.5 or ranging > 0.5 else 0.0
	if bow.pull > 0.9: amp = 0.095 + 0.034 * tired + 0.16 * exp(-hold * 1.6) + 0.13 * fever + 0.40 * chill * chill * (0.6 + 0.4 * signf(sin(t * 0.9)))          # shivering comes and goes
	var w := Vector2(wob.get_noise_1d(t * 0.85) + 0.35 * wob.get_noise_1d(t * 3.6 + 50), wob.get_noise_1d(t * 0.75 + 900) + 0.35 * wob.get_noise_1d(t * 3.9 + 700)) * deg_to_rad(amp) * 1.7
	var b := sin(t * 1.5) * 0.004 * (1 - bow.pull) + (sin(stride / (0.46 if slow else 0.74) * PI) * 0.022 * going if mode == "ground" else 0.0)
	cam.position = _eye() + Vector3(0, b, 0); cam.rotation = Vector3(pit + w.y, yaw + w.x, 0)
	bow.visible = gear.shown.bow > 0.02 and glass < 0.3 and ranging < 0.3; gear.draw_models(); _rig_scale()
var _spent := false; var _told_dark := false
const DRAW_TIME := 1.65
## Mouse to angle. A drawn bow is heavy, so it swings slower.
func _sens() -> float: return cfg.sens * 0.0021 * (cam.fov / cfg.view) * lerpf(1.0, 0.36, bow.pull)

## keeps the bow the same size on screen when the view narrows
func _rig_scale() -> void: rig.scale = Vector3(1, 1, tan(deg_to_rad(lerpf(36.0, 29.0, bow.pull))) / tan(deg_to_rad(cam.fov / 2)))

const ARROW_SIGN := {"heart": "Bright red from end to end.", "lungs": "Bright pink blood with tiny bubbles in it.", "lung1": "Pink blood with a few bubbles, but not much of it.", "liver": "Dark red blood, almost brown.", "gut": "Brown and green smears, and it smells.", "shoulder": "The shaft is snapped. A little bright blood, some bone.", "flesh": "A smear of bright red blood and some hair.", "spine": "Blood and bone."}
func _through_brush(a: Dictionary, q: Vector3, v: Vector3) -> Vector3:
	if rng.randf() >= 1.0 - exp(-land.twigs(a.p, q)): return v
	var stout := rng.randf() < 0.25; var bend := deg_to_rad(rng.randf_range(2.0, 7.0) if stout else absf(rng.randfn(0, 1.1)) + 0.15)
	var axis := v.normalized().cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized(); a["brush"] = a.get("brush", 0) + 1
	if a.brush < 4: ears.at("twig", q, -4.0 if stout else -10.0)
	note("arrow clips %s at %.0f yd, turned %.1f deg" % ["a stem" if stout else "a twig", q.distance_to(a.from) / Land.YD, rad_to_deg(bend)])
	return v.rotated(axis, bend) * (rng.randf_range(0.70, 0.88) if stout else rng.randf_range(0.93, 0.99))
func _arrows(dt: float) -> void:
	bow.left = arrows_left - int(bow.nocked); gear.hung.left = bow.left
	var i := 0
	while i < flying.size():
		var a: Dictionary = flying[i]; var left := dt; var done := false
		while left > 0 and not done:
			var h := minf(left, 1.0 / 240); left -= h
			var r := Bow.fly(a.p, a.v, h); var q: Vector3 = r[0]; var s := {}; var who: Buck = null
			if not a.has("sign"):
				for d in herd:
					if d.dead > 0.5: continue
					var c: Dictionary = d.body.strike(a.p, q)
					if not c.is_empty() and (s.is_empty() or a.p.distance_to(c.pos) < a.p.distance_to(s.pos)): s = c; who = d
			# brush: any twig can turn an arrow, and a stout one can ruin the shot
			if s.is_empty(): r[1] = _through_brush(a, q, r[1])
			var wall = sets.stops(a.p, q)
			if wall != null and (s.is_empty() or a.p.distance_to(wall) < a.p.distance_to(s.pos)): ears.at("dirt" if land.height(wall.x, wall.z) + 2.0 > wall.y else "wood", wall, 2); a.p = wall + a.v.normalized() * 0.03; note("arrow hit the wall of a blind"); done = true; s = {}
			var tr := {} if done else land.trunk_hit(a.p, q)
			if done: pass
			elif tr.has("t") and (s.is_empty() or a.p.distance_to(tr.pos) < a.p.distance_to(s.pos)) and tr.pos.y - land.height(tr.pos.x, tr.pos.z) < 14.0:
				ears.at("wood", tr.pos, 6); a.p = tr.pos + a.v.normalized() * 0.04; done = true
			elif not s.is_empty():
				ears.at("body", s.pos, 6); shots[-1].hit = s; who.struck(s); note("arrow hit %s at %s" % [who.who, s.where])
				if hurt == null or hurt.hit.is_empty() or hurt.state in [Buck.GONE, Buck.FLEE] or who.hit.fatal != "": hurt = who
				if who.hit.kind == "shoulder": a["sign"] = ARROW_SIGN.shoulder; a.p = who.pos + Vector3(0, 0.05, 0); done = true
				else: a["sign"] = ARROW_SIGN[who.hit.kind]; a.p = s.pos + a.v.normalized() * 0.75; a.v *= 0.35      # through and out the other side
			elif q.y < land.height(q.x, q.z): a.p = Vector3(q.x, land.height(q.x, q.z) + 0.03, q.z); ears.at("dirt", q, 0); done = true
			else: a.p = q; a.v = r[1]
		a.age += dt
		if a.age > 6: done = true
		a.node.position = a.p; a.node.look_at(a.p + a.v, Vector3.UP); a.node.position = a.p - a.v.normalized() * 0.66
		if done: Bow.landed(a.node, light); stuck.append(a); flying.remove_at(i)
		else: i += 1

func _air_puffs(dt: float) -> void:
	var i := 0
	while i < puffs.size():
		var p: Dictionary = puffs[i]; p.a += dt; p.v *= exp(-dt * 3.0)
		p.n.position += (p.v + air.at(p.n.position) + Vector3(rng.randfn(), rng.randfn() * .7, rng.randfn()) * 0.35) * dt
		p.n.scale = Vector3.ONE * (1 + p.a * (0.75 if p.life > 5 else 2.4)); p.n.material_override.albedo_color.a = p.al * maxf(0, 1 - p.a / p.life)
		if p.a > p.life: p.n.queue_free(); puffs.remove_at(i)
		else: i += 1

func _birds(dt: float, dusk: float) -> void:
	bird_t -= dt
	if bird_t > 0 or dusk > (1.5 if am else 1.1): return
	if am and dusk > 0.35 and dusk < 1.06:            # the woods wake up a little before you can see
		bird_t = rng.randf_range(4, 17) * lerpf(1.0, 2.2, absf(dusk - 0.85)); var a := rng.randf() * TAU; var w := Vector3(cos(a), 0, sin(a)); var q := rng.randf(); var h := _eye() * Vector3(1, 0, 1)
		if q < 0.34: ears.at("cardinal", h + w * rng.randf_range(40, 110) + Vector3(0, 8, 0), -3)
		elif q < 0.60: ears.at("wren", h + w * rng.randf_range(20, 70) + Vector3(0, 3, 0), -6)
		elif q < 0.70: ears.at("turkey", h + w * rng.randf_range(80, 160) + Vector3(0, 9, 0), 1)
		elif q < 0.80 and land.id != "farm": ears.at("woodduck", h + w * rng.randf_range(60, 140) + Vector3(0, 10, 0), 0)
		elif q < 0.90: ears.at("crow", h + w * rng.randf_range(70, 170) + Vector3(0, 16, 0), 3)
		else: ears.at("chick", h + w * rng.randf_range(12, 40) + Vector3(0, 7, 0), -17)
		return
	if dusk > 0.80:
		bird_t = rng.randf_range(50, 150); var b := rng.randf() * TAU
		if rng.randf() < 0.5: ears.at("owl", _eye() * Vector3(1, 0, 1) + Vector3(cos(b), 0, sin(b)) * rng.randf_range(110, 200) + Vector3(0, 12, 0), 4)
		return
	bird_t = rng.randf_range(14, 60) * (1 + dusk); var a := rng.randf() * TAU
	var r := rng.randf(); var dir := Vector3(cos(a), 0, sin(a))
	if r < 0.32: ears.at("crow", _eye() * Vector3(1, 0, 1) + dir * rng.randf_range(70, 170) + Vector3(0, 16, 0), 4)
	elif r < 0.74: ears.at("chick", _eye() * Vector3(1, 0, 1) + dir * rng.randf_range(12, 40) + Vector3(0, 7, 0), -17)
	elif r < 0.86: ears.at("jay", _eye() * Vector3(1, 0, 1) + dir * rng.randf_range(50, 130) + Vector3(0, 10, 0), 2)
	elif r < 0.94: ears.at("drum", _eye() * Vector3(1, 0, 1) + dir * rng.randf_range(50, 140) + Vector3(0, 9, 0), 2)
	else: ears.at("geese", _eye() * Vector3(1, 0, 1) + dir * rng.randf_range(120, 200) + Vector3(0, 60, 0), 5)

# ------------------------------------------------------------------ how it ends
func _ending(dt: float, dusk: float) -> void:
	if end_t < 0:
		if test.is_empty() or test.has("allday"):          # you go home when you like, but nobody stays out all night
			if not am and dusk > 2.9 and hurt == null: _finish(1.0)
		elif am and hurt == null and t + clock_shift > lit + SIT + 60.0 and flying.is_empty(): _finish(1.0)
		elif not am and (hurt == null and dusk >= 1.0 and flying.is_empty() and mode == "stand" and not perch.own or dusk > 1.12 and hurt == null): _finish(1.0)
		elif not test.is_empty() and not test.has("walk") and hurt and hurt.state in [Buck.DOWN, Buck.GONE, Buck.LAID]: _finish(3.0)
	else:
		end_t -= dt
		if end_t <= 0 and not over: over = true
	if over:
		hud.fade = move_toward(hud.fade, 1.0, dt * 0.9)
		if hud.fade >= 1.0 and playing: _end_card()
func _finish(s: float) -> void: end_t = s

const HOW := {"heart": "Through the heart.", "lungs": "Through both lungs.", "spine": "He dropped where he stood.", "lung1": "One lung. You gave him time, and it was enough.", "liver": "Through the liver. Waiting made the difference.", "gut": "Too far back, but you waited it out and found him.", "shoulder": "", "flesh": ""}
func _why_over() -> String: return "The morning's over." if not test.is_empty() and am else ("Too dark to shoot." if _dusk() >= 1.0 and not am else "You head home.")
func _antlerless(d: Buck) -> bool: return d.doe or season.antlerless(d.info)
func result() -> Array:
	if hurt:
		var h := hurt.hit; var yd := roundi(hurt.hit_yd); var deer := hurt.who if not hurt.doe else ("a button buck" if hurt.button else "a doe"); var her := hurt.doe and not hurt.button
		if hurt.tagged: return ["You got %s." % deer, "%d yards. %s" % [yd, HOW[h.kind]]]
		if no_tag: return ["No tag for %s." % ("her" if her else "him"), "You'd already used every %s tag, so %s score comes off yours." % ["antlerless" if _antlerless(hurt) else "buck", "her" if her else "his"]]
		if hurt.state == Buck.DOWN: return ["You left him out there.", "He was down, and not far. Look for the arrow, then follow the sign."]
		if hurt.state in [Buck.GONE, Buck.FLEE]: return ["She's gone." if hurt.doe else "He's gone.", "The sign thinned out and stopped. He may well live, and he'll remember that spot."]
		return ["You never found him.", "The sign was there to follow, but you ran out of time."]
	if shots.size() > 0: return [_why_over(), "You never went to look at your arrow, so you can't be sure it was a clean miss."  if not stuck.is_empty() else "You found your arrow, and it was clean."]
	return [_why_over(), "You walk out quietly and leave the woods the way you found them."]

## Give a hit deer time. The clock moves on; so does he, or he doesn't.
func _let_lie(minutes: float) -> void:
	hurt.pass_time(minutes); note("waits %.0f minutes" % minutes)
	chill = 0; sweat = 0; fever = 0
	if minutes >= 500: night = false; am = true; clock_shift += (1440.0 - fposmod(minute(), 1440.0) + LIGHT + 10.0) * SIT / 105.0; _lamp(0); tell("First light. The woods are quiet.", 6)
	else:
		clock_shift += SIT * minutes / 105.0          # the same clock your watch runs on
		if _dusk() > 0.95 and not am: _lamp(2)
		tell("%s later." % ("Half an hour" if minutes < 60 else "Four hours"), 5)
	for d in herd: if d != hurt and d.state < Buck.FLEE: d.state = Buck.GONE; d.left_farm = true; d.body.visible = false
	cams.catch_up(season.day * 1440 + int(minute()), null, str(hurt.kin.get("id", "")))      # the cameras don't stop while you sit and wait. He isn't walking past any of them
	_resume()

# ------------------------------------------------------------------ menus
func _clear() -> void:
	pages.unstage()
	if panel: panel.queue_free(); panel = null
	if veil: veil.queue_free(); veil = null
var veil: TextureRect; var head_font: Font = load("res://fonts/besley.woff2"); var body_font: Font = load("res://fonts/sans.woff2"); var bold_font: Font = load("res://fonts/sansb.woff2")
const PAPER := Color(0.94, 0.90, 0.80); const DIM := Color(0.76, 0.72, 0.62); const BLAZE := Color(0.93, 0.47, 0.16)
func _style(c: Color, m := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_content_margin_all(m); s.set_corner_radius_all(2); return s
func _lab(par: Node, s: String, sz := 18, c := Color(0.88, 0.86, 0.79)) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_override("font", head_font if sz >= 26 else body_font); l.add_theme_font_size_override("font_size", sz if sz >= 26 else sz + 2); l.add_theme_color_override("font_color", c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if s.length() > 40 else TextServer.AUTOWRAP_OFF
	if s.length() > 40: l.custom_minimum_size.x = 500
	par.add_child(l); return l
## Plain lettering with a blaze-orange mark beside the one your mouse is on. The main thing to press is solid
func _btn(par: Node, s: String, f: Callable, main := false) -> Button:
	var b := Button.new(); b.text = s; b.add_theme_font_override("font", bold_font); b.add_theme_font_size_override("font_size", 23 if main else 20); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for q in [["normal", 0.0], ["hover", 1.0], ["pressed", 1.0], ["focus", 0.0], ["disabled", 0.0]]:
		var st := _style((Color(0.74, 0.33, 0.09).lightened(0.10 * q[1]) if main else Color(1, 0.95, 0.85, 0.035 + 0.075 * q[1])) if q[0] != "focus" else Color(0, 0, 0, 0), 9); st.content_margin_left = 16; st.content_margin_right = 18
		if not main: st.border_width_left = 3; st.border_color = BLAZE if q[1] > 0.0 else Color(1, 0.95, 0.85, 0.0 if q[0] == "focus" else 0.10)
		b.add_theme_stylebox_override(q[0], st)
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.90) if main else PAPER); b.add_theme_color_override("font_hover_color", Color(1, 1, 1)); b.pressed.connect(f); par.add_child(b); return b
func _box(w: float) -> VBoxContainer:
	_clear(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.42, 0.62, 0.83, 1.0]); gr.colors = PackedColorArray([Color(0.030, 0.027, 0.020, 0.94), Color(0.030, 0.027, 0.020, 0.89), Color(0.030, 0.027, 0.020, 0.66), Color(0.030, 0.027, 0.020, 0.20), Color(0.030, 0.027, 0.020, 0.0)]); var gt := GradientTexture2D.new(); gt.gradient = gr; gt.width = 256; gt.height = 4
	veil = TextureRect.new(); veil.texture = gt; veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; veil.stretch_mode = TextureRect.STRETCH_SCALE; ui.add_child(veil); veil.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); veil.offset_right = w + 420; veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := MarginContainer.new(); p.custom_minimum_size = Vector2(w, 0); p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT); p.offset_left = 72; p.offset_right = 72; p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 9); p.add_child(v); ui.add_child(p); panel = p; return v
func _gap(v: Node, h := 8) -> void: var c := Control.new(); c.custom_minimum_size.y = h; v.add_child(c)
func _row(v: Node) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h); return h

func _pick(v: Node, name_: String, key: String, opts: Array, f: Callable) -> void:
	var h := _row(v); var l := _lab(h, name_, 17, DIM); l.custom_minimum_size.x = 150; var o := OptionButton.new(); o.add_theme_font_override("font", body_font); o.add_theme_font_size_override("font_size", 19); o.custom_minimum_size.x = 330; o.add_theme_color_override("font_color", PAPER)
	for q in ["normal", "hover", "pressed", "focus"]: var st := _style(Color(1, 0.95, 0.85, {"normal": 0.07, "hover": 0.14, "pressed": 0.14, "focus": 0.0}[q]), 7); st.content_margin_left = 12; o.add_theme_stylebox_override(q, st)
	var pop := o.get_popup(); pop.add_theme_font_override("font", body_font); pop.add_theme_font_size_override("font_size", 19); pop.add_theme_stylebox_override("panel", _style(Color(0.09, 0.08, 0.06, 0.98), 8)); pop.add_theme_stylebox_override("hover", _style(Color(0.74, 0.33, 0.09), 4)); pop.add_theme_color_override("font_color", PAPER)
	for s in opts: o.add_item(s)
	for i in opts.size(): pop.set_item_as_radio_checkable(i, false)
	o.selected = int(cfg[key]); o.item_selected.connect(func(i): cfg[key] = i; _save(); f.call()); h.add_child(o)
## Brightness on top of the time of day, only while the testing tools are on: turned up, it would let you see in the dark
func _hairy() -> bool: return int(cfg.quality) > 0 and (int(cfg.testing) != 1 or int(cfg.deer) < 2)
func _eyes() -> void: Kit.Body.whole = int(cfg.testing) == 1 and int(cfg.deer) > 0; scenery.bright = float(cfg.glare) if int(cfg.testing) == 1 else 1.0; if not playing and not paused: _backdrop()
## Behind the menus the light is what it will be when you go out, or near enough to see by
func _backdrop() -> void: var m := float(cfg.go); scenery.time_of_day(minf(dusk_at(m), 0.95), m < 720.0, clampf((m - FULL) / (LOWER - FULL), 0.0, 1.0))
func _save() -> void:
	var c := ConfigFile.new()
	for k in cfg: c.set_value("s", k, cfg[k])
	c.save("user://settings.cfg")

func _menu() -> void:
	playing = false; _empty_hands(); hud.fade = 0; hud.visible = true; scenery.cover = 0.42; scenery.haze = 1.0; scenery.set_rain(0); ears.rain = 0.0; ears.night = 0.0; ears.dawn = 0.0; _backdrop(); (view_edge.material as ShaderMaterial).set_shader_parameter("dark", 0.25); chart.visible = false; _drop_climber(); perch = _built_stand(); _mount_hook(); scenery.follow(Vector3(3, land.height(0, 0) + 7.4, 3), true)          # the woods are standing before you see them
	if trip: _trip(); return
	var v := _box(430); var l := _lab(v, "Hunting\nLimited", 64, PAPER); l.add_theme_constant_override("line_spacing", -14); updater.card(v)
	if season.slot > 0: _lab(v, season.title, 20, PAPER)
	_lab(v, "%s.  %s" % [season.date() if not season.closed() else "December", _so_far()], 18, DIM); _gap(v)
	if season.closed(): _btn(v, "See how your season went", _score_page, true)
	else:
		_btn(v, "Start", func():
			if season.slot == 0: _new_save(true)
			else: trip = true; _menu(), true)
	_btn(v, "How to Play", pages.how_to); _gap(v, 2)
	_btn(v, "Scorecard", _score_page); _btn(v, "Property maps", _maps_page); _btn(v, "Deer you've seen", pages.seen); _btn(v, "Trail cameras", pages.photos); _btn(v, "Saves", _saves_page); _gap(v, 2)
	_btn(v, "Settings", func(): pages.settings("General")); _btn(v, "Quit", func(): get_tree().quit())
	_lab(v, "Version %s" % VERSION, 14, Color(0.55, 0.52, 0.46))
func _so_far() -> String:
	if season.closed(): return "The season's over."
	if season.hunts == 0: return "Opening day." if season.day == 0 else "Not hunted yet."
	var n: int = season.taken.size() + season.does.size(); return "%d hunt%s so far, %s." % [season.hunts, "" if season.hunts == 1 else "s", "nothing tagged yet" if n == 0 else "%d tagged" % n]
func _tag_words() -> String:
	var b: int = season.left(false); var d: int = season.left(true)
	if b + d == 0: return "You've used all your tags."
	return "Tags left: %s and %s." % ["%d buck" % b if b > 0 else "no buck", "%d antlerless" % d if d > 0 else "no antlerless"]
## One buck, scored
func _sheet_lines(v: Node, q: Dictionary) -> void:
	var s: Dictionary = season.sheet(q); _lab(v, "%s net,  %s gross" % [season.inches(season.net(q)), season.inches(float(q.get("gross", s.gross)))], 20, Color(0.92, 0.72, 0.42))
	_lab(v, "%d points. Main beams %s and %s, inside spread %s, longest point %s, base %s around." % [s.points, season.inches(s.beams[0]), season.inches(s.beams[1]), season.inches(s.spread), season.inches(s.tine), season.inches(s.base)], 16, DIM)
func _score_page() -> void: pages.score()
## Every save, with whether time has ever been sped up in it
func _fast_words(j: Dictionary) -> String:
	if j.get("fast", true): return "Speeding up time: on"
	return "Speeding up time: off, but it has been on" if j.get("fast_ever", true) else "Speeding up time: off, and it never has been on"
func _saves_page() -> void:
	var v := _box(660); _lab(v, "Saves", 40, PAPER); var list: Array = season.all(); var into: Node = v
	if list.is_empty(): _lab(v, "None yet.", 18, DIM)
	if list.size() > 3:
		var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(660, minf(430.0, get_viewport().get_visible_rect().size.y - 280.0)); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc); into = VBoxContainer.new(); into.add_theme_constant_override("separation", 9); into.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(into)
	for n: int in list:
		if n == season.slot: season.save()
		var j: Dictionary = season.peek(n); var tk: Array = j.get("taken", [])
		var box := PanelContainer.new(); var st := _style(Color(1, 0.95, 0.85, 0.09 if n == season.slot else 0.04), 12); st.border_width_left = 3; st.border_color = BLAZE if n == season.slot else Color(1, 0.95, 0.85, 0.10); box.add_theme_stylebox_override("panel", st); into.add_child(box)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); box.add_child(h); var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_theme_constant_override("separation", 1); h.add_child(c)
		var t0 := _lab(c, str(j.get("title", "First season" if n == 1 else "Season %d" % n)), 21, PAPER); t0.add_theme_font_override("font", bold_font)
		var hunts := int(j.get("hunts", j.day)); var dn: Array = j.get("does", []); var pts: float = season.total(tk, dn, j.get("over", [])); var l := _lab(c, "%s%s.  %s%s" % ["" if int(j.get("year", 1)) == 1 else "Year %d, " % int(j.year), season.date_of(int(j.day)) if int(j.day) < season.LAST else "season over", "Not hunted yet" if hunts == 0 else "%d hunt%s, %s" % [hunts, "" if hunts == 1 else "s", "nothing tagged" if tk.is_empty() and dn.is_empty() else "%d tagged" % (tk.size() + dn.size())], "" if pts <= 0.0 else ". Score %s" % season.inches(pts)], 16, DIM); l.custom_minimum_size.x = 390
		var clean: bool = not j.get("fast_ever", true); var w := _lab(c, _fast_words(j), 16, Color(0.72, 0.84, 0.52) if clean else DIM); w.custom_minimum_size.x = 390
		var k := n; var b := _btn(h, "Playing" if n == season.slot else "Play", func(): _use_save(k); _menu(), false); b.disabled = n == season.slot; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var x := _btn(h, "Delete", func(): pass); x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; x.pressed.connect(func():
			if x.text == "Delete": x.text = "Sure? Click again"; return
			DirAccess.remove_absolute(season.file(k))
			if k == season.slot: var left: Array = season.all(); _use_save(left[0] if not left.is_empty() else 0)
			_saves_page())
	_gap(v, 4)
	if season.free_slot() > 0: _btn(v, "New save", _new_save, true)
	_btn(v, "Back", _menu)
var _then_hunt := false
func _new_save(hunt := false) -> void:
	_then_hunt = hunt; var n: int = season.free_slot(); var v := _box(520); _lab(v, "New save", 40, PAPER); var h := _row(v); var l := _lab(h, "Name", 17, DIM); l.custom_minimum_size.x = 150
	var e := LineEdit.new(); e.text = "First season" if n == 1 else "Season %d" % n; e.max_length = 28; e.custom_minimum_size.x = 330; e.add_theme_font_override("font", body_font); e.add_theme_font_size_override("font_size", 19); e.add_theme_stylebox_override("normal", _style(Color(1, 0.95, 0.85, 0.10), 8)); e.add_theme_stylebox_override("focus", _style(Color(1, 0.95, 0.85, 0.16), 8)); h.add_child(e); e.select_all_on_focus = true
	cfg.fast_now = 0; _pick(v, "Speeding up time", "fast_now", ["Off", "On"], func(): pass)
	cfg.tags_now = 1; _pick(v, "Tags for the season", "tags_now", season.TAG_NAMES, func(): pass)
	_lab(v, "On lets you press Z to run the clock until you hear something. Saves show whether it has ever been on, so a big buck taken without it means a little more. You can turn it on later in Settings.", 16, DIM); _gap(v, 4)
	_btn(v, "Start" if hunt else "Create it", func():
		var nm := e.text.strip_edges(); _make_save(n, nm if nm != "" else "Season %d" % n, int(cfg.fast_now) == 1, int(cfg.tags_now)); trip = _then_hunt; _menu(), true)
	_btn(v, "Back", _menu if hunt else _saves_page)
func _make_save(n: int, name_: String, fast: bool, tags := 1) -> void:
	if season.slot > 0: season.save()
	season.slot = 0; season.load_(); season.slot = n; season.title = name_; season.fast = fast; season.fast_ever = fast; season.tags = tags; season.save(); _use_save(n)
## Turning it on for the first time leaves a mark on the save, so ask
func _set_fast() -> void:
	var on := int(cfg.fast_now) == 1
	if on and not season.fast_ever:
		var v := _box(520); _lab(v, "Turn on speeding up time?", 34, PAPER); _lab(v, "This save has never had it on. If you turn it on, the save will be marked for good, even if you turn it off again later.", 19); _gap(v, 4)
		_btn(v, "Leave it off", func(): cfg.fast_now = 0; pages.settings("General"), true); _btn(v, "Turn it on and mark this save", func(): _fast_on(true); pages.settings("General"))
	else: _fast_on(on)
func _fast_on(on: bool) -> void: season.fast = on; season.fast_ever = season.fast_ever or on; season.save(); note("speeding up time %s" % ("on" if on else "off")); if not on: _stop_waiting(); speed = 1; skip = false
var no_tag := false
var _tell_sky := func() -> void: pass
var trip := false                # on the page where you plan the hunt
func _trip() -> void:
	var v := _box(490); _lab(v, "Plan the hunt", 40, PAPER); _lab(v, "%s.  %s" % [season.date(), ["The bucks are still on their feeding pattern.", "The bucks are starting to move more.", "The rut is on. A buck could come through at any hour.", "The rut is winding down.", "The rut is over. The bucks are worn out and back on food."][(0 if season.rut() < 0.15 else (1 if season.rut() < 0.75 else 2)) if season.day < 12 else (2 if season.rut() >= 0.5 else (3 if season.rut() > 0.02 else 4))]], 18, DIM); _gap(v, 4)
	_pick(v, "Where", "place", PLACE_NAMES, func(): _wait_for(func(): travel(PLACES[int(cfg.place)])))
	_go_when(v); _tell_sky = pages.forecast(v)
	_lab(v, _tag_words(), 17, DIM)
	_pick(v, "Stand", "stand", ["Your stands", "Carry a climber"], _menu)
	_pick(v, "Clothes", "clothes", ["Light: quiet, gets cold", "Medium", "Heavy: warm, noisy, sweaty"], func(): _tell_sky.call()); _tell_sky.call(); _gap(v, 4)
	_btn(v, "Head out", _begin, true); var h := _row(v); _btn(h, "Look at the map", func(): panel.visible = false; veil.visible = false; chart.show_map(true)); _btn(h, "Skip to tomorrow", func(): _next_day(); season.save(); _save(); trip = not season.closed(); _menu()); _btn(h, "Back", func(): trip = false; _menu())
## Pick the time you head out. Once you're there you stay as long as you like
func _go_when(v: Node) -> void:
	if season.clock > 0: _lab(v, "You've already been out today. You can go again from %s." % cams.clock(season.clock), 17, Color(0.92, 0.72, 0.42))
	cfg.go = clampi(int(cfg.go), maxi(300, season.clock), 1005); var h := _row(v); var l := _lab(h, "Head out at", 17, DIM); l.custom_minimum_size.x = 150; var s := HSlider.new(); s.min_value = maxi(300, season.clock); s.max_value = 1005; s.step = 15; s.value = cfg.go; s.custom_minimum_size = Vector2(230, 26); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(s)
	var c := _lab(h, "", 18, PAPER); c.custom_minimum_size.x = 90; var w := _lab(v, "", 16, DIM); w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; w.custom_minimum_size = Vector2(490, 46)
	var show_ := func(): c.text = cams.clock(int(cfg.go)); w.text = _when_words(float(cfg.go))
	show_.call(); s.value_changed.connect(func(x): cfg.go = int(x); show_.call(); _backdrop(); _tell_sky.call()); s.drag_ended.connect(func(_x): _save()); s.focus_exited.connect(_save)
func _when_words(m: float) -> String:
	var play := func(x: float) -> String: return "about %d minute%s of play" % [maxi(1, roundi(x * SIT / 6300.0)), "" if roundi(x * SIT / 6300.0) <= 1 else "s"]
	if m < LIGHT: return "Dark. Shooting light is at 6:05, %s from now. Stay as long as you like after that." % play.call(LIGHT - m)
	if m < 540: return "Deer are heading back to bed. Most are down by mid-morning."
	if m < 840: return "Midday. Most deer are bedded, so it's a good time to scout and see to your cameras."
	return "Deer get up as the light drops. It's too dark to shoot at 5:20, %s from now." % play.call(DARK - m)
func _maps_page() -> void:
	var v := _box(560); _lab(v, "Property maps", 34, PAPER); _lab(v, "Pencil in your cameras, stands and any deer sign you find. The map won't tell you where you are.", 17, DIM); var h := _row(v)
	for i in PLACES.size():
		var id: String = PLACES[i]; var c := VBoxContainer.new(); h.add_child(c); var tb := TextureButton.new(); tb.texture_normal = load("res://tex/paper_%s.png" % id); tb.ignore_texture_size = true; tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED; tb.custom_minimum_size = Vector2(270, 270); c.add_child(tb)
		var k := i; var go := func(): panel.visible = false; veil.visible = false; chart.show_map(true) if land.id == id else _wait_for(func(): cfg.place = k; _save(); travel(id), func(): _menu(); panel.visible = false; veil.visible = false; chart.show_map(true))
		tb.pressed.connect(go); _btn(c, PLACE_NAMES[i], go)
	_gap(v, 4); _btn(v, "Back", _menu, true)
func _wait_for(f: Callable, then_ := _menu) -> void:
	var v := _box(560); _lab(v, "Driving over there...", 26, PAPER); await get_tree().process_frame; await get_tree().process_frame; f.call(); then_.call()
func _last_saw(b: Dictionary, day_: int, min_: int, by: String) -> void:
	if day_ * 1440 + min_ < int(b.last_seen) * 1440 + int(b.get("last_min", 0)) and b.has("last_min"): return
	b.last_seen = day_; b["last_min"] = min_; b["last_by"] = by
## Going through a camera. The newest pictures come first.
var _shown := {}
func _look_photos(c: Dictionary, at_: int, home := false) -> void:
	paused = not home; var v := _box(700); var ph: Array = cams.on_card(c) if not home else c.photos.duplicate(); ph.reverse()
	_lab(v, str(c.get("name", "Trail camera")), 30, PAPER)
	if not home: var nm := _row(v); _lab(nm, "Its name", 16, DIM); var fe: LineEdit = pages._field(nm, str(c.name), 260, 22); fe.text_changed.connect(func(x): cams.rename(c, x))
	if ph.is_empty(): _lab(v, "Nothing on it yet.", 18)
	else:
		var p: Dictionary = ph[at_]; var r := TextureRect.new(); r.custom_minimum_size = Vector2(640, 400); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.add_child(r)
		var name_: String = cams.sort_of(p.who)
		_lab(v, "%s,   %s" % [season.date(p.day), cams.clock(int(p.min))], 22, Color(0.92, 0.72, 0.42)); _lab(v, "%s%s%s" % [name_, "" if home else ".  %d of %d" % [at_ + 1, ph.size()], ".  New" if p.get("new", false) else ""], 17, DIM)
		if p.get("new", false):
			p["new"] = false; p["pulled"] = true
			for b in season.bucks: if b.id == p.who and not test.has("shot"): b.seen = int(b.seen) + 1; _last_saw(b, int(p.day), int(p.min), str(c.get("name", "a camera")))
		var k := "%s%s%s%s" % [p.day, p.min, p.who, p.x]; var h := _row(v)
		if not home: _btn(h, "Newer", func(): _look_photos(c, maxi(at_ - 1, 0), home)); _btn(h, "Older", func(): _look_photos(c, mini(at_ + 1, ph.size() - 1), home))
		for i in 30: if cams.busy and not _shown.has(k): await get_tree().process_frame      # the picture before this one isn't taken yet
		if not is_instance_valid(r): return                                                  # and by now he's leafed on, past this page
		if not _shown.has(k):
			var t: ImageTexture = await cams.develop(c, p); if home: scenery.time_of_day(0.30)
			if not is_instance_valid(r): return              # closed while it was being taken, so the hunt's own light may be in it. Taken again next time
			_shown[k] = t
		r.texture = _shown[k]
	if not is_instance_valid(v): return
	if home: _btn(v, "Back", pages.photos, true)
	else:
		_btn(v, "Close it up", func(): season.save(); _resume(), true)
		_btn(v, "Take this camera down", func(): cams.take_down(c); _resume())
func _steps(az: int) -> void:
	for i in 5: ears.play_dir("dry", az, -20, -12); await get_tree().create_timer(0.42).timeout
func _begin() -> void:
	new_hunt(); _clear(); cam.position = _eye(); scenery.follow(_eye(), true); playing = true; paused = false; hud.fade = 0; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mph := roundi(air.speed * 2.237); var sky := {"clear": "Clear", "clouds": "Some cloud", "overcast": "Overcast", "fog": "Foggy", "drizzle": "Light drizzle"}[weather] as String
	tell("%s.  " % cams.clock(int(minute())) + "%s, %d°F.  Wind %s, %s.  Leaves are %s.\n%s" % [sky, temp, "light and hard to pin down" if mph <= 1 else "from the " + air.label(), "barely moving" if mph <= 1 else "about %d mph" % mph, "damp" if wet else "dry", "Your bow is on the hook: %s takes it down." % K.nm("bow") if mode == "stand" else ("Find a straight tree you can reach round, walk up to it and press %s." % K.nm("act") if packed else land.info.greet) + (" %s is your headlamp: red first, and again for bright." % K.nm("lamp") if _dusk() > 1.0 else "")], 16.0)
func _pause() -> void:
	paused = true; _stop_waiting(); var v := _box(430); _lab(v, "Paused", 40); _btn(v, "Back to it", _resume, true)
	if hurt and not hurt.tagged and hurt.hit.size() > 0:
		_lab(v, "Give %s time before you follow:" % ("her" if hurt.doe else "him"), 17); var h := _row(v)
		for q in [["Half an hour", 30.0], ["Four hours", 240.0], ["Until morning", 640.0]].slice(0, 2 if am else 3): var m: float = q[1]; _btn(h, q[0], func(): _let_lie(m))
	_btn(v, "Controls", func(): pages.settings("Controls")); _btn(v, "Settings", func(): pages.settings("General")); _btn(v, "Head home", func(): paused = false; over = true; hud.fade = 1.0; _end_card())
func _resume() -> void: _clear(); paused = false; turn = Vector2.ZERO; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
## Nothing you were holding follows you out of the woods
func _empty_hands() -> void:
	bow.pull = 0.0; gear.reset(false); gear.draw_models(); bow.low = 1.0; bow.visible = false; glass = 0.0; ranging = 0.0; range_yd = 0; _lamp(0); cam.fov = cfg.view
func _end_card() -> void:
	playing = false; _empty_hands(); var r := result(); note("END  %s" % r[0])
	for d in herd: note("  %s: %s  closest %.0f yd  %s" % [d.who, Buck.NAMES[d.state], d.closest, d.spook_reason])
	hud.fade = 0; hud.hint_reset(); _after()
	var v := _box(560); _lab(v, r[0], 36, PAPER); _lab(v, r[1], 19)
	if hurt and hurt.tagged and (test.is_empty() or test.has("season")):
		if hurt.doe: _lab(v, "%d points for your season." % season.DOE_POINTS, 19, Color(0.92, 0.72, 0.42))
		elif season.antlerless(hurt.info): _lab(v, "His spikes are under 3 inches, so he went on an antlerless tag. %d points for your season." % season.DOE_POINTS, 19, Color(0.92, 0.72, 0.42))
		elif not season.taken.is_empty(): _sheet_lines(v, season.taken[-1])
		_lab(v, _tag_words(), 17, DIM)
	for q in _overs: _lab(v, "%s: no tag for it. That takes %s off your score." % [pages._name(q), season.inches(season.worth(q))], 18, Color(0.93, 0.45, 0.32))
	_overs = []
	if season.closed(): _btn(v, "See how your season went", _score_page, true)
	else:
		if season.clock > 0: _lab(v, "It's still %s. There's time to go back out today." % season.date(), 17, DIM)
		_btn(v, "Go back out today" if season.clock > 0 else "Hunt tomorrow", func(): trip = true; _menu(), true)
	_btn(v, "Scorecard", _score_page); _btn(v, "Back to the start", _menu)
	if test.has("play") or test.has("walk"): _bot_next.call_deferred()
var _overs: Array = []
## what the deer carry over to tomorrow
func _after() -> void:
	if not test.is_empty() and not test.has("season"): return
	season.quiet_evening(); _overs = []
	for d in herd:          # anything you killed with no tag for it
		if d.tagged or d.hit.is_empty() or not (d.state == Buck.DOWN or d.state == Buck.LAID and str(d.hit.get("fatal", "")) != "") or season.left(_antlerless(d)) > 0: continue
		_overs.append(season.over_limit(d.info if not d.doe else null, d.button, roundi(d.hit_yd), d.hit.kind))
	for d in herd:
		if d.info == null and not d.tagged and (d.state == Buck.DOWN or d.state == Buck.LAID and str(d.hit.get("fatal", "")) != ""): season.buried(d.kin)
		if d.info == null or d.tagged: continue
		if d.state == Buck.DOWN or d.state == Buck.LAID and str(d.hit.get("fatal", "")) != "": season.lost(d.info); continue      # dead, found or not
		if d.spook_reason != "" or not d.hit.is_empty(): season.scared(d.info, d.route_name)
		if d.known: d.info.seen = int(d.info.seen) + 1; _last_saw(d.info, season.day, int(d.known_min) % 1440, "")
	season.exp_ = minf(1.0, season.exp_ + 0.008); season.hunts += 1; if go_at < 720.0: cfg.go_am = int(go_at)
	for i in int(minute() / 1440.0): _next_day()          # you sat out the night waiting on a hit deer
	var back := maxi(300, int(ceilf((fposmod(minute(), 1440.0) + 45.0) / 15.0)) * 15)      # home, something to eat, and out again if there's day left
	if back <= 1005 and not season.closed(): season.clock = back; cfg.go = back if back < 480 else maxi(back, 900)
	else: _next_day()
	cams.last.clear(); season.save(); _save()
func _next_day() -> void:
	if season.clock > 0: cfg.go = cfg.go_am
	cams.last.clear(); mocks.night(rng); season.day += 1; season.clock = 0; season.sky = {}

# ------------------------------------------------------------------ testing without a player
func _ear_test() -> void:
	# records what the headphones get, to check direction and loudness by measurement
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec); cam.position = Vector3(0, 6.6, 0); cam.rotation = Vector3.ZERO; ears.land = null
	for q in [["right10", "dry", Vector3(9.1, 2, 0), -8.5], ["right20", "dry", Vector3(18.3, 0, 0), -8.5], ["left20", "dry", Vector3(-18.3, 0, 0), -8.5], ["back20", "dry", Vector3(0, 0, 18.3), -8.5], ["front20", "dry", Vector3(0, 0, -18.3), -8.5], ["right40", "dry", Vector3(36.6, 0, 0), -8.5], ["right60", "dry", Vector3(55, 0, 0), -8.5], ["right80", "dry", Vector3(73, 0, 0), -8.5], ["wetr20", "wet", Vector3(18.3, 0, 0), -13.0], ["wetr30", "wet", Vector3(27.4, 0, 0), -23.0], ["wind0", "", Vector3.ZERO, 0.5], ["wind1", "", Vector3.ZERO, 1.2], ["wind2", "", Vector3.ZERO, 2.2], ["wind3", "", Vector3.ZERO, 3.6]]:
		rec.set_recording_active(true); var e := 0.0
		if q[1] == "": for i in 60: ears.wind(q[3], 0.1)
		while e < 6.4:
			if q[1] != "" and fmod(e, 0.4) < get_process_delta_time(): ears.at(q[1], q[2], q[3])
			await get_tree().process_frame; e += get_process_delta_time()
		rec.set_recording_active(false); rec.get_recording().save_to_wav("%s/%s.wav" % [test.ears, q[0]]); await get_tree().create_timer(0.6).timeout
		if q[1] == "": for l in ears.loops.values(): l.volume_db = -80
	get_tree().quit()
var _bn := 0; var _bt := {"mert": false, "rmb": false, "tally": {}, "lines": []}
func _rmb(on: bool) -> void:
	if _bt.rmb == on: return
	_bt.rmb = on; var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = on; Input.parse_input_event(e)
func _key(k: int) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e)
var _wb := {"down": false, "lay": 0, "log": []}
func _face(p: Vector2, sp := 1.6) -> float:
	var d := p - (feet if mode == "ground" else lean); var a := angle_difference(yaw, atan2(-d.x, -d.y)); turn.x = -clampf(a, -sp * get_process_delta_time(), sp * get_process_delta_time()) / _sens(); return absf(a)
## Plays a whole evening on foot: walk in, climb, wait, shoot, give him time, track, tag.
func _walk_bot() -> bool:
	_auto_mv = Vector2.ZERO
	if paused or over: return true
	if hurt and hurt.state != Buck.HIT:
		if _wb.lay < 1 and hurt.state == Buck.LAID and test.walk != "rush": _wb.lay = 1; _pause(); _let_lie(640.0 if hurt.hit.kind == "gut" else 240.0); _let_lie(240.0); return true
		if mode == "stand":
			if gear.has_bow and not gear.busy(): gear.ask("bow")
			elif not gear.busy(): _act()
			return true
		if mode == "climb": return true
		if hurt.state in [Buck.GONE, Buck.FLEE]: over = true; return true
		var p := Vector2(hurt.pos.x, hurt.pos.z)
		if feet.distance_to(p) < 2.2:
			if hurt.state == Buck.DOWN: print("   at the deer: prompt '%s', sign laid %d of %d" % [str(_reach().slice(0, 2)), trail.n, hurt.signs]); _act()
			return true
		if _face(p) < 0.3: _auto_mv = Vector2(0, 1)
		return true
	if mode == "ground":
		if feet.distance_to(LADDER) < 1.3: _wb.log.append("in stand at %.0fs" % t); _act(); return true
		if _face(LADDER) < 0.3: _auto_mv = Vector2(0, 1)
		return true
	if mode == "climb": return true
	if not waiting and speed == 1 and gear.has_bow and bow.pull == 0 and not herd.any(func(d): return d.state < Buck.FLEE and d.state != Buck.BED and d.to_hunter() < 62) and rng.randf() < 0.02: _wait()
	return false
func _bot() -> void:
	if test.has("climber"): _climb_bot(); return
	if test.has("stow"): _stow_test(); return
	if test.has("allday"): _day_test(); return
	if test.has("chase"): _chase_test(); return
	if test.has("walk") and _walk_bot(): return
	if t > 0.5 and not gear.has_bow and not gear.busy() and _gs == 0: gear.ask("bow"); return
	if test.has("gear"): _gear_test(); return
	if test.has("key") and not _bt.get("k", false) and t > 1.0: _bt.k = true; _key(KEY_Y if test.key == "Y" else KEY_T); if test.key == "8": _key(KEY_T); _key(KEY_T)
	if playing and not over and end_t < 0:
		for d2 in herd: if not d2.doe and d2.state < Buck.FLEE and d2.state != Buck.BED and (buck.state >= Buck.FLEE or d2.to_hunter() < buck.to_hunter()): buck = d2
		var d: Vector3 = body.heart() - _eye(); var fl := Vector2(d.x, d.z).length(); var yd := fl / Land.YD
		var want := yd < float(test.get("max", 38)) and land.cover(_eye(), body.heart()) < 0.5 and land.twigs(_eye(), body.heart()) < 0.25 and buck.state < Buck.FLEE and arrows_left > 0
		var near := yd < 65 and buck.state < Buck.FLEE and arrows_left > 0
		var ty := atan2(-d.x, -d.z)
		if near:
			var pin := 0.0
			for i in 5:
				if yd >= Bow.PINS[i]: pin = bow.pin_ang[i] + (bow.pin_ang[mini(i + 1, 4)] - bow.pin_ang[i]) * clampf((yd - Bow.PINS[i]) / 10.0, 0, 1)
			if yd < 20: pin = bow.pin_ang[0]
			# turn slowly while he's coming, draw only when his head is down, hidden or turned away
			var tp := atan2(d.y, fl) - pin; var k := _sens()
			var sp := deg_to_rad(9 if bow.pull < 1 else 20) * get_process_delta_time()
			turn = Vector2(-clampf(angle_difference(yaw, ty), -sp, sp), -clampf(tp - pit, -sp, sp)) / k
			var away := absf(angle_difference(buck.yaw + body.look, atan2(buck.pos.x, buck.pos.z)))
			var safe: bool = buck.head in ["nibble", "graze", "down"] or away > 1.3 or land.cover(_eye(), body.eyes()) > 0.6
			if want and absf(angle_difference(yaw, ty)) < 0.06 and (safe or bow.pull > 0): _rmb(true)
			if bow.pull >= 1 and hold > 1.2 and absf(angle_difference(yaw, ty)) < 0.004 and off.length() < 0.2:
				if buck.speed > 0.15:
					if not _bt.mert and hold > 3.0: _bt.mert = true; _call("mert", "mert", 71)
				elif buck.speed < 0.02: _loose()
		if not want or hold > 18: _rmb(false)
	elif not playing:
		pass
var _gs := 0
## walks through every rule about what the hands may do and prints any that break
func _gear_test() -> void:
	var say := func(m: String, ok: bool): print(("ok    " if ok else "WRONG ") + m)
	if t < 1 or gear.busy() or gear.blow_t > 0 or (bow.pull > 0 and bow.pull < 1): return
	_gs += 1
	match _gs:
		1: say.call("bow in hand after 1", gear.has_bow); _key(KEY_2)
		3: say.call("grunt tube with the bow", gear.has_bow and gear.tool == "grunt"); _key(KEY_3)
		5: say.call("rangefinder swaps with grunt tube, bow kept", gear.has_bow and gear.tool == "range"); _bt.t = t; _rmb(true)
		7: say.call("draw waits for the hand to be freed, then draws (%.1f s)" % (t - _bt.t), gear.tool == "" and bow.pull >= 1.0); _bt.c = call_cd; _key(KEY_2); _key(KEY_3); _key(KEY_4); _key(KEY_5); _key(KEY_1)
		9: say.call("nothing can be reached at full draw", gear.tool == "" and gear.has_bow and not gear.busy() and bow.pull >= 1.0); call_cd = 0; _key(KEY_E)
		11: say.call("mert works at full draw", call_cd > 1.0 and bow.pull >= 1.0); say.call("no zoom at full draw (%.1f)" % cam.fov, absf(cam.fov - cfg.view) < 0.1); _rmb(false)
		90: _bt.t = t; _key(KEY_4)
		92: say.call("binoculars hang the bow up first (%.1f s)" % (t - _bt.t), not gear.has_bow and gear.tool == "binos"); _bt.t = t; _key(KEY_1)
		94: say.call("back to the bow puts the binoculars away (%.1f s)" % (t - _bt.t), gear.has_bow and gear.tool == ""); _key(KEY_1)
		96: say.call("bow back on the hook", not gear.has_bow); _bt.t = t; get_tree().quit()
## Clicks through the save pages the way a player would
func _saves_test() -> void:
	var texts := func() -> String: return " | ".join(panel.find_children("*", "Label", true, false).map(func(l): return l.text) + panel.find_children("*", "Button", true, false).map(func(b): return "[%s]" % b.text))
	var click := func(s: String, nth := 0) -> void:
		var bs: Array = panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(s) and not b.disabled); print("  click ", s, "" if bs.size() > nth else "   WRONG: not there"); if bs.size() > nth: bs[nth].pressed.emit()
	var choose := func(i: int) -> void: var o: OptionButton = panel.find_children("*", "OptionButton", true, false).filter(func(q): return q.get_item_text(1).begins_with("On") and q.get_item_count() == 2 and (q.get_item_text(1) in ["On", "On for this save"]))[0]; o.select(i); o.item_selected.emit(i)
	var state := func(w: String) -> void: print("%s: slot %d '%s' day %d taken %d fast %s ever %s  files %s" % [w, season.slot, season.title, season.day, season.taken.size(), season.fast, season.fast_ever, season.all()])
	_menu(); state.call("start"); print(texts.call())
	if season.slot == 0: click.call("Start"); print(texts.call()); click.call("Start"); state.call("made the first save"); click.call("Back")
	click.call("Saves"); print(texts.call()); click.call("New save"); var e: LineEdit = panel.find_children("*", "LineEdit", true, false)[0]; e.text = "No shortcuts"; click.call("Create it"); state.call("new save")
	_begin(); _key(KEY_Z); Input.flush_buffered_events(); print("Z allowed: ", waiting); season.day = 4; season.marks.append([0, .5, .5]); over = true; _end_card(); state.call("after a hunt"); _menu()
	click.call("Settings"); choose.call(1); print(texts.call()); click.call("Leave it off"); state.call("left off"); choose.call(1); click.call("Turn it on"); state.call("turned on"); choose.call(0); state.call("off again"); choose.call(1); state.call("on again, no question asked")
	_begin(); _key(KEY_Z); Input.flush_buffered_events(); print("Z allowed: ", waiting); over = true; _end_card(); _menu(); click.call("Saves"); print(texts.call()); click.call("Play"); state.call("switched"); print("marks here ", season.marks.size())
	click.call("Saves"); click.call("Delete", 1); state.call("one click"); click.call("Sure?"); state.call("deleted"); print(texts.call())
	for w in [["plain", 0], ["Shift", KEY_SHIFT], ["Ctrl", KEY_CTRL], ["both", -1]]:
		cfg.start = 0; test["walk"] = "1"; _begin(); test.erase("walk"); mode = "ground"
		var press := func(k: int, down: bool) -> void: var ev := InputEventKey.new(); ev.keycode = k; ev.physical_keycode = k; ev.pressed = down; Input.parse_input_event(ev)
		var ks: Array = [KEY_W] + ([] if w[1] == 0 else ([w[1]] if w[1] > 0 else [KEY_SHIFT, KEY_CTRL])); for k in ks: press.call(k, true)
		Input.flush_buffered_events(); for i in 60: _process(0.0166)
		var p0 := feet; var t0 := t; for i in 240: _process(0.0166)
		print("%s: %.2f m/s, eye %.2f m up, in motion %.2f" % [w[0], feet.distance_to(p0) / (t - t0), _eye().y - land.height(feet.x, feet.y), motion]); for k in ks: press.call(k, false)
		Input.flush_buffered_events(); _end_card(); _menu()
	# holding something on the way out
	for w in ["grunt", "compass", "binos", "powder", "range"]:
		_begin(); gear.has_bow = false; gear.tool = w; gear.shown[w] = 1.0; gear.use = 1.0; gear.draw_models(); var had := gear.models.values().any(func(m): return m.visible); _end_card(); var a2 := gear.models.values().any(func(m): return m.visible); _menu(); print("%s in hand %s, on the end card %s, on the start screen %s, bow %s" % [w, had, a2, gear.models.values().any(func(m): return m.visible), bow.visible])
	get_tree().quit()
## One chase after another, and what came of each
var _ch := {"n": 0, "log": []}
func _chase_test() -> void:
	speed = 4; var pair := herd.filter(func(d): return d.state == Buck.CHASE); var n := int(test.chase)
	if pair.is_empty():
		if _ch.has("he"): var a: Buck = _ch.he; var b: Buck = _ch.she; print("%2d  %-14s in view %3.0f s  closest he %3.0f she %3.0f yd  top speed %.1f  widest gap %2.0f  still inside 40 yd %3.0f s  | he: %s %s | she: %s %s" % [_ch.n, a.who, _ch.sec, a.closest, b.closest, _ch.top, _ch.gap, _ch.shot, Buck.NAMES[a.state], a.spook_reason, Buck.NAMES[b.state], b.spook_reason + (" STOPPED" if a._stops > 0 else "")]); _ch.erase("he")
		if _ch.n >= n: get_tree().quit(); return
		for d in herd: d.body.queue_free()
		herd.clear(); _ch.n += 1; t = 60.0; if _start_chase(): _ch.he = herd[-2]; _ch.she = herd[-1]; if _ch.he.doe or not _ch.she.doe: print("WRONG pair")
		_ch.erase("m"); _ch.erase("d"); _ch.sec = 0.0; _ch.top = 0.0; _ch.gap = 0.0; _ch.shot = 0.0; return
	var a2: Buck = _ch.he; var b2: Buck = _ch.she; var st := 0.0166 * speed; if a2.to_hunter() < 90.0: _ch.sec += st
	if test.has("dbg") and b2.state == Buck.CHASE and a2._here().distance_to(b2._here()) > 45.0 and t > _ch.get("d", 0.0): _ch.d = t + 6.0; print("   dbg #%d t %.0f %s at %s v%.1f want %.1f goal %s halt %.1f depth %.2f trunks %d crumbs %d | she %s v%.1f leg %d" % [_ch.n, t, Buck.NAMES[a2.state], a2._here().round(), a2.speed, a2.want_speed, a2.goal.round(), a2.halt, land.depth(a2.pos.x, a2.pos.z), land.near_trunks(a2._here(), 3.0).size(), b2.crumbs.size(), b2._here().round(), b2.speed, b2.leg])
	_ch.top = maxf(_ch.top, maxf(a2.speed, b2.speed)); _ch.gap = maxf(_ch.gap, a2._here().distance_to(b2._here())) if b2.state == Buck.CHASE else _ch.gap
	if a2.to_hunter() < 36.0 and a2.speed < 1.6: _ch.shot += st
	if test.has("shootone") and a2.state == Buck.CHASE and b2.state == Buck.CHASE and a2.to_hunter() < 40.0: (b2 if test.shootone == "doe" else a2).struck({"organs": {"lungL": 5, "lungR": 5}})
	if test.has("mert") and a2.state == Buck.CHASE and a2.to_hunter() < 36.0 and t > _ch.get("m", 0.0): _ch.m = t + 45.0; a2.hear(cam.global_position, 71.0, "mert"); b2.hear(cam.global_position, 71.0, "mert")
func _at_draw(near_: bool) -> void:
	var fa := feet + Vector2(-sin(yaw), -cos(yaw)) * 36.6; _add_deer(ears, {"who": "x", "kin": season._buck(4), "day": 9, "rut": 1.0}); var ab: Buck = herd[-1]; var ap := Vector3(fa.x, land.height(fa.x, fa.y), fa.y)
	for i in 60: ab.body.pose(0.02, ap, yaw + PI / 2, 0.0, "up", 0.0, 0, false, 0)
	ab.body.visible = true; ab.body.dress(true); var hc: Vector3 = ab.body.heart(); pit = atan2(hc.y - _eye().y, 36.6); cam.rotation = Vector3(pit, yaw, 0)
	gear.has_bow = true; gear.shown.bow = 1.0; bow.low = 0.0; bow.visible = true; bow.nocked = true; bow.pull = 0.86 if near_ else 1.0; off = Vector2(0.10, -0.06); bow.float_px = off * deg_to_rad(1); playing = true; paused = true; over = false; hud.visible = true; _rig_scale(); hud.queue_redraw()
## How long each part of the picture takes on this machine. Same views every time, one thing changed at a time
func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; var vp := get_viewport(); var rid := vp.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); hud.visible = false; bow.visible = false; var say := func(s: String) -> void: print(s); if logf: logf.store_line(s); logf.flush()
	_open_log(); if logf: logf.seek_end()
	var n_frames := int(test.get("frames", "90")); var warm := int(test.get("warm", "45"))
	say.call("==== PERFORMANCE v%s  %s  window %s  3D %s  cpu %s x%d" % [VERSION, RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), vp.get_visible_rect().size, OS.get_processor_name(), OS.get_processor_count()])
	var msg := Label.new(); msg.text = "Testing the graphics. Leave it alone for about two minutes, and the game will start again by itself."; msg.add_theme_font_override("font", body_font); msg.add_theme_font_size_override("font_size", 24); msg.position = Vector2(60, 50); ui.add_child(msg)
	var S := scenery; S.cover = 0.2; S.haze = 0.8; var sun: DirectionalLight3D = S.sun; var env: Environment = S.env
	var plant := func(lean_: bool) -> void:
		S.lean_shadows = lean_; for k in S.live: (S.live[k] as Array).map(func(n): n.queue_free())
		S.live.clear(); S._last = Vector2(1e9, 0); S.follow(cam.global_position, true)
	var base := func() -> void: S.ease_ = 0; S._q = 2; S.quality(2, vp); sun.shadow_enabled = true; sun.directional_shadow_blend_splits = true; for c in S.carpets: c[2].cast_shadow = 0; c[2].visible = true
	var cases := [["High, as it is now", func(): pass], ["no shadows at all", func(): sun.shadow_enabled = false], ["MSAA off", func(): vp.msaa_3d = Viewport.MSAA_DISABLED], ["no fog volume", func(): env.volumetric_fog_enabled = false], ["no contact shading", func(): env.ssao_enabled = false], ["no reflections", func(): env.ssr_enabled = false], ["no leaves or grass", func(): for c in S.carpets: c[2].visible = false],
		["FSR1 77%", func(): vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; vp.scaling_3d_scale = 0.77], ["half resolution", func(): vp.scaling_3d_scale = 0.5], ["Medium", func(): S.quality(1, vp); S.follow(cam.global_position, true)]]
	if test.has("only"): cases = cases.filter(func(c): return cases.find(c) < int(test.only))
	for spot in [["woods, sun up", Vector3(-20, 0, 10), 1.2, 0.15, true], ["from the stand", Vector3(1, 5, 1), -PI / 2, 0.15, true], ["dark morning", Vector3(-20, 0, 10), 1.2, 1.3, true]]:
		var p: Vector3 = spot[1]; cam.position = Vector3(p.x, land.height(p.x, p.z) + 1.64 + p.y, p.z); cam.rotation = Vector3(-0.08, spot[2], 0); cam.fov = 60; base.call(); S.time_of_day(spot[3], spot[4]); S.follow(cam.position, true); say.call("  %s, %s" % [land.id, spot[0]])
		for c in cases:
			base.call(); (c[1] as Callable).call(); for i in warm: await get_tree().process_frame
			var g_ := 0.0; var cp := 0.0; var t0 := Time.get_ticks_usec()
			for i in n_frames: await get_tree().process_frame; g_ += RenderingServer.viewport_get_measured_render_time_gpu(rid); cp += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n_frames
			say.call("    %-22s %5.0f fps  %5.2f ms  gpu %5.2f  cpu %5.2f   seen %.2fM/%d  shadow %.2fM/%d" % [c[0], 1000.0 / ms, ms, g_ / n_frames, cp / n_frames, RenderingServer.viewport_get_render_info(rid, 0, 1) / 1e6, RenderingServer.viewport_get_render_info(rid, 0, 2), RenderingServer.viewport_get_render_info(rid, 1, 1) / 1e6, RenderingServer.viewport_get_render_info(rid, 1, 2)])
			if c[0] == "old detailed shadows": plant.call(true)
	say.call("==== PERFORMANCE done")
	if test.has("back"): OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()
## Mornings, evenings, tags, scores, a new season and the headlamp key
func _days_test() -> void:
	test["season"] = "1"; test["cfg-go"] = "1"; var S = season; S.slot = 0; S.load_(); S.use(land.id); _open_season()
	var st := func(w: String) -> void: print("%-26s day %d hunts %d clock %s go %s  tags %d/%d  score %s" % [w, S.day, S.hunts, cams.clock(S.clock) if S.clock > 0 else "-", cams.clock(int(cfg.go)), S.left(false), S.left(true), S.inches(S.total(S.taken, S.does))])
	var out := func(go: float, stay: float, w: String) -> void: cfg.go = go; new_hunt(3); t = stay * SIT / 105.0; print("   %s %d %s wind %d" % [weather, day_temp, "wet" if wet else "dry", air.from_deg]); hurt = null; _after(); st.call(w)
	st.call("fresh"); out.call(330.0, 200.0, "morning 5:30 to 8:50"); out.call(float(cfg.go), 140.0, "then an evening"); out.call(330.0, 3.0, "left after 3 min"); out.call(float(cfg.go), 30.0, "again for 30 min"); out.call(900.0, 200.0, "evening"); out.call(900.0, 640.0, "sat out the night")
	var before: Array = S.bucks.map(func(b): return b.rack); print("bucks ", before)
	for r in ["wide", "eight", "spike"]:
		new_hunt(5); var b = null; for q in S.bucks: if q.rack == r: b = q
		if b == null: b = S._kind(r, {"six": 2, "fork": 1, "eight": 3, "ten": 4, "wide": 5, "spike": 1}[r]); S.bucks.append(b)
		_add_deer(null, {"who": S.label(b), "rack": r, "info": b, "kin": b}); hurt = herd[-1]; hurt.state = Buck.DOWN; hurt.hit = {"kind": "lungs", "fatal": "lungs"}; mode = "ground"; feet = Vector2(hurt.pos.x, hurt.pos.z); print("   ", _reach()); _act(); print("   ", result()); _after(); st.call("shot the " + r); var sh: Dictionary = S.sheet(b); print("   net %s gross %s pts %d size %.3f" % [S.inches(sh.net), S.inches(sh.gross), sh.points, S.size(b)])
	print("bucks left ", S.bucks.map(func(b): return b.rack)); S.day = 27; S.clock = 0; out.call(900.0, 100.0, "last evening"); print("closed ", S.closed()); S.next_year(); st.call("next season"); print("bucks ", S.bucks.map(func(b): return "%s %d" % [b.rack, b.age]), " past ", S.past.map(func(p): return [p.year, p.score]))
	# an old save, from before any of this
	var f := FileAccess.open(S.file(1), FileAccess.WRITE); f.store_string(JSON.stringify({"day": 9, "exp": 0.3, "bucks": [{"rack": "ten", "age": 4, "bold": 0.5, "wary": 0.2, "bed": 1, "scares": 0, "away_until": 0, "avoid": {}, "seen": 2, "last_seen": 7}], "taken": [{"rack": "six", "age": 2, "yd": 20, "how": "lungs", "day": 3}, {"rack": "fork", "age": 1, "yd": 25, "how": "heart", "day": 5}], "place": "farm"})); f.close()
	S.slot = 1; S.load_(); st.call("old save"); S.save(); S.load_(); st.call("saved and read back"); _score_page(); _menu(); trip = true; _menu(); DirAccess.remove_absolute(S.file(1))
	playing = true; paused = false; over = false; _lamp(0); var L := func(w: String) -> void: _key(KEY_L); Input.flush_buffered_events(); print("lamp %-22s %d" % [w, lamp_mode])
	L.call("L"); L.call("L again at once"); L.call("L"); L.call("L"); _lamp_at -= 5200; L.call("L after 5.2 s in red"); playing = false
	ears.woods_meta = {"dry": 1}; for d in [20, 40, 60, 80, 100, 130]: print("steps at %3d yd: %.0f dB, was %.0f" % [d, -8.5 - ears._lost("dry", d * Land.YD), -8.5 - ears._lost("x", d * Land.YD)])
	get_tree().quit()
## A whole day in the stand, reported every half hour
var _dp := -1
func _day_test() -> void:
	speed = 12; waiting = false; var k := int(minute() / 30.0)
	if k != _dp: _dp = k; print("%s  dusk %.2f across %.2f light %.2f %.0fF am %s  chill %.2f squirrels %d  %s" % [cams.clock(int(minute())), _dusk(), _across(), light, temp, am, chill, squirrels.size(), "  ".join(herd.map(func(d): return "%s:%s%s %d" % [d.who, Buck.NAMES[d.state], "*" if d.early else "", roundi(d.to_hunter() / Land.YD)]))])
## Up and down the ladder holding different things: nothing may be left in the hands while the feet are moving
var _so := 0; var _sp := 0; var _sbad := false
func _stow_test() -> void:
	var hands := gear.has_bow or gear.tool != "" or gear.cur.size() > 0
	if mode == "climb" and climb > 0.02 and climb < 0.98: _sbad = _sbad or hands or bow.visible and bow.low < 0.98; if _so % 2 == 1: _so += 1; _key(KEY_2)
	if mode == "climb" or gear.busy() or gear.blow_t > 0 or t < 1: return
	if _so % 2 == 0:
		if _so > 0 and _so != _sp: _sp = _so; print("%s  %s, got there %s" % ["WRONG" if _sbad or gear.tool != "" or gear.has_bow else "ok   ", ["", "bow and grunt tube", "binoculars", "bow and compass", "bow"][_so / 2], mode]); _sbad = false
		if _so == 8: get_tree().quit(); return
		var want: Array = [["bow", "grunt"], ["binos"], ["bow", "compass"], ["bow"]][_so / 2]
		if gear.has_bow != want.has("bow"): gear.ask("bow"); return
		var tl: String = "" if want[-1] == "bow" else want[-1]
		if gear.tool != tl: gear.ask(tl); return
		_so += 1; if mode == "ground": feet = LADDER
		if _so == 1: _key(KEY_2); _key(KEY_4)          # change your mind halfway: hands still end up empty
		_act()
## walks to a tree with a climber on its back, goes up, pulls up the bow, sits, comes down and packs up
var _cs := 0; var _ct := 0.0; var _ctree := Vector2.ZERO
func _climb_bot() -> void:
	_ct += get_process_delta_time(); var say := func(m: String): print("%6.1f  %s   mode %s  %.1f m up  eye %.1f  deer %d" % [t, m, mode, perch.up, _eye().y - land.height(_eye().x, _eye().z), herd.size()])
	match _cs:
		0:
			var best := 1e9
			for q: Vector3 in land.near_trunks(feet + Vector2(0, -14), 16): if q.z > 0.12 and q.z < 0.3 and feet.distance_to(Vector2(q.x, q.y)) < best: best = feet.distance_to(Vector2(q.x, q.y)); _ctree = Vector2(q.x, q.y)
			say.call("tree is %.0f m away, carrying climber %s" % [best, packed]); _cs = 1; _ct = 0
		1:
			var d := _ctree - feet; yaw = atan2(-d.x, -d.y); _auto_mv = Vector2(0, 1)
			if not _reach().is_empty() and _reach()[0] == "on": _auto_mv = Vector2.ZERO; say.call("at the tree: " + _reach()[1]); _act(); _cs = 2; _ct = 0
			elif _ct > 60: say.call("WRONG never got to a tree"); get_tree().quit()
		2:
			_auto_mv = Vector2(0, 1)
			if float(perch.up) > 5.2 and _pull_ == 0.0: _auto_mv = Vector2.ZERO; say.call("high enough after %.0f s: %s" % [_ct, _reach()[1]]); _act(); _cs = 3; _ct = 0
			elif _ct > 90: say.call("WRONG stuck climbing"); get_tree().quit()
		3:
			_auto_mv = Vector2.ZERO
			if mode == "stand": say.call("bow is up after %.0f s, in hand %s" % [_ct, gear.has_bow]); gear.ask("bow"); _cs = 4; _ct = 0
		4:
			if _ct > 4: say.call("sitting, bow in hand %s, %s" % [gear.has_bow, _reach()[1]]); _act(); _cs = 5; _ct = 0
		5:
			_auto_mv = Vector2(0, -1)
			if float(perch.up) < 0.5 and _pull_ == 0.0: _auto_mv = Vector2.ZERO; say.call("down after %.0f s: %s" % [_ct, _reach()]); _act(); _cs = 6; _ct = 0
			elif _ct > 90: say.call("WRONG stuck coming down"); get_tree().quit()
		6:
			if _ct > 1: say.call("on foot, climber packed %s" % packed); get_tree().quit()

## How a hunt tends to go: sit still in a tree (or walk in first) and count what comes by
func _census(n: int) -> void:
	var tot := {"near60": 0, "near40": 0, "spook_walk": 0, "spook_sit": 0, "hunts_with": 0, "bedded": 0, "jumped": 0}; var yds := []
	for i in n:
		new_hunt(i + 1); var walk: bool = mode == "ground"; var path := PackedVector2Array(); var k := 0.0; var got := false; var st := Vector2(1.0, 2.0)
		if test.has("spot"): st = Vector2(float((test.spot as String).get_slice(",", 0)), float((test.spot as String).get_slice(",", 1))); lean = Vector2.ZERO
		if test.has("spot"): perch = {"tree": st, "r": 0.2, "up": 5.5, "face": 0.0, "own": true}; mode = "ground" if walk else "stand"
		for d in herd: if d.state == Buck.BED and d.route.size() > 0 and land.tight(d.pos.x, d.pos.z) > 0.5: tot.bedded += 1
		var best := 999.0; var nt := 0.0; var end := (lit + SIT if am else (DARK - go_at) * SIT / 105.0) - clock_shift
		while t < end:
			t += 0.05; var dk := _dusk(); light = scenery_light(dk); air.dusk = minf(dk, 1.0); air.strength = 1.9 if mode == "ground" else 1.0; air.step(0.05, _eye() + Vector3(0, -0.4, 0)); var mo := 0.03 if not test.has("fidget") or fmod(t, 25.0) > 1.5 else float(test.fidget)
			if mode == "ground":
				var d := st - feet; mo = 0.75; feet += d.normalized() * 1.25 * 0.05; nt -= 0.05
				if nt <= 0: nt = 0.6; make_noise({"needle": 54.0, "sand": 50.0, "grass": 46.0, "water": 64.0}.get(land.floor_kind(feet.x, feet.y), 50.0 if wet else 60.0) + rng.randf_range(-3, 3), "footsteps")
				if d.length() < 1.0: mode = "stand"
			for d in herd:
				d.light = light; d.upright = 1.0 if mode == "ground" else 0.0; var was := d.state; d.step(0.05, mo)
				if was < Buck.FLEE and d.state == Buck.FLEE: tot["spook_walk" if mode == "ground" else "spook_sit"] += 1
				if mode == "stand" and dk < 1.0 and d.state < Buck.FLEE and d.state != Buck.BED: best = minf(best, d.to_hunter() / Land.YD)
		yds.append(roundi(best)); if best < 60: tot.near60 += 1
		if best < 40: tot.near40 += 1
	yds.sort(); print("%s %s hour %d: %d hunts, %s, closest calm deer in shooting light, median %d yd %s" % [land.id, "morning" if am else "evening", int(go_at), n, tot, yds[yds.size() / 2], yds])
func scenery_light(k: float) -> float: return clampf(lerpf(1.0, 0.2, clampf(k, 0, 1)) - maxf(0, k - 1.0) * 0.4, 0.035, 1)

func _bot_next() -> void:
	var kind: String = hurt.hit.kind if hurt else ("missed" if shots.size() else "no shot"); var r := "%s [%s]" % [result()[0], kind]; _bt.tally[kind + (" tagged" if hurt and hurt.tagged else "")] = _bt.tally.get(kind + (" tagged" if hurt and hurt.tagged else ""), 0) + 1
	print("%d t=%.0f %s  %s %dF chill %.2f  shots %s  herd: %s %s" % [_bn, t, r, weather, temp, chill, shots.map(func(x): return roundi(x.yd)), ", ".join(herd.map(func(d): return "%s %s %.0fyd %s" % [d.who, Buck.NAMES[d.state], d.closest, d.spook_reason])), _wb.log]); _bn += 1; _bt.mert = false; _bt.k = false; _rmb(false); _wb = {"down": false, "lay": 0, "log": []}
	if _bn >= int(test.get("play", 1)): print(_bt.tally); get_tree().quit(); return
	new_hunt(int(test.get("seed", 1)) + _bn); _clear(); playing = true; paused = false; hud.fade = 0

## Keys, tags, weather and smell: the rules that no picture shows
func _rules_test() -> void:
	var ok := func(w: String, b: bool) -> void: print("%s %s" % ["ok   " if b else "WRONG", w])
	K.load_({}); ok.call("two keys do the same thing", K.has(KEY_1) == "bow" and K.has(KEY_B) == "bow" and K.has(-2) == "draw")
	var was: String = K.bind("grunt", 0, KEY_E); ok.call("a taken key moves over", was == "mert" and K.has(KEY_E) == "grunt" and K.now.mert[0] == 0 and K.nm("mert") == "(no key set)")
	K.bind("mert", 1, -8); ok.call("a mouse button works", K.nm("mert") == "Mouse back"); K.load_(JSON.parse_string(JSON.stringify(K.now))); ok.call("they are remembered", K.has(-8) == "mert" and K.has(KEY_E) == "grunt"); K.load_({})
	var S = season; S.fresh(); S.tags = 0; var a: Dictionary = S._kind("spike", 1, 2.1); var b: Dictionary = S._kind("spike", 1, 5.0); var c: Dictionary = S._kind("ten", 4); S.bucks = [a, b, c]
	ok.call("short spike is antlerless, long one isn't", S.antlerless(a) and not S.antlerless(b)); S.tagged(a, 20, "heart"); ok.call("he uses an antlerless tag", S.left(true) == 2 and S.left(false) == 1 and S.does.size() == 1 and S.worth(S.does[0]) == 10.0)
	S.tagged(b, 20, "heart"); var had: float = S.total(S.taken, S.does, S.over); ok.call("long spike uses the buck tag, scored %s" % S.inches(S.net(S.taken[0])), S.left(false) == 0); var q: Dictionary = S.over_limit(c, false, 30, "lungs"); ok.call("one too many takes %s off" % S.inches(S.worth(q)), is_equal_approx(S.total(S.taken, S.does, S.over), had - S.worth(q)))
	S.over_limit(null, true, 12, "heart"); ok.call("a button buck too many takes 10", is_equal_approx(S.total(S.taken, S.does, S.over), had - S.worth(q) - 10.0)); S.next_year(); ok.call("a new season wipes the slate, the old one is kept", S.over.is_empty() and (S.past[-1].over as Array).size() == 2)
	test["season"] = "1"; S.sky = {}; S.clock = 0; var f := _forecast().duplicate(); new_hunt(5); ok.call("the hunt has the weather it was forecast (%s, %d)" % [f.weather, f.temp], weather == f.weather and day_temp == f.temp and wet == f.wet and is_equal_approx(air.speed, f.speed)); test.erase("season")
	cfg.clothes = 0
	for w in [0, 1, 2]:
		cfg.clothes = w; chill = 0; sweat = 0; warm_walk = 0; day_temp = 32; temp = 30; rain = 0; told_cold = 9; var at := [0.0, 0.0]; 
		for i in 1500:
			_body_heat(1.0); if chill > 0.38 and at[0] == 0.0: at[0] = i / 60.0
			if chill > 0.70 and at[1] == 0.0: at[1] = i / 60.0
		print("      30 degrees, %s: stiff after %.1f min, shaking after %.1f, ends at %.2f" % [["light", "medium", "heavy"][w], at[0], at[1], chill])
	pages._bug = {"kind": 1, "title": "Turkeys & snow?", "text": "Add #1: 50% more"}; print("      ", pages.report_url())
	# a noseful of you and nothing else
	for bold in [0.3, 0.6]:
		var ran := 0; var edgy := 0
		for i in 40:
			new_hunt(700 + i); var d := buck; d.state = Buck.FEED; d.boldness = bold; d.info = null; d.alarm = 0.05; d.pos = Vector3(40, land.height(40, 0), 0); d.goal = Vector2(40, 0); d.fed = 999.0; d.air = Noseful.new(land); var far_ := Vector3(-300, 900, 0); d.hunter = func(): return Vector3(70, 60, 0)
			for k in 600: d.pos.x = 40; d.pos.z = 0; d.step(0.1, 0.0); if d.state == Buck.FLEE: ran += 1; break
			edgy += int(d.alarm > 0.25)
		print("      standing in your scent for a minute, boldness %.1f: %d of 40 ran, %d were on edge" % [bold, ran, edgy])
	# where he's hit, and how far he gets
	for hq in [["spine", "spine"], ["heart", "heart"], ["both lungs", "lungs"]]:
		var gone := []; var down := []
		for i in 24:
			new_hunt(800 + i); var d := buck; d.state = Buck.FEED; d.pos = Vector3(30, land.height(30, 0), 0); d.goal = Vector2(60, 0); d.speed = [0.0, 0.8, 8.0][i % 3]; d.hunter = func(): return Vector3(0, 6, 0)
			d.struck({"organs": {"lungL": 1, "lungR": 1} if hq[1] == "lungs" else {hq[1]: true}}); var tt := 0.0
			while tt < 60.0 and (d.dead < 1.0 or d.speed > 0.0): tt += 0.05; d.step(0.05, 0.0)
			gone.append(Vector2(d.pos.x - 30, d.pos.z).length() / Land.YD); down.append(tt)
		gone.sort(); down.sort(); print("      hit in the %s: goes %.0f to %.0f yd, median %.0f, down for good after %.1f to %.1f s" % [hq[0], gone[0], gone[-1], gone[12], down[0], down[-1]])
	var hits := {}; new_hunt(900); var d9 := buck; d9.pos = Vector3(30, land.height(30, 0), 0); d9.yaw = 0.0; d9.body.lie = 0; for i in 60: d9.body.pose(0.05, d9.pos, 0.0, 0.0, "up", 0.0, 0.0, false, 0.0)
	var sk: Skeleton3D = d9.body.skel; var nk0: Vector3 = sk.global_transform * (sk.get_bone_global_pose(d9.body.id.neck1) * (Vector3(0, .858, -.355) - (d9.body.rest.neck1 as Vector3))); var nk1: Vector3 = sk.global_transform * (sk.get_bone_global_pose(d9.body.id.neck1) * (d9.body.rest.neck2 - (d9.body.rest.neck1 as Vector3))); var mid := (nk0 + nk1) / 2.0
	for dy in [0.0, 0.02, 0.06, -0.06]: var h: Dictionary = d9.body.strike(mid + Vector3(-1.2, 0.25 + dy, 0), mid + Vector3(1.2, -0.25 + dy, 0)); hits["neck %+.0f cm" % (dy * 100)] = (h.get("organs", {}) as Dictionary).keys()
	print("      arrows through the neck: ", hits)
class Noseful extends Air:
	func scent_at(_p: Vector3) -> float: return 1.0

## A new save: four cameras in the pack, none hung, and they are the same four on both properties
func _four_cams() -> void:
	season.fresh(); season.place = land.id; _open_season(); var ok := func(w: String, b: bool) -> void: print("%s %s" % ["ok   " if b else "WRONG", w])
	ok.call("new save: none hung, 4 in the pack", season.cams.is_empty() and cams.left() == 4)
	var put := func(n: int) -> String:
		var said := ""; var done := 0
		for r in range(20, 90, 3):
			for a in 24:
				if done >= n: return said
				var q := Vector2.from_angle(TAU * a / 24) * r
				for tr: Vector3 in land.near_trunks(q, 2.0):
					if done >= n: break
					var f := Vector2(tr.x, tr.y) + Vector2(0, tr.z + 0.6); var was: int = season.cams.size(); said = cams.hang(f, 0.0); if season.cams.size() > was or said.begins_with("All"): done += 1
		return said
	print("      ", put.call(3)); ok.call("3 hung, 1 left", season.cams.size() == 3 and cams.left() == 1)
	travel("pocomoke" if land.id == "farm" else "farm"); ok.call("other property: none hung, 1 left", season.cams.is_empty() and cams.left() == 1)
	print("      ", put.call(1)); print("      ", put.call(1)); ok.call("the fifth is refused", season.cams.size() == 1 and cams.left() == 0)
	season.cams.clear(); ok.call("taken down, it is back in the pack", cams.left() == 1)
	cfg.start = 1; cfg.leaves = 1; test["walk"] = "1"; var wets := 0; for i in 40: season.sky = {}; new_hunt(900 + i); wets += int(wet)
	ok.call("an old 'start in the stand' or 'dry leaves' setting does nothing (%d of 40 damp)" % wets, mode == "ground" and wets > 4)

## Draw a few saves' trails so they can be looked at, and check they are sound
func _trail_test() -> void:
	var T := preload("res://scripts/trails.gd"); var dir: String = test.trails; var seen := {}
	for sd in [0, 11, 22, 33]:
		for yr in ([1] if sd in [0, 33] else [1, 2]):
			var t0 := Time.get_ticks_msec(); T.lay(land, sd, yr); var ms := Time.get_ticks_msec() - t0; var im := Image.create(900, 900, false, Image.FORMAT_RGB8); var wet_ := 0; var n := 0; var hits := 0
			for y in 900: for x in 900:
				var wx := (x / 900.0 - 0.5) * land.half * 2; var wz := (y / 900.0 - 0.5) * land.half * 2; var c := Color(0.23, 0.33, 0.20).lerp(Color(0.75, 0.72, 0.5), land.openness(wx, wz)).lerp(Color(0.2, 0.4, 0.6), minf(1.0, land.depth(wx, wz) * 3)); c = c.lerp(Color(0.12, 0.2, 0.1), land.tight(wx, wz) * 0.7); im.set_pixel(x, y, c.lerp(Color(1, 0.75, 0.3), land._px(land.splat, wx, wz).g))
			for r in land.routes:
				for p: Vector2 in r.pts: n += 1; wet_ += int(land.depth(p.x, p.y) > 0.45); hits += int(land.near_trunks(p, 0.5).any(func(t): return Vector2(t.x, t.y).distance_to(p) < t.z))
				for q in [r.pts[0]]: for i in range(-4, 5): for j in range(-4, 5): im.set_pixelv(Vector2i(clampi(int((q.x / land.half + 1) * 450) + i, 0, 899), clampi(int((q.y / land.half + 1) * 450) + j, 0, 899)), Color.RED)
			for i in range(-4, 5): for j in range(-4, 5): im.set_pixel(450 + i, 450 + j, Color.WHITE)
			im.save_png("%s/%s_%d_%d.png" % [dir, land.id, sd, yr]); var yds: Array = land.routes.map(func(r): return roundi(r.yd)); yds.sort(); print("%s save %d season %d: %d trails in %d ms, %d beds, %d of %d steps in deep water, %d through a trunk, nearest the stand %s" % [land.id, sd, yr, land.routes.size(), ms, land.beds.size(), wet_, n, hits, yds.slice(0, 12)])

## How long a calm deer puts up with a hunter who moves: no wind on him, no noise, only what he sees
func _skit() -> void:
	for where in ["stand", "ground"]:
		for yd in [20, 35, 60, 90]:
			for mv in [0.25, 0.5, 0.9]:
				var ran := 0; var looks := 0; var secs := []
				for i in 40:
					new_hunt(500 + i); playing = false; var d := buck; if d.state == Buck.BED: d.state = Buck.TRAVEL
					mode = where; feet = Vector2(40, 0); var r: float = yd * Land.YD; d.pos = Vector3(40 + r, land.height(40 + r, 0), 0); d.route = PackedVector2Array([Vector2(40 + r, 0), Vector2(40 + r, 60)]); d.yaw = 0.0; d.idx = 1; d.moving = false; d.state = Buck.FEED; d.head = "up"; d.alarm = 0.05; d.goal = Vector2(40 + r, 0); d.fed = 99.0; d.light = 0.8; d.upright = 1.0 if where == "ground" else 0.0
					var h := Vector3(40, land.height(40, 0) + (1.6 if where == "ground" else 6.5), 0); var old: Callable = d.hunter; d.hunter = func(): return h
					air.strength = 0.0; var t := 0.0; var noticed := false
					while t < 60.0 and d.state < Buck.FLEE:
						t += 0.05; d.pos.x = 40 + r; d.pos.z = 0.0; d.scent_now = 0.0; d.step(0.05, mv if fmod(t, 10.0) < 1.2 else 0.03); if d.state == Buck.ALERT: noticed = true
					if d.state == Buck.FLEE: ran += 1; secs.append(t)
					if noticed or d.state == Buck.FLEE: looks += 1
					d.hunter = old
				secs.sort(); print("%-6s %2d yd  move %.2f   noticed %2d/40  ran %2d/40  half gone by %s s" % [where, yd, mv, looks, ran, ("%.1f" % secs[secs.size() / 2]) if secs.size() else "-"])

func _probe() -> void:
	new_hunt(5); playing = false; var d := buck; d.state = Buck.TRAVEL; mode = "ground"; feet = Vector2(40, 0); yaw = 0.0
	var run := func(where: Vector2, secs: float) -> String:
		d.pos = Vector3(where.x, land.height(where.x, where.y), where.y); d.yaw = 1.5; d.spot = 0; d.spot_t = 99; fever = 0
		for i in 20: d.body.pose(0.05, d.pos, d.yaw, 0, "up", 0, 0, false, 0)
		cam.position = _eye(); cam.rotation = Vector3(0, yaw, 0); cam.fov = 60; var first := -1.0; var tt := 0.0
		while tt < secs: tt += 0.05; _nerves(0.05); if first < 0 and fever > 0.16: first = tt
		return "heart starts at %s, spotted %.2f, fever %.2f" % ["%.1f s" % first if first > 0 else "never", d.spot, fever]
	print("in the open field, 25 yd ahead: ", run.call(Vector2(40, -23), 12.0)); print("same deer behind you:          ", run.call(Vector2(40, 23), 12.0)); print("off to the side, out of view:  ", run.call(Vector2(63, 0), 12.0))
	feet = Vector2(-60, 0); var hidden := Vector2(-60, -30)
	for k in 60: var q := Vector2(-60 + (k % 9) * 2 - 8, -22 - k * 0.4); if land.cover(_eye(), Vector3(q.x, land.height(q.x, q.y) + 0.8, q.y)) > 0.8: hidden = q; break
	print("behind brush in the woods:     ", run.call(hidden, 12.0), "  cover %.2f" % land.cover(_eye(), d.body.heart()))
	feet = Vector2(fence(0) - 2.0, 0); yaw = -PI / 2
	for i in 60: _walk(Vector2(0, 1), false, 0.05)
	var stopped := feet.x; var pr := _reach(); _act(); for i in 60: _walk(Vector2.ZERO, false, 0.05)
	print("fence at %.2f: walked up to %.2f, prompt %s, after climbing %.2f" % [fence(0), stopped, str(pr), feet.x])
	for n in ["boot", "bootwet", "bootgrass", "dry", "wet", "hop", "jay", "owl", "geese", "drum", "blow"]: ears.play_dir(n, 90, -20, -20)
	get_tree().quit()
## From the stand, how much of each trail can you actually shoot to?
func _lanes() -> void:
	var eye := Vector3(0, land.height(0, 0) + EYE, 0); var seen := {}
	for r in land.routes:
		var open := 0; var some := 0; var bad := 0; var trunk := 0; var n := 0; var gap := 0; var best := 0
		for p: Vector2 in r.pts:
			var d := p.length() / Land.YD; if d > 45 or d < 6: continue
			var v := Vector3(p.x, land.height(p.x, p.y) + 0.72, p.y); n += 1
			if not land.trunk_hit(eye, v).is_empty(): trunk += 1; gap = 0; continue
			var k := land.twigs(eye, v)
			if k < 0.10: open += 1; gap += 1; best = maxi(best, gap)
			else: gap = 0; some += int(k < 0.7); bad += int(k >= 0.7)
		if n > 0 and not seen.has(r.name + str(n)): seen[r.name + str(n)] = 1; print("bed %d %-8s nearest %2.0f yd: %3d spots in range, clear %2d%%, risky %2d%%, thick %2d%%, behind a tree %2d%%, longest clear run %.0f yd" % [r.bed, r.name, r.yd, n, open * 100 / n, some * 100 / n, bad * 100 / n, trunk * 100 / n, best * 1.5 / Land.YD])
	# the same shot with and without the brush, to see how far off it ends up at the deer
	ears.muted = true; var bins := {"clear": [], "risky": [], "thick": []}
	for r in land.routes:
		for p: Vector2 in r.pts:
			var d := p.length() / Land.YD; if d > 40 or d < 12: continue
			var v := Vector3(p.x, land.height(p.x, p.y) + 0.72, p.y); var k := land.twigs(eye, v); var dir := (v - eye).normalized()
			for i in 4:
				var a := {"p": eye, "v": dir * Bow.V0, "from": eye}; var b := a.duplicate(); var t2 := 0.0
				while t2 * Bow.V0 < d * Land.YD:
					t2 += 1.0 / 240; var x := Bow.fly(a.p, a.v, 1.0 / 240); a.v = _through_brush(a, x[0], x[1]); a.p = x[0]; var y := Bow.fly(b.p, b.v, 1.0 / 240); b.p = y[0]; b.v = y[1]
				bins["clear" if k < 0.10 else ("risky" if k < 0.7 else "thick")].append(((a.p as Vector3) - (b.p as Vector3)).cross(dir).length())
	for k in bins: var q: Array = bins[k]; q.sort(); print("%-6s %4d arrows: touched nothing or stayed within 3 in %2d%%, within 8 in %2d%%, worst tenth over %.0f in" % [k, q.size(), q.filter(func(x): return x < 0.076).size() * 100 / maxi(q.size(), 1), q.filter(func(x): return x < 0.2).size() * 100 / maxi(q.size(), 1), q[int(q.size() * 0.9)] / 0.0254 if q else 0.0])
## Moving in the open a long way off: when does she notice, and when does she run?
func _far_look() -> void:
	for yd in [60, 85, 115, 160]:
		for freeze in [false, true]:
			var al := []; var gap := []; var ran := 0
			for i in 20:
				test["sim"] = "1"; new_hunt(300 + i); test.erase("sim"); var d := buck; mode = "ground"; d.state = Buck.TRAVEL; d.moving = false; d.alarm = 0.05; d.pos = Vector3(70, land.height(70, -70), -70); d.light = 1.0; d.upright = 1.0
				d.yaw = PI + rng.randf_range(-1.5, 1.5); feet = Vector2(70, -70 + yd * Land.YD); var tt := 0.0; var a := -1.0
				while tt < 40 and d.state < Buck.FLEE:
					tt += 0.05; d.step(0.05, 0.95 if a < 0 or not freeze else 0.02); d.pos = Vector3(70, land.height(70, -70), -70)
					if a < 0 and d.state == Buck.ALERT: a = tt
				if a > 0: al.append(a)
				if d.state >= Buck.FLEE: ran += 1; gap.append(tt - a)
				d.body.queue_free()
			al.sort(); gap.sort(); print("open field, %3d yd, %s: noticed %2d of 20 after %.1f s, ran %2d, %.1f s after noticing" % [yd, "you freeze when she looks" if freeze else "you keep walking         ", al.size(), al[al.size() / 2] if al else 0.0, ran, gap[gap.size() / 2] if gap else 0.0])
## A deer that ran must still notice you afterwards, and a hit one must end up where you can walk to him
func _after_test(n: int) -> void:
	var jumped := 0; var dist := []; var left := 0; var inside := 0; var far := 0.0; var kinds := {}
	for i in n:
		test["sim"] = "1"; new_hunt(900 + i); test.erase("sim"); var d := buck; mode = "ground"; d.state = Buck.TRAVEL; feet = Vector2(-20, 20); d.pos = Vector3(-50, land.height(-50, 10), 10) if i % 2 == 0 else Vector3(-172, 5, 30); if i % 2: feet = Vector2(-140, 20)
		d.upright = 1.0; d.flee("test"); var tt := 0.0
		while tt < 400 and d.state != Buck.GONE: tt += 0.05; d.step(0.05, 0)
		var b := d.busts; tt = 0
		while tt < 400 and d.busts == b and not d.left_farm:
			tt += 0.05; air.strength = 1.9; air.step(0.05, _eye()); var to := Vector2(d.pos.x, d.pos.z) - feet; feet += to.normalized() * 0.07; d.step(0.05, 0.95)
		if d.busts > b: jumped += 1; dist.append(d.to_hunter() / Land.YD)
		elif d.left_farm: left += 1
		d.body.queue_free()
		test["sim"] = "1"; new_hunt(700 + i); test.erase("sim"); d = buck; var a := i * 1.7; d.pos = Vector3(cos(a) * 160, 0, sin(a) * 160); d.yaw = atan2(-cos(a), -sin(a)); feet = Vector2(cos(a), sin(a)) * 130; mode = "ground"; d.state = Buck.FEED; d.drip = Callable()
		var organs: Dictionary = [{"lungL": 1, "lungR": 1}, {"lungR": 1}, {"liver": 1}, {"gut": 1}, {"heart": 1}][i % 5]; d.struck({"organs": organs}); tt = 0
		while tt < 120 and not d.state in [Buck.DOWN, Buck.LAID, Buck.GONE]: tt += 0.05; d.step(0.05, 0)
		var m := maxf(absf(d.pos.x), absf(d.pos.z)); far = maxf(far, m); inside += int(m < 188.0); kinds[Buck.NAMES[d.state]] = kinds.get(Buck.NAMES[d.state], 0) + 1; d.body.queue_free()
	dist.sort(); print("walked up on a deer that had run: jumped %d of %d, at a median %.0f yd, closest %.0f; left the farm %d" % [jumped, n, dist[dist.size() / 2] if dist else 0.0, dist[0] if dist else 0.0, left]); print("hit near the boundary: %d of %d ended where you can reach, farthest out %.0f of 190 m, %s" % [inside, n, far, kinds])
## Walk up on a deer from different sides of the wind and see when he knows
func _stalk(n: int) -> void:
	for style in ["still 25 yd", "creep crouched", "creep", "walk"]:
		for side in ["downwind of him", "crosswind", "upwind of him"]:
			var al := []; var fl := []; var why := {}; var got := 0
			for i in n:
				test["sim"] = "1"; new_hunt(500 + i); test.erase("sim"); wet = false; var d := buck; mode = "ground"; crouch = 1.0 if style == "creep crouched" else 0.0
				d.pos = Vector3(-60, land.height(-60, 10), 10); d.state = Buck.TRAVEL; d.moving = true; d._new_pace(); d.alarm = 0.05; d.idx = 0
				var best := 1e9
				for k in d.route.size(): var q: float = d.route[k].distance_to(Vector2(-60, 10)); if q < best: best = q; d.idx = k
				d.pos = Vector3(d.route[d.idx].x, 0, d.route[d.idx].y); d.pos.y = land.height(d.pos.x, d.pos.z); d.upright = lerpf(1.0, 0.45, crouch); d.light = 0.9
				var w := air.dir(); var from := {"downwind of him": w, "crosswind": Vector2(-w.y, w.x), "upwind of him": -w}[side] as Vector2; feet = Vector2(d.pos.x, d.pos.z) + from * (23.0 if style.begins_with("still") else 64.0); feet = feet.clamp(Vector2(-185, -185), Vector2(120, 185))
				air.strength = 1.9; var a := -1.0; var sp := {"still 25 yd": 0.0, "creep crouched": 0.29, "creep": 0.42, "walk": 1.4}[style] as float; var tt := 0.0; var st := 0.0; var f := -1.0
				while tt < 200.0:
					tt += 0.05; air.step(0.05, _eye()); var to := Vector2(d.pos.x, d.pos.z) - feet
					if to.length() < 5.0: break
					if sp > 0: feet += to.normalized() * sp * 0.05; st += sp * 0.05
					if st > (0.46 if sp < 1 else 0.74): st = 0; make_noise(63.0 + (-12.6 if sp < 1 else 0.0) + rng.randf_range(-3, 3), "footsteps")
					d.step(0.05, 0.02 if sp == 0 else sp / 1.4 * 0.95 * (1.0 - 0.35 * crouch))
					if a < 0 and d.state == Buck.ALERT: a = d.to_hunter() / Land.YD
					if d.state >= Buck.FLEE: f = d.to_hunter() / Land.YD; why[d.spook_reason] = why.get(d.spook_reason, 0) + 1; break
				if f < 0: got += 1
				else: fl.append(f)
				if a > 0: al.append(a)
				d.body.queue_free()
			al.sort(); fl.sort(); print("%-15s %-16s  alert at %s yd  flees at %s yd  never fled %d%%  %s" % [style, side, "%.0f" % al[al.size() / 2] if al else "-", "%.0f" % fl[fl.size() / 2] if fl else "-", got * 100 / n, why])
func _simulate(n: int) -> void:
	bow.sight_in(); print("pins (deg): ", bow.pin_ang.map(func(x): return snappedf(rad_to_deg(x), 0.01)))
	var tally := {}; var closest := []; var when := []
	var style: String = test.get("style", "still")
	for i in n:
		new_hunt(int(test.get("seed", 1000)) + i); t = 0; var ranged := -1.0; var called := false; var merted := false
		while t < SIT and buck.state != Buck.GONE:
			t += 0.05; air.dusk = t / SIT; buck.light = lerpf(1, .2, t / SIT)
			var m := 0.0
			if style == "fidget": m = 0.9 if fmod(t, 7) < 1.2 else 0.0
			if style == "fidget" and fmod(t, 13) < 0.05: make_noise(50, "cloth")
			air.step(0.05, _eye()); buck.step(0.05, m)
			var yd := buck.to_hunter() / Land.YD
			if style == "grunt" and not called and yd < 85 and buck.state == Buck.TRAVEL: called = buck.state == Buck.TRAVEL; make_noise(78, "grunt")
			if style == "mert" and not merted and yd < 45 and buck.speed > 0.5: merted = true; make_noise(71, "mert")
			if ranged < 0 and yd < 35: ranged = t
			if test.has("path") and i < 6 and fmod(t, 0.5) < 0.05: print("P %d %.2f %.2f %.2f %s %d" % [i, buck.pos.x, buck.pos.z, buck.speed, buck.head, 1 if buck.nib_t > 0 else 0])
		var k: String = buck.spook_reason if buck.spook_reason != "" else Buck.NAMES[buck.state]
		tally[k] = tally.get(k, 0) + 1; closest.append(buck.closest); when.append(ranged)
		if i < int(test.get("show", 0)): print("%s wind %s %.1f wet %s route %s closest %.0f in35yd at %.0fs end %s t=%.0f" % [i, air.label(), air.speed, wet, buck.route_name, buck.closest, ranged, k, t])
	closest.sort(); print(style, " outcomes ", tally, "  closest median %.0f yd, within 30: %d%%, within 45: %d%%" % [closest[n / 2], closest.filter(func(x): return x < 30).size() * 100 / n, closest.filter(func(x): return x < 45).size() * 100 / n])
	var w := when.filter(func(x): return x > 0); w.sort(); if w.size() > 0: print("in 35 yd at (s): min %.0f median %.0f max %.0f" % [w[0], w[w.size() / 2], w[-1]])
	if test.has("table"): _shot_table()

func _shot_table() -> void:
	# aim dead-on with the right pin at a broadside, standing buck; see what his reaction does
	print("yd  mood      hits/40  vital/40  mean drop cm")
	for yd in [15, 20, 30, 40, 50, 60]:
		for md in ["relaxed", "curious", "alert"]:
			var hits := 0; var vit := 0; var drop := 0.0
			for k in 40:
				new_hunt(5000 + k); var b := buck; b.pos = Vector3(30, land.height(30, yd * Land.YD * 0.0), 0)
				b.pos = Vector3(yd * Land.YD, 0, 0); b.pos.y = land.height(b.pos.x, 0); b.yaw = 0; b.speed = 0; b.want_speed = 0; b.timer = 99
				b.state = {"relaxed": Buck.FEED, "curious": Buck.CURIOUS, "alert": Buck.ALERT}[md]; b.moving = false; b._browse = true; b.goal = Vector2(b.pos.x, 0) + Vector2(50, 0); b.alarm = 0.05 if md != "alert" else 0.4
				for q in 60: b.timer = 99; b.step(0.02, 0)
				var aim: Vector3 = body.heart() + Vector3(0, 0.04, 0); var eye := _eye(); var to: Vector3 = aim - eye; var pin := 0.0
				var dist := Vector2(to.x, to.z).length(); var e := atan2(to.y, dist)
				# choose launch so the arrow meets the aim point (a perfect shooter with a perfect range)
				var lo := e - 0.02; var hi := e + 0.06; var v := Vector2(to.x, to.z).normalized()
				for z in 22:
					var m := (lo + hi) / 2; var p := eye - Vector3(0, .1, 0); var vel := Vector3(v.x * cos(m), sin(m), v.y * cos(m)) * Bow.V0
					while Vector2(p.x - eye.x, p.z - eye.z).length() < dist: var r := Bow.fly(p, vel, 0.002); p = r[0]; vel = r[1]
					if p.y < aim.y: lo = m
					else: hi = m
				var p := eye - Vector3(0, .1, 0); var vel := Vector3(v.x * cos(lo), sin(lo), v.y * cos(lo)) * Bow.V0; var tt := 0.0; var ear := eye.distance_to(b.pos) / 343.0; var res := {}; var heard := false
				while tt < 1.0 and res.is_empty() and p.y > -3:
					var r := Bow.fly(p, vel, 1.0 / 240); tt += 1.0 / 240; b.timer = 99
					if tt >= ear and not heard: heard = true; b.hears_shot()
					b.step(1.0 / 240, 0); res = body.strike(p, r[0]); p = r[0]; vel = r[1]
					if Vector2(p.x - eye.x, p.z - eye.z).length() > dist + 1.0: break
				drop += b.duck * 100
				if not res.is_empty():
					hits += 1; b.struck(res)
					if b.hit.fatal != "": vit += 1
			print("%2d  %-8s  %2d       %2d        %.0f" % [yd, md, hits, vit, drop / 40])

func _shots() -> void:
	var dir: String = test.shot; seed(1); var only: String = test.get("only", "")
	var snap := func(n: String): 
		for i in int(test.get("frames", 6)): await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n]); print("saved ", n, "  tris %.1fM  draws %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if only in ["", "menu"]: _menu(); cam.position = Vector3(3, land.height(0, 0) + 7.4, 3); cam.rotation = Vector3(-0.10, -PI / 2 - .15, 0); cam.fov = 60; await snap.call("menu")
	new_hunt(int(test.get("seed", 1002))); _clear(); playing = true; paused = true; hud.fade = 0
	var place := func(x: float, z: float, y: float, st: int, h: String): buck.pos = Vector3(x, land.height(x, z), z); buck.yaw = y; for i in 90: body.pose(0.03, buck.pos, y, 1.0 if st == 1 else 0.0, h, 0.0, 0, false, 0)
	var look := func(yw: float, p: float, f: float, k: float): yaw = yw; pit = p; cam.position = _eye(); cam.rotation = Vector3(p, yw, 0); cam.fov = f; t = k * SIT; light = scenery.time_of_day(k)
	var at := func(f: float, k: float): var d: Vector3 = body.heart() - _eye(); look.call(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()), f, k)
	if only == "halo":
		bow.visible = false; hud.visible = false
		for q in [["near", -18.0, -14.0, 0.2], ["far", -42.0, 10.0, 0.3], ["late", -20.0, 12.0, 0.62], ["fieldd", 32.0, -8.0, 0.5]]:
			place.call(q[1], q[2], -1.4, 1, "walk"); at.call(8.0, q[3]); await snap.call("%s_base" % q[0])
			scenery.env.ssao_enabled = false; await snap.call("%s_nossao" % q[0]); scenery.env.ssao_enabled = true
			scenery.env.volumetric_fog_enabled = false; await snap.call("%s_novol" % q[0]); scenery.env.volumetric_fog_enabled = true
			scenery.env.fog_enabled = false; await snap.call("%s_nofog" % q[0]); scenery.env.fog_enabled = true
			scenery.sun.visible = false; await snap.call("%s_nosun" % q[0]); scenery.sun.visible = true
		get_tree().quit(); return
	if only in ["", "field"]: look.call(-PI / 2, -0.14, 72, 0.05); await snap.call("field")
	if only in ["", "back"]: look.call(2.5, -0.2, 72, 0.2); await snap.call("back")
	if only == "blood":
		bow.visible = false; mode = "ground"; feet = Vector2(-22.5, 6.3)
		for i in 14: trail.drop(Vector3(-23.6 - i * 0.55, 0, 6 + sin(i * 0.3) * 0.5), 0.065 * randf_range(.5, 1.5), Color(.30, .022, .020))
		print("drops ", trail.n, " first at ", trail.mm.get_instance_transform(0).origin, " ground ", land.height(-23.6, 6), " scale ", trail.mm.get_instance_transform(0).basis.get_scale())
		look.call(1.55, -0.62, 60, 0.15); await snap.call("b1"); get_tree().quit(); return
	if only == "cam":
		var c: Dictionary = season.cams[0]; print("camera at %.0f %.0f, %d photos" % [c.x, c.z, c.photos.size()]); mode = "ground"
		feet = Vector2(c.x, c.z) + Vector2(-sin(c.yaw), -cos(c.yaw)) * 1.3; look.call(c.yaw + PI, -0.32, 60, 0.1); await snap.call("cam_on_tree")
		var seen_n := 0; var seen_d := 0; var ph: Array = c.photos
		for p in ph:
			var nt: bool = int(p.min) < 390 or int(p.min) > 1045
			if nt and seen_n > 1 or not nt and seen_d > 0: continue
			if nt: seen_n += 1
			else: seen_d += 1
			var tx: ImageTexture = await cams.develop(c, p); tx.get_image().save_png("%s/photo%d.png" % [dir, seen_n + seen_d])
		_look_photos(c, 0); for i in 14: await get_tree().process_frame
		await snap.call("cam_page"); get_tree().quit(); return
	if only == "spots":                  # --v=name:x,z,yaw,pitch,light[,stand][;...]   what it looks like from anywhere
		get_viewport().disable_3d = true
		for i in 2: await get_tree().process_frame
		get_viewport().disable_3d = false
		if test.has("fast"): scenery.env.volumetric_fog_enabled = false; scenery.env.ssr_enabled = false; scenery.env.ssao_enabled = false; scenery.env.glow_enabled = false; get_viewport().msaa_3d = 0
		bow.visible = false; hud.visible = false; gear.has_bow = false; gear.draw_models(); scenery.cover = float(test.get("cover", "0.3")); scenery.haze = float(test.get("haze", "0.8")); am = test.has("am")
		for q: String in (test.get("v", "") as String).split("/"):
			var nm := q.get_slice(":", 0); var a := q.get_slice(":", 1).split(","); mode = "stand" if a.size() > 5 else "ground"; feet = Vector2(float(a[0]), float(a[1])); look.call(float(a[2]), float(a[3]), float(test.get("fov", "60")), float(a[4])); light = scenery.time_of_day(float(a[4]), am, float(test.get("across", "-1"))); lamp.visible = test.has("lamp"); (view_edge.material as ShaderMaterial).set_shader_parameter("dark", scenery.dim)
			var pre := nm.get_slice("_", 0); gear.has_bow = pre in ["b", "d", "k"]; gear.tool = ""; gear.use = 0.0; bow.visible = false; hud.visible = false; chart.visible = false
			for q2 in gear.shown: gear.shown[q2] = 0.0
			if pre == "r":                 # arrows stuck in the ground 10, 20 and 35 yards out, seen by headlamp
				for ay in [10.0, 20.0, 35.0]: var an := Bow.make_arrow(0.0); add_child(an); var ap: Vector2 = feet + Vector2(-sin(yaw), -cos(yaw)).rotated((ay - 20.0) * 0.006) * ay * Land.YD; an.position = Vector3(ap.x, land.height(ap.x, ap.y) + 0.45, ap.y); an.rotation = Vector3(-0.75, yaw + 0.15, 0)
				if nm.contains("white"): _lamp(2)
				elif nm.contains("red"): _lamp(1)
				else: _lamp(0)
			if pre == "w": RenderingServer.render_loop_enabled = false      # pictures only: nothing is drawn until the deer stands ready
			if pre == "w":                 # one deer in the woods: w_<seed>_<age>_<b buck, d doe, f fawn, t button>_<head>, dist metres off, turned by the last number
				for d9 in herd: d9.body.queue_free()
				herd.clear(); var wq := nm.split("_"); var wr := RandomNumberGenerator.new(); wr.seed = int(wq[1]); var wl: Dictionary = season.Kin.born(wr, wq[3] in ["d", "f"]); var wb := Kit.new_body(); add_child(wb); var wd := {"look": wl, "age": int(wq[2]), "doe": wq[3] in ["d", "f"], "young": wq[3] in ["f", "t"], "button": wq[3] == "t"}; wb.setup(land, wd, 0.85, 9)
				var wp := feet + Vector2(-sin(yaw), -cos(yaw)) * float(test.get("dist", "5")); var wy := yaw + float(a[5]); for i9 in 80: wb.pose(0.05, Vector3(wp.x, land.height(wp.x, wp.y), wp.y), wy, 0.9 if wq[4] == "walk" else 0.0, wq[4], 0.35 * sin(float(wq[1])), 0.0, false, 0.0)
				wb.dress(true); var wc := Vector3(wp.x, land.height(wp.x, wp.y) + 0.78 * wb.sc, wp.y); mode = "ground"; cam.fov = float(test.get("fov", "26")); cam.position = Vector3(feet.x, land.height(feet.x, feet.y) + 1.15, feet.y); cam.look_at(wc); scenery.follow(cam.position, true); print("%s: %s. %s" % [nm, "" if not wl.has("horn") or wd.young else season.Horns.name_of(season.Kin.rack(wl, wd.age)), season.Kin.tell(wl, wd.age if not wd.young else -1)])
				RenderingServer.render_loop_enabled = true; for i9 in int(test.get("frames", "2")): await get_tree().process_frame
				await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; RenderingServer.render_loop_enabled = false; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [test.shot, nm]); print("saved ", nm); wb.queue_free(); continue
			if pre == "t":                 # the foot of the nearest good-sized tree, from dist metres
				var ts: Array = land.near_trunks(feet, 16).filter(func(q): return q.z > 0.12); ts.sort_custom(func(p, q): return Vector2(p.x, p.y).distance_to(feet) < Vector2(q.x, q.y).distance_to(feet)); var tq: Vector3 = ts[int(nm.right(1))]; var ta := float(a[2]); var tc := Vector2(tq.x, tq.y); feet = tc + Vector2.from_angle(ta) * float(test.get("dist", "2.6")); look.call(atan2(-(tc.x - feet.x), -(tc.y - feet.y)), float(a[3]), 60, float(a[4]))
			if pre == "k":
				var bt := Vector3.ZERO; var bd := 1e9
				for tr: Vector3 in land.near_trunks(feet, 14): if tr.z > 0.13 and tr.z < 0.28 and Vector2(tr.x, tr.y).distance_to(feet) < bd: bd = Vector2(tr.x, tr.y).distance_to(feet); bt = tr
				var aw := feet - Vector2(bt.x, bt.y); feet = Vector2(bt.x, bt.y) + aw.normalized() * 0.9; yaw = atan2(-(bt.x - feet.x), -(bt.y - feet.y)); mode = "ground"; packed = true; _act(); perch.up = 5.6; rig_t = 0.0; _show_climber(); mode = "stand"; _mount_hook(); lean = Vector2(-0.12, 0); look.call(yaw, float(a[3]), 60, float(a[4]))
			_clear()
			if pre == "u":                 # the menus
				get_viewport().disable_3d = test.has("flat") and nm != "u_trophy"; if test.has("flat"): RenderingServer.set_default_clear_color(Color(0.16, 0.19, 0.14))
				trip = nm == "u_plan"; _menu(); playing = false
				if nm == "u_maps": _maps_page()
				if nm == "u_settings": pages.settings("General")
				if nm == "u_controls": pages.settings("Controls")
				if nm == "u_report": pages.settings("Report a bug")
				if nm == "u_how": pages.how_to()
				if nm == "u_saves": _saves_page()
				if nm in ["u_photos", "u_seen", "u_trophy"]:
					season.day = 9; season.bucks[1].seen = 2; season.bucks[1].last_seen = 8; season.bucks[1]["last_min"] = 991; season.bucks[4].seen = 1; season.bucks[4].last_seen = 5; season.bucks[4]["last_min"] = 372; season.bucks[4]["last_by"] = "Old field"; var ph9 := {"day": 5, "min": 372, "who": "ten", "x": 20.0, "z": 3.0, "yaw": 1.0, "head": "up", "pulled": true}
					season.cams = [{"id": 1, "name": "Old field", "x": 20.0, "z": -3.0, "yaw": 3.0, "photos": [ph9, ph9], "set": 0}, {"id": 2, "name": "Camera 2", "x": 30.0, "z": -3.0, "yaw": 3.0, "photos": [], "set": 0}]
					if nm == "u_photos": pages.photos()
					elif nm == "u_seen": pages.seen()
					else: season.tagged(season.bucks[4], 27, "lungs"); season.taken[-1].day = 7; pages.trophies(0); for i9 in 3: pages.show_stage(0.05)
				if nm in ["u_score", "u_over", "u_card", "u_menu2", "u_plan2"]:
					season.hunts = 11; season.day = 28 if nm == "u_over" else 9; season.fast_ever = false; season.clock = 660 if nm == "u_plan2" else 0; cfg.go = 900; season.does = [{"yd": 22, "how": "lungs", "day": 6}]; season.taken = []; for q3 in ([["ten", 31, 8], ["six", 18, 4]] if nm != "u_card" else [["eight", 26, 9]]): var b3: Dictionary = season._buck(q3[0], 4 if q3[0] == "ten" else 3); season.tagged(b3, q3[1], "lungs"); season.taken[-1].day = q3[2]
					if nm == "u_score": season.over_limit(season._kind("fork", 1), false, 19, "heart")
					if nm in ["u_score", "u_over"]: _score_page()
					elif nm == "u_card": var v3 := _box(560); _lab(v3, "You got the clean eight.", 36, PAPER); _lab(v3, "26 yards. Through both lungs.", 19); _sheet_lines(v3, season.taken[-1]); _lab(v3, _tag_words(), 17, DIM); _btn(v3, "Hunt tomorrow", _menu, true); _btn(v3, "Scorecard", _score_page); _btn(v3, "Back to the start", _menu)
					else: season.slot = 1; trip = nm == "u_plan2"; _menu(); season.slot = 0
				if nm == "u_new": _new_save()
			else: playing = true
			if pre == "s":                 # beside the first rub, scrape, set of prints or bed laid today
				if sign_.get_child_count() == 0: season.fresh(); sign_.lay(land, 9, season.bucks)
				for ch in sign_.get_children():
					if nm.contains("scrape") and ch.has_meta("scrape"): var c5: Vector2 = ch.get_meta("scrape"); feet = c5 + Vector2.from_angle(float(a[1])) * float(test.get("dist", "2.0")); var d5 := c5 - feet; look.call(atan2(-d5.x, -d5.y), float(a[3]), 60, float(a[4])); if randf() < 0.5: break
					if ch is Decal and (ch.texture_albedo.resource_path as String).contains(nm.get_slice("_", 1)) and ch.modulate.a > 0.50:
						var sp := Vector2(ch.position.x, ch.position.z); var o2 := Vector2(ch.basis.y.x, ch.basis.y.z) if nm.contains("rub") else Vector2(0.3, 1); feet = sp + o2.normalized() * float(test.get("dist", "2.0")); var dv := sp - feet
						if land.near_trunks(feet, 0.6).any(func(tr): return Vector2(tr.x, tr.y).distance_to(feet) < tr.z + 0.3): continue
						look.call(atan2(-dv.x, -dv.y), -0.75 if not nm.contains("rub") else -0.40, 60, float(a[4])); break
			if pre == "o":                 # on a deer trail, looking along it: o_<which trail>:<metres to the side>,<how far along it, 0 to 1>,<turn>,<pitch>,<light>
				var tr9: PackedVector2Array = land.routes[int(nm.get_slice("_", 1)) % land.routes.size()].pts; var k9 := int((tr9.size() - 8) * clampf(float(a[1]), 0.0, 1.0)); var e9 := tr9[k9 + 6] - tr9[k9]
				feet = tr9[k9] + Vector2(e9.y, -e9.x).normalized() * float(a[0]); look.call(atan2(-e9.x, -e9.y) + float(a[2]), float(a[3]), 60, float(a[4]))
			if pre == "z": _show_thing(nm, a, look)
			if pre == "h": gear.has_bow = false; _mount_hook(); hud.visible = false
			if pre in ["b", "k", "d"]: gear.shown.bow = 1.0; bow.low = 0.0; bow.visible = true; bow.nocked = true
			if pre == "c": gear.has_bow = true; gear.shown.bow = 1.0; bow.low = 0.0; bow.visible = true; gear.tool = "compass"; gear.shown.compass = 1.0; gear.use = 0.0 if nm.contains("low") else 1.0
			go_at = 942.0; gear._needle(1.0); gear.card_on = true; for i in 40: gear._needle(0.05)
			_lamp(1 if nm.contains("red") else 2 if nm.contains("white") else 0)
			if pre == "a": _at_draw(nm.contains("near"))
			if pre == "g": gear.tool = "binos"; gear.shown.binos = 1.0
			if pre == "m": season.use(land.id); season.marks = [[0, 0.40, 0.55], [1, 0.62, 0.42], [2, 0.47, 0.36], [3, 0.55, 0.62], [0, 0.565, 0.505, 2, "Old field"]]; season.cams = [{"id": 1, "name": "Creek bend", "photos": []}, {"id": 2, "name": "Old field", "photos": []}]; get_viewport().disable_3d = test.has("flat"); chart.show_map(); hud.visible = true
			if pre == "x":                 # a doe running with a buck behind her
				var fw2 := Vector2(-sin(yaw), -cos(yaw)); var x0 := feet + fw2 * float(test.get("dist", "17")); var hd := yaw + PI / 2 + 0.25; var run := Vector2(-sin(hd), -cos(hd)); var v2 := float(test.get("gait", "7.6"))
				_add_deer(ears, {"who": "chased doe", "doe": true}, 0.82); var dd: Buck = herd[-1]; _add_deer(ears, {"who": "x", "rack": test.get("rack", "eight"), "day": 9, "rut": 1.0}, 0.95); var bb: Buck = herd[-1]
				for z in [[dd, x0 + run * 4.6, 0.0], [bb, x0 - run * 2.6, 0.37]]:
					var pp := Vector3(z[1].x, land.height(z[1].x, z[1].y), z[1].y); for i in int(70 + z[2] * 40): z[0].body.pose(0.02, pp, hd, v2, "walk" if z[0] == dd else "trail", 0.0, 0, false, 0)
					z[0].body.visible = true; z[0].body.dress(true)
			if pre in ["d", "e"]:
				var fw := Vector2(-sin(yaw), -cos(yaw)); var dp := feet + fw * float(test.get("dist", "19")); if mode == "stand": dp = fw * float(test.get("dist", "19"))
				place.call(dp.x, dp.y, yaw + 1.9, 1, "walk"); body.visible = true; body.dress(true)
			gear.draw_models(); _rig_scale()
			sign_._at = Vector3(1e9, 0, 0); sign_.clear_leaves(cam.global_position, scenery.carpet_mats); scenery.follow(cam.global_position, true)
			if test.has("film"):           # a short strip of frames, to see things move
				for i in int(test.film): _shader_wind(1.0, Vector2(0.8, 0.6)); await get_tree().process_frame; get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [dir, nm, i], 0.9)
				continue
			await snap.call(nm); printerr(nm, " nodes ", scenery.live.size())
		get_tree().quit(); return
	if only == "v7":
		bow.visible = false; hud.visible = false; gear.has_bow = false; gear.draw_models(); scenery.cover = 0.3; scenery.haze = 0.8
		var gnd := func(x: float, z: float, yw: float, p: float, k: float): mode = "ground"; feet = Vector2(x, z); look.call(yw, p, 60, k); scenery.follow(cam.global_position)
		var want: PackedStringArray = test.get("v", "abcdefgh").split("")
		if "a" in want: gnd.call(-20, 10, 1.2, -0.10, 0.12); await snap.call("a_woods")
		if "b" in want: gnd.call(-20, 10, 2.6, -0.45, 0.12); await snap.call("b_floor")
		if "c" in want: gnd.call(12, -9, 1.3, -0.08, 0.15); await snap.call("c_edge")
		if "d" in want: gnd.call(40, 5, 1.5, -0.12, 0.12); await snap.call("d_field")
		if "e" in want: mode = "stand"; look.call(-PI / 2, -0.20, 60, 0.12); scenery.follow(cam.global_position); await snap.call("e_stand")
		if "f" in want: mode = "stand"; look.call(1.6, -0.22, 60, 0.12); scenery.follow(cam.global_position); await snap.call("f_behind")
		if "g" in want: gnd.call(-60, 34, 0.4, -0.12, 0.35); await snap.call("g_creek")
		if "h" in want: place.call(-26, 4, -1.9, 1, "walk"); body.dress(true); gnd.call(-19, 10, 0, 0, 0.2); at.call(40, 0.2); await snap.call("h_deer")
		if "i" in want: place.call(8, -9, -1.35, 0, "up"); body.dress(true); scenery.follow(Vector3(8, 0, -5.5)); cam.position = Vector3(8.6, land.height(8, -9) + 1.25, -5.4); cam.look_at(body.heart() + Vector3(0, 0.12, 0)); cam.fov = 36; light = scenery.time_of_day(.15); await snap.call("i_close")
		get_tree().quit(); return
	if only == "v6":
		var gnd := func(x: float, z: float, yw: float, p: float, k: float): mode = "ground"; feet = Vector2(x, z); look.call(yw, p, 60, k)
		season.fresh(); _clear(); _menu(); cam.position = Vector3(3, land.height(0, 0) + 7.4, 3); cam.rotation = Vector3(-0.10, -PI / 2 - .15, 0); cam.fov = 60; await snap.call("menu"); _clear(); playing = true
		gear.has_bow = true; gear.shown.bow = 1.0; bow.low = 0; bow.visible = true; gear.draw_models(); _rig_scale()
		gnd.call(113, 33, 1.25, -0.04, 0.02); await snap.call("lane")
		gnd.call(3.5, 3.5, 0.75, 0.12, 0.1); await snap.call("ladder")
		scenery.cover = 0.97; scenery.haze = 4.5; gnd.call(-20, 10, 1.2, -0.06, 0.3); await snap.call("fog")
		scenery.haze = 2.4; scenery.set_wet(true); scenery.set_rain(0.7); scenery.follow(cam.global_position); look.call(-1.3, -0.05, 60, 0.35); for i in 30: await get_tree().process_frame
		if test.has("few"): scenery.cover = 0.3
		await snap.call("rain"); scenery.set_rain(0); scenery.set_wet(false); scenery.cover = 0.3; scenery.haze = 0.8; bow.visible = false
		for i in 40: trail.drop(Vector3(-24 - i * 0.55, 0, 6 + sin(i * 0.3) * 1.2), 0.065 * randf_range(.5, 1.5), Color(.30, .022, .020))
		gnd.call(-22.5, 6.3, 1.55, -0.62, 0.15); await snap.call("trail")
		place.call(-46, 7, 0.6, 0, "down"); for i in 90: body.pose(0.03, buck.pos, 0.6, 0, "down", 0, 0, false, 1)
		buck.dead = 1; buck.state = Buck.DOWN; hurt = buck; gnd.call(-43.6, 7.6, 1.45, -0.42, 0.15); await snap.call("found")
		night = true; lamp.visible = true; look.call(1.45, -0.35, 60, 1.0); await snap.call("lamp"); lamp.visible = false
		get_tree().quit(); return
	if only == "v5":
		bow.visible = false; gear.has_bow = false; gear.draw_models(); look.call(-1.7, -0.08, 60, 0.1); await snap.call("east"); look.call(0.1, -0.12, 60, 0.1); await snap.call("north"); place.call(3, -16, -1.35, 0, "up"); cam.position = Vector3(3, land.height(3, -16) + 1.0, -11.5); cam.look_at(body.heart()); cam.fov = 34; light = scenery.time_of_day(.1); await snap.call("side"); look.call(-1.5, -0.05, 60, 0.75); await snap.call("eve"); get_tree().quit(); return
	if only == "v4":
		var hands := func(b: bool, tl: String, u: float):
			gear.has_bow = b; gear.tool = tl; gear.use = u
			for q in gear.shown: gear.shown[q] = 0.0
			if b: gear.shown.bow = 1.0
			if tl != "": gear.shown[tl] = 1.0
			bow.low = 0.0 if b else 1.0; bow.visible = b; gear.draw_models()
		hands.call(false, "", 0.0); look.call(1.15, -0.25, 60, 0.12); _rig_scale(); await snap.call("hook")
		hands.call(true, "grunt", 0.0); look.call(-1.2, -0.2, 60, 0.12); _rig_scale(); await snap.call("grunt")
		hands.call(true, "range", 0.3); _rig_scale(); await snap.call("range")
		hands.call(false, "binos", 0.0); _rig_scale(); await snap.call("binos")
		hands.call(true, "", 0.0); bow.pull = 1.0; off = Vector2(0.05, -0.04); bow.float_px = off * deg_to_rad(1)
		place.call(22, 9, 0.1, 0, "nibble"); at.call(60, 0.3); _rig_scale(); await snap.call("peep30")
		off = Vector2(1.1, -0.8); bow.float_px = off * deg_to_rad(1); await snap.call("peep_off")
		off = Vector2(0.05, 0.0); bow.float_px = off * deg_to_rad(1); place.call(-3, -17, -1.5, 1, "walk"); at.call(60, 0.8); _rig_scale(); await snap.call("peep20_late")
		body.nib = 0.8; var bs: Array = land.near_brush(Vector2(-6, -18), 9); var q: Vector2 = bs[0]; place.call(q.x - 1.05, q.y, -PI / 2, 0, "nibble"); bow.pull = 0; bow.visible = false; hud.visible = false; cam.position = Vector3(q.x - 0.7, land.height(q.x, q.y) + 1.2, q.y + 3.6); cam.look_at(body.heart() + Vector3(0.4, 0.1, 0)); cam.fov = 45; await snap.call("nibble")
		get_tree().quit(); return
	if only in ["", "wood2"]: look.call(1.2, -0.22, 72, 0.12); await snap.call("wood2"); look.call(0.2, -0.25, 72, 0.15); await snap.call("wood3")
	if only in ["", "down"]: look.call(-1.2, -1.1, 72, 0.1); await snap.call("down")
	if only in ["", "deer"]: place.call(-3, -17, -1.5, 1, "walk"); at.call(24, 0.2); _rig_scale(); await snap.call("deer")
	if only in ["", "side"]: place.call(3, -16, -1.35, 0, "up"); cam.position = Vector3(3, land.height(3, -16) + 1.0, -11.5); cam.look_at(body.heart()); cam.fov = 34; bow.visible = false; light = scenery.time_of_day(.2); await snap.call("side"); bow.visible = true
	if only in ["", "draw"]: place.call(27, 6, 0.1, 0, "up"); bow.pull = 1.0; at.call(23, 0.3); _rig_scale(); await snap.call("draw"); bow.pull = 0.0; cam.fov = 72; _rig_scale()
	if only in ["", "glass"]: place.call(48, -14, 0.4, 0, "graze"); glass = 1; bow.visible = false; at.call(10.5, 0.4); await snap.call("glass"); glass = 0; bow.visible = true
	if only in ["", "dusk"]: look.call(-1.9, -0.1, 72, 0.88); await snap.call("dusk")
	var near := func(): cam.position = Vector3(3, land.height(3, -16) + 1.1, -11.5); cam.look_at(buck.pos + Vector3(0, .7, 0)); cam.fov = 38; bow.visible = false; light = scenery.time_of_day(.1)
	if only in ["", "run"]:
		for k in 3:
			buck.pos = Vector3(3, land.height(3, -16), -16); body.phase = [0.05, 0.3, 0.7][k]
			for i in 30: body.pose(0.0001, buck.pos, -1.5, 9.0, "up", 0, 0, true, 0); body.tail = 2.4; body.neck = [-0.45, -0.1, 0.42]; body.mv = 1.0
			near.call(); await snap.call("run%d" % k)
	if only in ["", "drop"]:
		place.call(3, -16, -1.35, 0, "up")
		for i in 60: body.pose(0.03, buck.pos, -1.35, 0, "up", 0.6, 0.38, false, 0)
		near.call(); await snap.call("drop")
	if only in ["", "dead"]:
		for i in 90: body.pose(0.03, buck.pos, -1.35, 0, "down", 0, 0, false, 1)
		near.call(); await snap.call("dead")
	if only in ["", "end"]:
		bow.visible = true; buck.hit = {"kind": "lungs"}; shots = [{"yd": 27.0}]; look.call(2.7, -0.15, 72, 0.5); _end_card(); await snap.call("end")
	if only in ["", "puff"]:
		_clear(); playing = true; bow.visible = true; look.call(-1.2, -0.25, 72, 0.15); speed = 8; _puff()
		for i in 40: _air_puffs(0.05)
		await snap.call("puff")
	get_tree().quit()

## pictures only: the things you can put up yourself, where you'd put them. z_<thing>_<anything>:x,z,yaw,pitch,light
func _show_thing(nm: String, a: PackedStringArray, look: Callable) -> void:
	season.slot = 0; var what := nm.get_slice("_", 1); var f := Vector2(-sin(yaw), -cos(yaw))      # slot 0: nothing here is kept
	if what == "tack":                     # a line of them going away from you, facing you
		tacks.list().clear(); var me := feet; var hadd := 0
		for k in range(0, 14):
			var at := me + f * (4.0 + k * 6.0); var best = null; var bd := 5.0
			for q: Vector3 in land.near_trunks(at, 5.0): var d := Vector2(q.x, q.y).distance_to(at); if d < bd and q.z > 0.08 and Vector2(q.x, q.y).distance_to(me) > 2.0: bd = d; best = q
			if best == null: continue
			feet = me; var b := _bark(best, land.height(best.x, best.y) + 1.55); tacks.put(b[0], b[1]); hadd += 1
		if nm.contains("near"): var q: Array = tacks.list()[0]; var o := Vector2(sin(q[3]), cos(q[3])); feet = Vector2(q[0], q[2]) + o * 0.8; look.call(atan2(o.x, o.y), float(a[3]), float(test.get("fov", "60")), float(a[4]))
		print("tacks ", hadd)
	if what in ["rattle", "bleat"]:
		gear.tool = what; gear.shown[what] = 1.0; gear.has_bow = false; gear.use = 1.0 if nm.contains("use") else 0.0; gear.blow_t = 1.2 if nm.contains("use") else -1.0; gear.draw_models()
	if what in ["ladder", "tower", "ground"]:      # one put up near here, seen from outside (front, back, far) or from in it (in)
		season.stands = []; sets.holding = what; var e = null; var me := feet
		for k in 900:
			var r0 := 1.0 + k * 0.05; feet = me + Vector2.from_angle(k * 2.4) * r0; yaw = k * 0.7
			if what == "ladder": var tr: Array = land.near_trunks(feet, 3.0); if tr.is_empty(): continue
			if what == "ladder": var q: Vector3 = land.near_trunks(feet, 3.0)[0]; feet = Vector2(q.x, q.y) + Vector2.from_angle(k * 1.3) * (q.z + 0.6); yaw = atan2(feet.x - q.x, feet.y - q.y)
			e = sets.fits(what, feet, yaw); if e is Dictionary: break
		if not e is Dictionary: print("no room for it: ", e); return
		season.day = 9; sets.put(e); sign_.clear_leaves(Vector3(e.x, 0, e.z) + Vector3(0, 900, 0), scenery.carpet_mats); print(what, " ", e)
		if nm.contains("in"): perch = sets.perch(e); _mount_hook(); mode = "stand"; lean = Vector2.ZERO; gear.has_bow = false; gear.step(0.01, false, false); look.call(-float(e.a) - PI / 2 + float(a[2]), float(a[3]), 75, float(a[4]))
		else:
			var o := Vector2(e.x, e.z) + Vector2.from_angle(float(e.a) + float(a[2])) * (22.0 if nm.contains("far") else 9.0 if what != "ground" else 5.0); feet = o; var d := Vector2(e.x, e.z) - o; look.call(atan2(-d.x, -d.y), float(a[3]), 60, float(a[4]))
	if what == "bike":                     # parked (side, front), or from the saddle (ride)
		bike.at = feet; bike.way = yaw; bike.on = nm.contains("ride"); bike.show_it(); gear.has_bow = false; gear.step(0.01, false, false)
		if nm.contains("ride"): mode = "ride"; bike.get_on(); look.call(yaw, float(a[3]), 75, float(a[4]))
		else: var o := feet + Vector2.from_angle(float(a[2]) + (0.0 if nm.contains("side") else 1.2)) * 2.3; var d := feet - o; feet = o; look.call(atan2(-d.x, -d.y), float(a[3]), 60, float(a[4]))
	if what == "mock":                     # one you raked yourself, or one a buck has taken over
		season.day = 5; season.mocks.clear(); var tries := []; for tr: Vector3 in land.saplings(feet, 22.0): for y in 8: tries.append([Vector2(tr.x, tr.y), TAU * y / 8.0])
		for tq: Array in tries:
			feet = tq[0] + Vector2.from_angle(tq[1]) * 1.6; var at = mocks.spot(feet, atan2(tq[0].x - feet.x, tq[0].y - feet.y) + PI)
			if at is String: continue
			mocks.make(at, rng); var m: Dictionary = season.mocks[-1]; if nm.contains("kept"): m.by = "x"; m.fresh = 5
			if nm.contains("old"): m.fresh = 3
			sign_.lay(land, season.day, season.bucks); var d: Vector2 = at[0] - feet; feet = at[0] - d.normalized().rotated(0.5) * 2.4; d = at[0] - feet; look.call(atan2(-d.x, -d.y), float(a[3]), 60, float(a[4])); break

## testing only: an old save opened, every page looked at, saved and opened again
func _open_old() -> void:
	for again in 2:
		season.slot = 1; season.load_(); season.use(land.id); _open_season(); print("day ", season.day, " tags ", season.tags, " hunts ", season.hunts, " cams ", season.cams.size(), " does ", season.ladies.size())
		for b in season.bucks: print("  ", b.id, "  ", season.label(b), "  age ", b.age, "  seen ", b.seen, "  ", season.sheet(b).gross)
		for q in season.cams:
			for ph in q.photos: if q.photos.find(ph) < 4: print("  photo ", ph.who, " ", cams.sort_of(str(ph.who)))
		for k in season.taken: print("  taken ", k)
		pages.score(); pages.seen(); pages.photos(); season.save()
