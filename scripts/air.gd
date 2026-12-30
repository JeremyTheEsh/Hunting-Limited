class_name Air
extends RefCounted
## Wind, evening thermals, and the hunter's scent drifting on both.
var land: Land
var from_deg := 270.0           # where the wind comes FROM, compass degrees
var speed := 1.5                # steady part, m/s
var t := 0.0
var dusk := 0.0                 # 0 start of the sit .. 1 dark
var gust := 0.0
var strength := 1.0              # on the ground, brushing through everything, you give off a lot more
var _n := FastNoiseLite.new()
var pp := PackedVector3Array()  # scent puffs: position
var pd := PackedFloat32Array()  # distance each puff has travelled
var _emit := 0.0
var rng := RandomNumberGenerator.new()

func _init(l: Land) -> void:
	land = l; _n.noise_type = FastNoiseLite.TYPE_SIMPLEX; _n.frequency = 1.0

func dir() -> Vector2:          # direction the wind blows TOWARD (x east, z south)
	var a := deg_to_rad(from_deg + 16.0 * _n.get_noise_1d(t * 0.021) * 1.6)
	return Vector2(-sin(a), cos(a))

func now() -> float:            # wind speed right now, with gusts, fading toward dark
	return maxf(0.05, speed * (1.0 + 0.75 * _n.get_noise_1d(500 + t * 0.09)) * lerpf(1.0, 0.55, dusk))

func at(p: Vector3) -> Vector3:
	var g := p.y - land.height(p.x, p.z)
	var shelter := lerpf(0.45, 1.0, clampf(g / 7.0, 0, 1)) if land.openness(p.x, p.z) < 0.5 else lerpf(0.7, 1.0, clampf(g / 4.0, 0, 1))
	var w := dir() * now() * shelter
	var s := -land.slope(p.x, p.z)                       # cooling air slides downhill
	var th := s.limit_length(0.25) * lerpf(1.2, 3.6, dusk) * clampf(1.0 - g / 14.0, 0, 1)
	w += th
	return Vector3(w.x, -0.05 - 0.13 * dusk if g > 0.8 else 0.0, w.y)

var _acc := 0.0
func step(dt: float, src: Vector3) -> void:
	t += dt; _acc += dt
	if _acc < 0.1: return
	dt = _acc; _acc = 0.0
	_emit += dt
	if _emit > 0.7:
		_emit = 0.0; pp.append(src); pd.append(0.0)
	var i := 0
	while i < pp.size():
		var p := pp[i]; var v := at(p)
		var q := p + v * dt + Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()) * 0.22 * sqrt(dt) * sqrt(maxf(now(), 0.2))
		q.y = maxf(q.y, land.height(q.x, q.z) + 0.5)
		pd[i] += maxf(v.length(), 0.12) * dt
		pp[i] = q
		if pd[i] > 230.0 or absf(q.x) > land.lim or absf(q.z) > land.lim:
			pp.remove_at(i); pd.remove_at(i)
		else: i += 1

func scent_at(p: Vector3) -> float:
	var c := 0.0
	for i in pp.size():
		var d := pp[i] - p; var tr := pd[i]
		var sh := 0.5 + 0.09 * tr; var sv := 0.45 + 0.05 * tr
		var r2 := (d.x * d.x + d.z * d.z) / (2 * sh * sh)
		if r2 > 6.0: continue
		c += 1.75 * strength / (sh * sh * sv) * exp(-r2 - d.y * d.y / (2 * sv * sv))
	return c

func label() -> String:
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(from_deg / 45.0)) % 8]
