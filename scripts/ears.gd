class_name Ears
extends Node
## Plays sounds the way a head hears them. Each positioned sound is stored pre-filtered for
## 24 directions (KEMAR head measurements), so front, back and sides really differ in headphones.
var bank: PackedByteArray
var meta := {}
var sr := 32000
var cache := {}
var pool: Array[AudioStreamPlayer] = []
var own: Array[AudioStreamPlayer] = []
var queue: Array = []
var cam: Node3D
var muted := false
## Distance in the woods is more than quiet. The trees and leaves soak up the crisp top of a sound, and past thirty
## yards or so most of what reaches you has already bounced off trunks. "woods" holds that bounced part for each sound.
var woods: PackedByteArray; var woods_meta := {}; var woods_sr := 16000
var land                          # fields give back far less than timber
const TIERS := [[17.0, 20000.0, 0.0], [27.0, 9000.0, -0.6], [38.0, 6500.0, -1.0], [52.0, 5000.0, -1.7], [70.0, 3900.0, -2.6], [95.0, 3000.0, -2.4], [130.0, 2300.0, -2.2], [400.0, 1700.0, -2.0]]      # out to this far, cut above this, made up by this much
signal noticed(name: String, pos: Vector3)      # loud enough to hear over the wind
var floor_db := -31.0
var loops := {}
var rng := RandomNumberGenerator.new()
const BUS := ["Near", "Mid", "Far", "Deep"]
const BIRDS := ["crow", "chick", "jay", "drum", "geese", "owl", "cardinal", "wren", "turkey", "woodduck"]      # never stop the clock for these

func _ready() -> void:
	bank = FileAccess.get_file_as_bytes("res://snd/bank.bin")
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://snd/bank.json"))
	meta = j.sounds; sr = int(j.sr)
	woods = FileAccess.get_file_as_bytes("res://snd/woods.bin"); var wj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://snd/woods.json")); woods_meta = wj.sounds; woods_sr = int(wj.sr)
	for i in TIERS.size():
		var b := AudioServer.bus_count; AudioServer.add_bus(b); AudioServer.set_bus_name(b, "Woods%d" % i)
		if i == 0: continue
		var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = TIERS[i][1]; f.resonance = 0.55; f.db = AudioEffectFilter.FILTER_6DB; AudioServer.add_bus_effect(b, f)
	for i in 4:
		var b := AudioServer.bus_count
		AudioServer.add_bus(b); AudioServer.set_bus_name(b, BUS[i])
		if i > 0:
			var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = [0, 9000, 7000, 4800][i]; f.resonance = 0.3
			AudioServer.add_bus_effect(b, f)
			var r := AudioEffectReverb.new(); r.room_size = 0.55; r.damping = 0.8; r.wet = [0, 0.015, 0.03, 0.05][i]; r.dry = 1.0; r.spread = 1.0; r.predelay_msec = 35; r.hipass = 0.2
			AudioServer.add_bus_effect(b, r)
	var lim := AudioEffectHardLimiter.new(); lim.pre_gain_db = 5.0; lim.ceiling_db = -0.5; AudioServer.add_bus_effect(0, lim)
	for i in 72:
		var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new(); add_child(p); own.append(p)
	for l in ["air", "wind_low", "wind_leaf", "rain", "night", "dawn", "bike_hum", "bike_roll"]:
		var s: AudioStreamWAV = load("res://snd/%s.wav" % l); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 8
		var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -80; add_child(p); p.play(rng.randf() * 15.0); loops[l] = p

func _clip(name: String, v: int, e: int, a: int) -> AudioStreamWAV:
	var k := "%s%d_%d_%d" % [name, v, e, a]
	if cache.has(k): return cache[k]
	var m: Dictionary = meta[name]; var sz := int(m.sz)
	var o := int(m.off) + ((v * (m.els as Array).size() + e) * int(m.naz) + a) * sz
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_QOA; s.stereo = true; s.mix_rate = sr; s.data = bank.slice(o, o + sz)
	if cache.size() > 1500: cache.clear()
	cache[k] = s; return s

## How much is lost on the way. Things on the ground fade faster still: leaves, brush and the lie of the land swallow a footstep
func _lost(n: String, d: float) -> float: return 20.0 * log(maxf(d, 2.5) / 10.0) / log(10.0) + 0.055 * d + (0.16 * maxf(0.0, d - 26.0) if woods_meta.has(n) and not n in ["blow", "wood"] else 0.0)
## db = loudness at 10 m. Farther means quieter, duller and later.
func at(name: String, pos: Vector3, db := 0.0, wait := 0.0) -> void:
	if muted or cam == null: return
	var d := cam.global_position.distance_to(pos)
	if d > 260: return
	if not name in BIRDS and db - (11.0 if name == "needle" else 0.0) - _lost(name, d) > floor_db: noticed.emit(name, pos)
	queue.append({"n": name, "p": pos, "db": db, "t": d / 343.0 + wait})

func _process(dt: float) -> void:
	for k in range(tails.size() - 1, -1, -1):
		var q: Array = tails[k]; var p: AudioStreamPlayer = q[0]
		if not p.playing or p.stream != q[2]: tails.remove_at(k); continue
		q[1] -= 42.0 * dt; p.volume_db = q[1]
	var i := 0
	while i < queue.size():
		queue[i].t -= dt
		if queue[i].t <= 0: _fire(queue[i]); queue.remove_at(i)
		else: i += 1

