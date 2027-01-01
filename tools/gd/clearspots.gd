extends SceneTree
## Finds places with an open view, for pictures. Prints x, z and the way to face, ready for  pictures spots --v="name:x,z,yaw,pitch,light"
##   -- --map=farm|pocomoke --far=54 --n=8 --seed=9      add --woods for a view under the trees instead of across a field
func _initialize() -> void:
	var o := {}; for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var l := Land.new(o.get("map", "farm")); var r := RandomNumberGenerator.new(); r.seed = int(o.get("seed", "9")); var n := 0; var far := float(o.get("far", "54"))
	for k in 60000:
		var p := Vector2(r.randf_range(-130, 130), r.randf_range(-130, 130)); var y := r.randf() * TAU; var f := Vector2(-sin(y), -cos(y)); var q := p + f * far; var bad := o.has("woods") and maxf(l.openness(p.x, p.y), l.openness(q.x, q.y)) > 0.25
		if bad: continue
		for i in range(1, 15):
			var m := p + f * far / 14.0 * i; if l.near_brush(m, 2.0).size() > 0: bad = true; break
			for t: Vector3 in l.near_trunks(m, 3.0): if Vector2(t.x, t.y).distance_to(m) < 2.4: bad = true
			if bad: break
			var s := lerpf(l.height(p.x, p.y) + 1.4, l.height(q.x, q.y) + 0.5, i / 14.0); if l.height(m.x, m.y) > s - 0.25: bad = true; break
		if bad: continue
		print("%.0f,%.0f,%.2f   open %.1f" % [p.x, p.y, y, l.openness(q.x, q.y)]); n += 1
		if n >= int(o.get("n", "8")): break
	quit()
