extends Control
## The paper map. It shows the lay of the land and whatever you pencil on it, never where you are.
var g; var paper: Texture2D; var zoom := 1.0; var at := Vector2(0.5, 0.5); var tool := 0; var drag := false; var home := false; var bar: BoxContainer; var frame: PanelContainer; var tip: Label; var moved := 0.0
const M := 0.076823; const W := 0.846354      # where the drawn land starts on the sheet, and how much of the sheet it covers
const TOOLS := ["Camera", "Stand", "Deer sign", "X", "Rub out"]
func setup(main) -> void:
	if pics.is_empty(): for n in PICS: pics.append(load("res://tex/%s.png" % n))
	g = main; set_anchors_and_offsets_preset(PRESET_FULL_RECT); visible = false; clip_contents = true
	var back := PanelContainer.new(); back.add_theme_stylebox_override("panel", main._style(Color(0.055, 0.05, 0.04, 0.92), 10)); add_child(back); frame = back
	bar = VBoxContainer.new(); bar.add_theme_constant_override("separation", 8); back.add_child(bar); var l := Label.new(); add_child(l); l.text = "Click to mark\nRight-click to rub out\nWheel to zoom, drag to move"; l.add_theme_font_size_override("font_size", 15); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7)); l.add_theme_constant_override("outline_size", 5); tip = l
func show_map(at_home := false) -> void:
	home = at_home; paper = load("res://tex/paper_%s.png" % g.land.id); visible = true; zoom = 1.0; at = Vector2(0.5, 0.5); drag = false; which = 0
	for c in g.season.cams: if which == 0 and not g.season.marks.any(func(m): return m.size() > 3 and int(m[3]) == int(c.id)): which = int(c.id); tool = 0          # one you haven't marked yet
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _bar(); queue_redraw()
	if not home: g.ears.mine("paper%d" % (randi() % 3), -15)
func put_away() -> void:
	if not visible: return
	visible = false; g.season.save()
	if home: g._menu()
	else: g.ears.mine("paper0", -18); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; g.turn = Vector2.ZERO
func _bar() -> void:
	for c in bar.get_children(): c.queue_free()
	for i in TOOLS.size():
		var k := i; var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); bar.add_child(h); var pic := Control.new(); pic.custom_minimum_size = Vector2(46, 46); h.add_child(pic)
		pic.draw.connect(func():          # each on its own scrap of the map
			pic.draw_texture_rect_region(paper, Rect2(Vector2.ZERO, pic.size), Rect2(1050 + k * 9, 470, 90, 90)); pic.draw_rect(Rect2(Vector2.ZERO, pic.size), Color(0.23, 0.17, 0.12), false, 2.0); icon(pic, k, pic.size / 2.0, 11.5, 1.0))
		var b: Button = g._btn(h, TOOLS[i], func(): tool = k; _bar(), i == tool); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tool == 0 and not g.season.cams.is_empty():          # which camera is this one?
		var t := Label.new(); t.text = "Which camera?"; t.add_theme_font_override("font", g.body_font); t.add_theme_font_size_override("font_size", 17); bar.add_child(t)
		for c in g.season.cams: var id := int(c.id); g._btn(bar, str(c.name), func(): which = id if which != id else 0; _bar(), which == id)
	g._btn(bar, "Back", put_away)
