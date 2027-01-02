class_name Hud
extends Control
## Sight pins, binoculars, rangefinder. Nothing that tells you what the deer is thinking.
var g                            # main
var font: Font
var fade := 0.0
var peep := GradientTexture2D.new(); var blur := GradientTexture2D.new()
func _ready() -> void:
	_make_peep(); font = load("res://fonts/sansb.woff2"); mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func _make_peep() -> void:
	var a := Gradient.new(); a.offsets = PackedFloat32Array([0.0, 0.355, 0.44, 0.54, 0.66, 1.0]); a.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(.01, .01, .01, .80), Color(.01, .01, .01, .86), Color(.02, .02, .02, .30), Color(0, 0, 0, 0)])
	peep.gradient = a; peep.fill = GradientTexture2D.FILL_RADIAL; peep.fill_from = Vector2(.5, .5); peep.fill_to = Vector2(1, .5); peep.width = 512; peep.height = 512
	var b := Gradient.new(); b.offsets = PackedFloat32Array([0.0, 0.5, 1.0]); b.colors = PackedColorArray([Color(0, 0, 0, 0), Color(.02, .02, .02, .42), Color(0, 0, 0, 0)])
	blur.gradient = b; blur.width = 128; blur.height = 4
func hint_reset() -> void: g.hint_t = 0
func _process(_d: float) -> void: queue_redraw()
func _txt(p: Vector2, s: String, sz: int, c: Color, center := false) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if center: p.x -= w / 2
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, Color(0, 0, 0, c.a * 0.55)); draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func _draw() -> void:
	if g == null or not g.playing: return
	var c := size / 2; var px: float = size.y / 2 / tan(deg_to_rad(g.cam.fov / 2))
	if g.bow.pull > 0.90 and g.bow.nocked:
		# You look through the peep in the string, right against your eye, so it's a dark blur.
		# The round sight housing sits out at arm's length. Line one up inside the other.
		var show: float = smoothstep(0.90, 1.0, g.bow.pull); var r := px * tan(deg_to_rad(5.3)); var o := Vector2(0, -px * tan((float(g.bow.pin_ang[0]) + float(g.bow.pin_ang[4])) * 0.5))
		var f: Vector2 = Vector2(g.off.x, -g.off.y) * deg_to_rad(1.0) * px; var h := c + f + o; var dim: float = 1.0 - g.light; var lit := lerpf(1.0, 0.16, dim)
		var blk := Color(0.045, 0.045, 0.045, 0.98 * show).lerp(Color(0.012, 0.012, 0.012, 0.98 * show), dim)
		# the bracket that holds it to the bow, then the housing with its pale ring, open slots and the level underneath
		var br := StyleBoxFlat.new(); br.bg_color = blk; br.set_corner_radius_all(int(r * 0.07)); draw_style_box(br, Rect2(h.x + r * 1.02, h.y - r * 0.62, r * 0.34, r * 1.24)); draw_style_box(br, Rect2(h.x + r * 1.10, h.y - r * 0.22, r * 0.95, r * 0.34))
		draw_arc(h, r * 1.045, 0, TAU, 96, blk, r * 0.17, true); draw_arc(h, r * 1.055, 0, TAU, 96, Color(0.80 * lit, 0.80 * lit, 0.66 * lit, 0.92 * show), maxf(1.0, r * 0.042), true)
		for a: float in [-2.6, -0.95, 0.62, 2.2]: draw_arc(h, r * 0.975, a, a + 0.42, 12, Color(0.32 * lit, 0.30 * lit, 0.10 * lit, 0.55 * show), maxf(0.8, r * 0.018), true)
		var lv := Rect2(h.x - r * 0.25, h.y + r * 1.04, r * 0.50, r * 0.17); var vs := StyleBoxFlat.new(); vs.bg_color = Color(0.78 * lit, 0.26 * lit, 0.06 * lit, 0.92 * show); vs.set_corner_radius_all(int(r * 0.05)); draw_style_box(vs, lv)
		draw_circle(lv.get_center(), r * 0.058, Color(0.95 * lit, 0.62 * lit, 0.36 * lit, 0.95 * show), true, -1, true); for x: float in [-0.085, 0.085]: draw_line(Vector2(h.x + r * x, lv.position.y), Vector2(h.x + r * x, lv.end.y), Color(0.05, 0.03, 0.02, 0.8 * show), 0.8, true)
		for i in 5:
			var y := h.y - o.y - px * tan(g.bow.pin_ang[i]); var k: Color = Bow.PIN_COL[i]; var edge := sqrt(maxf(0.0, 1.0 - pow((y - h.y) / r, 2.0))) * r * 0.96
			# a stout base, a slim stem, and the end of the fibre no bigger than it has to be: it marks a hair, not a deer
			var th := minf(r * 0.038, px * 0.0024); draw_colored_polygon(PackedVector2Array([Vector2(h.x + edge, y - th), Vector2(h.x + r * 0.56, y - th * 0.9), Vector2(h.x + r * 0.46, y - th * 0.35), Vector2(h.x + r * 0.46, y + th * 0.35), Vector2(h.x + r * 0.56, y + th * 0.9), Vector2(h.x + edge, y + th)]), blk)
			var stem := k.lerp(Color(0.06, 0.06, 0.06), 0.62); stem = Color(stem.r * lit, stem.g * lit, stem.b * lit, 0.9 * show); draw_line(Vector2(h.x + r * 0.47, y), Vector2(h.x + 0.6, y), stem, 0.62, true)
			var tip := k.lerp(Color(k.r * 0.35, k.g * 0.35, k.b * 0.35), dim); tip.a = show; draw_circle(Vector2(h.x, y), 1.15, Color(0.02, 0.02, 0.02, 0.55 * show), true, -1, true); draw_circle(Vector2(h.x, y), 0.72, tip, true, -1, true)
		var p := c + o; var R := r * 3.2; var tint := Color(1, 1, 1, show)
		draw_circle(p, r * 1.3, Color(0, 0, 0, 0.30 * dim * show), true, -1, true)      # a peep eats light, so last light is hard to aim in
		draw_texture_rect(peep, Rect2(p - Vector2(R, R), Vector2(R, R) * 2), false, tint)
		var w := r * 0.62
		draw_texture_rect(blur, Rect2(p.x - w, -5, w * 2, p.y - r * 1.75 + 5), false, tint); draw_texture_rect(blur, Rect2(p.x - w, p.y + r * 1.75, w * 2, size.y), false, tint)
	if g.glass > 0.6:
		var R := size.y * 0.47; var off := R * 0.42
		for s in 5: pass
		var pts := PackedVector2Array(); var n := 48
		for i in n + 1: var a := lerpf(-PI * 0.63, PI * 0.63, float(i) / n); pts.append(c + Vector2(off, 0) + Vector2(cos(a), sin(a)) * R)
		for i in n + 1: var a := lerpf(PI - PI * 0.63, PI + PI * 0.63, float(i) / n); pts.append(c - Vector2(off, 0) + Vector2(cos(a), sin(a)) * R)
		# black everything outside the two barrels
		var box := PackedVector2Array([Vector2(-9, -9), Vector2(size.x + 9, -9), Vector2(size.x + 9, size.y + 9), Vector2(-9, size.y + 9)])
		for q in Geometry2D.clip_polygons(PackedVector2Array([box[0], Vector2(c.x, -9), Vector2(c.x, size.y + 9), box[3]]), pts): draw_colored_polygon(q, Color.BLACK)
		for q in Geometry2D.clip_polygons(PackedVector2Array([Vector2(c.x, -9), box[1], box[2], Vector2(c.x, size.y + 9)]), pts): draw_colored_polygon(q, Color.BLACK)
	if g.ranging > 0.6:
		var R := size.y * 0.36
		draw_arc(c, R + size.x * 0.5, 0, TAU, 96, Color(0, 0, 0, 1), size.x * 1.0, true)
		draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(0.05, 0.05, 0.05, 0.9), false, 2)
		var yd: float = g.range_yd; _txt(c + Vector2(0, R * 0.62), "%d Y" % roundi(yd) if yd > 0 else "- -", 34, Color(0.85, 0.12, 0.08), true)
	if g.mode == "hoist": draw_rect(Rect2(c.x - 90, c.y + 104, 180, 8), Color(0, 0, 0, 0.5)); draw_rect(Rect2(c.x - 90, c.y + 104, 180 * g.haul, 8), Color(0.80, 0.62, 0.38, 0.9)); _txt(Vector2(c.x, c.y + 96), "Hold %s to pull up your bow" % g.K.nm("act"), 20, Color(0.95, 0.92, 0.84, 0.9), true)
	elif g.mode == "rig": _txt(Vector2(c.x, c.y + 150), "%d feet" % roundi(float(g.perch.up) / 0.3048), 18, Color(0.90, 0.86, 0.76, 0.75), true)
	if not g.chore.is_empty(): draw_rect(Rect2(c.x - 90, c.y + 104, 180, 8), Color(0, 0, 0, 0.5)); draw_rect(Rect2(c.x - 90, c.y + 104, 180 * clampf(g.chore.t / g.chore.len, 0.0, 1.0), 8), Color(0.80, 0.62, 0.38, 0.9)); _txt(Vector2(c.x, c.y + 96), g.chore.words, 20, Color(0.95, 0.92, 0.84, 0.9), true)
	if g.waiting: _txt(Vector2(c.x, 44), "Waiting...", 22, Color(0.93, 0.9, 0.82, 0.85), true)
	elif g.speed > 1: _txt(Vector2(size.x - 24 - font.get_string_size("Testing  16x", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 40), "Testing  %dx" % g.speed, 22, Color(1, 0.75, 0.35))
	if not g.over and not g.paused and g.bow.pull < 0.05 and g.chore.is_empty():
		var r: Array = g._reach()
		if not r.is_empty() and (r[0] not in ["climb", "down"] or g.mode == "ground") and not g.chart.visible: _txt(Vector2(c.x, c.y + 120), g.K.nm("act") + "   " + r[1], 20, Color(0.95, 0.92, 0.84, 0.9), true)
	if g.hint_t > 0:
		var ln: PackedStringArray = g.hint.split("\n")
		for i in ln.size(): _txt(Vector2(c.x, size.y - 46 - 28 * (ln.size() - 1 - i)), ln[i], 20, Color(0.93, 0.9, 0.82, clampf(g.hint_t, 0, 1)), true)
	if fade > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade))
