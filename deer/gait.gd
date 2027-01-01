extends RefCounted
## The walk and the trot, as curves that run unbroken from one stride into the next.
## A walk is four beats: left hind, left fore, right hind, right fore. Quicken it and each forefoot falls back until it lands with the
## opposite hind foot: that is the trot. Phase 0 is the left hind foot coming down. Angles are in degrees.
const D := PI / 180.0
const STANCE := 0.64                              # how much of a walking stride a foot is down
const OFF := [0.24, 0.74, 0.0, 0.5]               # when each foot comes down: left fore, right fore, left hind, right hind
const N := 512

# one leg through one stride, on the ground from 0 to STANCE and swinging from there to 1. hoof: how far it has rolled up onto its toe,
# past: how far the pastern leans, knee: how far the knee is folded
const KEYS := {
	"fore_hoof": [0, -1.6, .035, 0, .10, 0, .28, 0, .42, 1.2, .50, 8, .57, 22, .64, 44, .70, 67, .76, 74, .82, 59, .88, 29, .935, 3, .97, -4],
	"fore_past": [0, -6, .12, -12, .30, -16, .44, -12, .52, -4, .58, 8, .64, 26, .70, 48, .76, 60, .82, 52, .88, 28, .94, 4, .975, -5],
	"fore_knee": [0, 2, .12, 1.7, .30, 1.7, .48, 1.7, .56, 3, .63, 15, .69, 42, .75, 63, .81, 62, .87, 40, .93, 15, .97, 4],
	"hind_hoof": [0, -1.6, .035, 0, .10, 0, .28, 0, .42, 1.5, .50, 9, .57, 23, .64, 42, .70, 57, .76, 54, .82, 37, .88, 15, .935, -1, .97, -4],
	"hind_past": [0, -6, .12, -12, .30, -15, .44, -11, .52, -3, .58, 8, .64, 23, .70, 38, .76, 42, .82, 32, .88, 14, .94, 0, .975, -6],
	# the same legs at a trot: knee up level with the elbow, shin hanging, the foot flicked shut and opened again just before it lands
	"fore_hoof_t": [0, -2, .035, 0, .10, 0, .28, 0, .42, 2, .50, 11, .57, 28, .64, 52, .70, 82, .76, 98, .82, 86, .88, 46, .935, 9, .972, -5],
	"fore_past_t": [0, -8, .12, -20, .30, -27, .44, -19, .52, -6, .58, 10, .64, 31, .70, 61, .76, 78, .82, 70, .88, 38, .94, 6, .975, -7],
	"fore_knee_t": [0, 3, .12, 1.7, .30, 1.7, .48, 1.7, .56, 4, .63, 21, .69, 56, .75, 86, .81, 86, .87, 56, .93, 20, .97, 5],
	"hind_hoof_t": [0, -2, .035, 0, .10, 0, .28, 0, .42, 3, .50, 13, .57, 31, .64, 54, .70, 74, .76, 76, .82, 58, .88, 27, .935, 2, .972, -5],
	"hind_past_t": [0, -8, .12, -18, .30, -24, .44, -16, .52, -4, .58, 10, .64, 29, .70, 52, .76, 60, .82, 48, .88, 23, .94, 2, .975, -7],
}
static var _t := {}
static var _lock := Mutex.new()
## One of the curves above as a table of N + 1 steps
static func table(name: String) -> PackedFloat32Array:
	_lock.lock()
	if not _t.has(name): _t[name] = _loop(KEYS[name])
	var o: PackedFloat32Array = _t[name]; _lock.unlock(); return o

# a smooth closed curve through [phase, value, phase, value ...]: speed and acceleration both carry over the join
static func _loop(keys: Array) -> PackedFloat32Array:
	var n := keys.size() / 2; var x := PackedFloat64Array(); var y := PackedFloat64Array(); var h := PackedFloat64Array(); var A: Array[PackedFloat64Array] = []
	for i in n: x.append(keys[i * 2]); y.append(keys[i * 2 + 1])
	for i in n: h.append((x[i + 1] if i < n - 1 else x[0] + 1.0) - x[i])
	for i in n: var r := PackedFloat64Array(); r.resize(n + 1); A.append(r)
	for i in n:
		var p := (i + n - 1) % n; var q := (i + 1) % n
		A[i][p] += h[p]; A[i][i] += 2.0 * (h[p] + h[i]); A[i][q] += h[i]; A[i][n] = 6.0 * ((y[q] - y[i]) / h[i] - (y[i] - y[p]) / h[p])
	for i in n:
		var m := i
		for j in range(i + 1, n): if absf(A[j][i]) > absf(A[m][i]): m = j
		var s := A[i]; A[i] = A[m]; A[m] = s
		for j in n:
			if j == i: continue
			var f := A[j][i] / A[i][i]
			if f != 0.0: for k in range(i, n + 1): A[j][k] -= f * A[i][k]
	var M := PackedFloat64Array(); for i in n: M.append(A[i][n] / A[i][i])
	var T := PackedFloat32Array(); T.resize(N + 2)
	for s in N + 1:
		var u := float(s) / N; if u < x[0]: u += 1.0
		var i := n - 1
		while i > 0 and x[i] > u: i -= 1
		var j := (i + 1) % n; var a := (x[i] + h[i] - u) / h[i]; var b := (u - x[i]) / h[i]
		T[s] = a * y[i] + b * y[j] + ((a * a * a - a) * M[i] + (b * b * b - b) * M[j]) * h[i] * h[i] / 6.0
	T[N + 1] = T[N]; return T