func _sheet() -> Rect2: var s := size.y * 0.97 * zoom; return Rect2(size / 2.0 - at * s, Vector2(s, s))
func _to_land(p: Vector2) -> Vector2: var r := _sheet(); return ((p - r.position) / r.size.x - Vector2(M, M)) / W
func _to_screen(q: Vector2) -> Vector2: var r := _sheet(); return r.position + (Vector2(M, M) + q * W) * r.size.x
func _process(_d: float) -> void:
	if not visible: return
	var side := size.x / 2.0 + size.y * 0.485 + 18.0         # beside the sheet, so it never covers the map
	frame.position = Vector2(minf(side, size.x - frame.size.x - 12), size.y / 2.0 - frame.size.y / 2.0); tip.position = Vector2(frame.position.x + 4, frame.position.y + frame.size.y + 12); queue_redraw()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var q := _to_land(e.position); zoom = clampf(zoom * (1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1.0, 4.0); at += (Vector2(M, M) + q * W) - (e.position - _sheet().position) / _sheet().size.x; _keep()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: drag = true; moved = 0.0
			else:
				drag = false
				if moved < 6.0: _mark(_to_land(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: _rub(_to_land(e.position))
		accept_event()
	elif e is InputEventMouseMotion and drag: moved += e.relative.length(); at -= e.relative / _sheet().size.x if zoom > 1.0 else Vector2.ZERO; _keep(); accept_event()
func _keep() -> void:
	var m := 0.5 / zoom * 0.9; at = at.clamp(Vector2(m, m), Vector2(1.0 - m, 1.0 - m)) if zoom > 1.02 else Vector2(0.5, 0.5)
func _mark(q: Vector2) -> void:
	if q.x < 0 or q.y < 0 or q.x > 1 or q.y > 1: return
	if tool == 4: _rub(q)
	elif g.season.marks.size() < 60: _put(q)
var which := 0                    # the camera the next mark is for
func _put(q: Vector2) -> void:
	var m := [tool, snappedf(q.x, 0.0005), snappedf(q.y, 0.0005)]
	if tool == 0 and which > 0:
		for o in g.season.marks.duplicate(): if int(o[0]) == 0 and o.size() > 3 and int(o[3]) == which: g.season.marks.erase(o)          # it can only be in one place
		m.append(which); m.append(g.cams.called(which)); which = 0
	g.season.marks.append(m); _bar()
func _rub(q: Vector2) -> void:
	var b := -1; var bd := 0.03 / zoom
	for i in g.season.marks.size():
		var d := q.distance_to(Vector2(g.season.marks[i][1], g.season.marks[i][2])); if d < bd: bd = d; b = i
	if b >= 0: g.season.marks.remove_at(b)
func _draw() -> void:
	if paper == null: return
	var lit: float = 1.0 if home else maxf(clampf(0.10 + g.light * 0.95, 0.05, 1.0), [0.0, 0.45, 0.80][g.lamp_mode])
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.018, 0.72 if home else 0.45)); draw_texture_rect(paper, _sheet(), false, Color(lit, lit * lerpf(0.97, 1.0, lit), lit * lerpf(1.02, 0.97, lit)) if home or g.lamp_mode != 1 or g.light > 0.35 else Color(0.62, 0.13, 0.08))
	var u := _sheet().size.x * 0.0125 / sqrt(zoom)
	for m in g.season.marks:
		if m.size() > 4: _name(m, _to_screen(Vector2(m[1], m[2])), u, lit)
	for m in g.season.marks: icon(self, int(m[0]), _to_screen(Vector2(m[1], m[2])), u, lit, not home and g.lamp_mode == 1 and g.light <= 0.35)
## The camera's name beside its mark, lettered like the names printed on the map
func _name(m: Array, p: Vector2, u: float, lit: float) -> void:
	var s: String = g.cams.called(int(m[3])); if s == "": s = str(m[4])
	var f: Font = g.head_font; var sz := clampi(int(u * 1.25), 13, 34); var at_ := p + Vector2(u * 1.45, sz * 0.36); var red: bool = not home and g.lamp_mode == 1 and g.light <= 0.35
	draw_string_outline(f, at_, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(3, sz / 4), Color(0.93, 0.895, 0.80, 0.85) * Color(lit, lit, lit, 1) if not red else Color(0.45, 0.10, 0.06, 0.8)); draw_string(f, at_, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.13, 0.17, 0.25) * Color(lit, lit, lit, 1) if not red else Color(0.06, 0.01, 0.01))
## Drawn in by hand: pen and a thin wash of colour, on the same soft paper edge the printed names have
const PICS := ["mark_cam", "mark_stand", "mark_sign", "mark_x", "mark_rub"]
static var pics: Array[Texture2D] = []
static func icon(on: CanvasItem, kind: int, p: Vector2, u: float, lit: float, red := false) -> void:
	var r := u * 1.75; on.draw_texture_rect(pics[kind], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.62, 0.13, 0.08) if red else Color(lit, lit * lerpf(0.97, 1.0, lit), lit * lerpf(1.02, 0.97, lit)))