func _fire(q: Dictionary) -> void:
	var rel: Vector3 = q.p - cam.global_position; var d := maxf(rel.length(), 1.2)
	var fwd := -cam.global_transform.basis.z; var yaw := atan2(fwd.x, -fwd.z)
	if woods_meta.has(q.n):
		_from_afar(q.n, rad_to_deg(atan2(rel.x, -rel.z) - yaw), rad_to_deg(asin(clampf(rel.y / d, -1, 1))), q.db - _lost(q.n, d), d, (land.openness(q.p.x, q.p.z) + land.openness(cam.global_position.x, cam.global_position.z)) * 0.5 if land else 0.0)
		return
	play_dir(q.n, rad_to_deg(atan2(rel.x, -rel.z) - yaw), rad_to_deg(asin(clampf(rel.y / d, -1, 1))), q.db - _lost(q.n, d), 0 if d < 18 else (1 if d < 42 else (2 if d < 85 else 3)))

func _from_afar(name: String, az: float, el: float, db: float, d: float, open: float) -> void:
	var k := 0
	while k < TIERS.size() - 1 and d > TIERS[k][0]: k += 1
	var back := clampf(23.0 * log(d / 46.0) / log(10.0) - 9.0 - 9.0 * open, -40.0, -4.0)      # how the bounced sound compares with the straight one
	var even := -5.0 * log(1.0 + pow(10.0, back / 10.0)) / log(10.0) + float(TIERS[k][2])
	play_dir(name, az, el, db + even, 0, "Woods%d" % k)
	if back < -24.0 or db + back < -56.0: return
	var m: Dictionary = woods_meta[name]; var a := posmod(int(round(az / 360.0 * int(m.naz))), int(m.naz)); var v := rng.randi() % int(m.nv); var key := "~%s%d_%d" % [name, v, a]
	if not cache.has(key):
		var o := int(m.off) + (v * int(m.naz) + a) * int(m.sz); var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_QOA; s.stereo = true; s.mix_rate = woods_sr; s.data = woods.slice(o, o + int(m.sz)); cache[key] = s
	for p in pool:
		if not p.playing: p.stream = cache[key]; p.volume_db = db + even + back + float(m.get("db", 0.0)); p.pitch_scale = rng.randf_range(0.95, 1.05); p.bus = "Woods%d" % mini(k, 5); p.play(); tails.append([p, p.volume_db, p.stream]); return

func play_dir(name: String, az: float, el: float, db: float, bus := 0, on := "") -> void:
	if db < (-46.0 if on != "" else -52.0): return
	var m: Dictionary = meta[name]; db += float(m.get("db", 0.0)); var naz := int(m.naz); var e := 0; var els: Array = m.els
	for k in els.size():
		if absf(els[k] - el) < absf(els[e] - el): e = k
	var a := posmod(int(round(az / 360.0 * naz)), naz)
	for p in pool:
		if not p.playing:
			p.stream = _clip(name, rng.randi() % int(m.nv), e, a); p.volume_db = db + rng.randf_range(-1.5, 1.5); p.pitch_scale = rng.randf_range(0.95, 1.06); p.bus = on if on != "" else BUS[bus]; p.play(); return

func mine(name: String, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	if muted: return null
	for p in own:
		if not p.playing:
			p.stream = load("res://snd/%s.wav" % name); p.volume_db = db; p.pitch_scale = pitch; p.play(); return p
	return null

var tails: Array = []             # the bounced part of a sound dies away quickly: woods are not a hallway
## The bike under you: the motor, and the tyres on the leaves. speed in metres a second, pull 0 to 1
func bike(speed: float, pull: float, dt: float) -> void:
	if muted or not loops.has("bike_hum"): return
	var s := clampf(absf(speed) / 5.0, 0.0, 1.3)
	for q: Array in [["bike_hum", linear_to_db(0.0005 + 0.20 * pull * minf(1.0, s * 3.0)) - 10.0, 0.62 + 0.55 * s], ["bike_roll", linear_to_db(0.0005 + 0.55 * s) - 9.0, 0.80 + 0.25 * s]]: loops[q[0]].volume_db = lerpf(maxf(loops[q[0]].volume_db, -66.0), q[1] if s > 0.01 else -66.0, 1.0 - exp(-dt * 7.0)); loops[q[0]].pitch_scale = q[2]
var rain := 0.0; var night := 0.0; var dawn := 0.0      # the still dark before light, and the birds waking up
func wind(speed: float, dt: float, hush := 0.0) -> void:
	if muted: return
	floor_db = -31.5 + 4.2 * maxf(0, speed - 0.4) + 7.0 * rain
	var s := clampf(speed / 4.0, 0, 1)
	var tgt := {"air": -31.0 - hush, "wind_low": linear_to_db(0.02 + 0.55 * s * s) - 12.0 - hush, "wind_leaf": linear_to_db(0.012 + 0.42 * pow(s, 1.6)) - 14.0 - hush, "rain": linear_to_db(0.0005 + 0.16 * rain) - hush, "night": -32.0 + linear_to_db(maxf(night, 0.001)) - hush, "dawn": -36.0 + linear_to_db(maxf(dawn, 0.001)) - hush}
	for k in tgt: loops[k].volume_db = lerpf(maxf(loops[k].volume_db, -60.0), tgt[k], 1.0 - exp(-dt * 1.4))
