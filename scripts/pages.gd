extends RefCounted
const Kit := preload("res://scripts/deer_kit.gd")
## The bigger menu pages: settings, how to play, trophies, trail camera pictures and the deer you have seen
var g
const PAPER := Color(0.95, 0.91, 0.80); const DIM := Color(0.70, 0.67, 0.60); const GOLD := Color(0.92, 0.72, 0.42); const RED := Color(0.93, 0.45, 0.32)
const ISSUES := "https://github.com/JeremyTheEsh/Hunting-Limited/issues/new"
func _tall(less: float) -> float: return maxf(260.0, g.get_viewport().get_visible_rect().size.y - less)
func _scroll(v: Node, w: float, h: float) -> VBoxContainer:
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(w, h); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc); var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 8); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(c); return c
func _card(into: Node, edge := Color(1, 0.95, 0.85, 0.12)) -> VBoxContainer:
	var p := PanelContainer.new(); var st: StyleBoxFlat = g._style(Color(1, 0.95, 0.85, 0.05), 12); st.border_width_left = 3; st.border_color = edge; p.add_theme_stylebox_override("panel", st); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; into.add_child(p); var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 2); p.add_child(c); return c
func _wide(l: Label, w: float) -> Label: l.custom_minimum_size.x = w; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; return l
func _head(v: Node, s: String) -> void: g._gap(v, 6); var l: Label = g._lab(v, s, 20, GOLD); l.add_theme_font_override("font", g.bold_font)
func _field(par: Node, s: String, w: float, most := 28) -> LineEdit:
	var e := LineEdit.new(); e.text = s; e.max_length = most; e.custom_minimum_size.x = w; _ink(e, 19); e.add_theme_stylebox_override("normal", g._style(Color(1, 0.95, 0.85, 0.10), 8)); e.add_theme_stylebox_override("focus", g._style(Color(1, 0.95, 0.85, 0.16), 8)); par.add_child(e); return e
func _ink(c: Control, sz: int) -> void: c.add_theme_font_override("font", g.body_font); c.add_theme_font_size_override("font_size", sz); c.add_theme_color_override("font_color", PAPER)

# ------------------------------------------------------------------ settings
const TABS := ["General", "Controls", "Graphics", "Sound", "Report a bug", "Credits"]
var tab := "General"; var _said := ""
func settings(which := "") -> void:
	if which != "": tab = which
	var v: VBoxContainer = g._box(800); g._lab(v, "Settings", 38, PAPER); var h: HBoxContainer = g._row(v); h.add_theme_constant_override("separation", 4)
	for q in TABS: var k: String = q; g._btn(h, k, func(): _said = ""; settings(k), k == tab)
	g._gap(v, 2); var c := _scroll(v, 800, minf(560.0, _tall(300.0)))
	match tab:
		"General": _general(c)
		"Controls": _controls(c)
		"Graphics": _graphics(c)
		"Sound": _sound(c)
		"Report a bug": _report(c)
		"Credits": _wide(g._lab(c, FileAccess.get_file_as_string("res://data/credits.txt"), 13, Color(0.78, 0.75, 0.67)), 770)
	g._btn(v, "Back", g._pause if g.paused else g._menu, true)
func _slide(v: Node, name_: String, key: String, lo: float, hi: float) -> void:
	var h: HBoxContainer = g._row(v); var l: Label = g._lab(h, name_, 17, DIM); l.custom_minimum_size.x = 190; var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.05; s.value = g.cfg[key]; s.custom_minimum_size = Vector2(300, 26); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(s)
	s.value_changed.connect(func(x): g.cfg[key] = x; AudioServer.set_bus_volume_db(0, linear_to_db(maxf(g.cfg.vol, 0.001))); g._eyes(); g._save())
func _general(v: Node) -> void:
	var S = g.season
	if S.slot > 0:
		_head(v, "This save"); g.cfg.fast_now = int(S.fast); g._pick(v, "Speeding up time", "fast_now", ["Off for this save", "On for this save"], g._set_fast)
		if not g.paused and S.taken.is_empty() and S.does.is_empty() and S.over.is_empty(): g.cfg.tags_now = S.tags; g._pick(v, "Tags for the season", "tags_now", S.TAG_NAMES, func(): S.tags = int(g.cfg.tags_now); S.save())
	_head(v, "The game")
	if not g.paused:
		g._pick(v, "New versions", "updates", ["Don't check", "Check when the game starts"], func(): if int(g.cfg.updates) == 1: g.updater.check())
		if g.updater.last() != "": g._btn(v, "Go back to version %s" % g.updater.last(), g.updater.go_back)
	_head(v, "For testing"); g._pick(v, "Testing tools", "testing", ["Off", "On: T speeds up, Y skips to a deer"], func(): g._eyes(); settings())
	if int(g.cfg.testing) == 1:
		_slide(v, "Brightness", "glare", 0.5, 1.6)
		g._pick(v, "Deer drawing", "deer", ["Normal", "Full detail at any distance", "Full detail, no hair"], func(): g._eyes())
	g._gap(v, 4); g._lab(v, "Version %s" % g.VERSION, 16, DIM)
func _graphics(v: Node) -> void:
	_head(v, "Picture"); g._pick(v, "Graphics", "quality", ["Low", "Medium", "High"], func(): g.cfg.ease = 0; g.scenery.ease_ = 0; g._save(); g.scenery.quality(int(g.cfg.quality), g.get_viewport()))
	g._pick(v, "Keep it smooth", "smooth", ["Off: never touch the picture", "On: ease off if it gets choppy"], func(): g.cfg.ease = 0; g.scenery.ease_off(0); g._save())
	_slide(v, "View width", "view", 45.0, 80.0)
	if not g.paused: _head(v, "Is it running well?"); _wide(g._lab(v, "This looks around the woods with different settings and writes down how fast each one runs. The game starts again by itself when it's done.", 17, DIM), 740); g._btn(v, "Test the graphics on this computer (2 minutes)", func(): g._save(); OS.create_process(OS.get_executable_path(), ["--", "--bench", "--back", "--map=" + g.land.id]); g.get_tree().quit())
func _sound(v: Node) -> void:
	_head(v, "Volume"); _slide(v, "Volume", "vol", 0.0, 1.0); _head(v, "Headphone check"); _wide(g._lab(v, "You hunt with your ears in this game, so wear headphones, the right way round. Click one of these, close your eyes and see if it matches.", 17, DIM), 740); var h: HBoxContainer = g._row(v)
	for q in [["In front", 0], ["Right", 90], ["Behind", 180], ["Left", 270]]: var a: int = q[1]; g._btn(h, q[0], func(): g._steps(a))
func _controls(v: Node) -> void:
	_head(v, "Mouse"); _slide(v, "Mouse speed", "sens", 0.2, 3.0); g._pick(v, "Look up and down", "invert", ["Normal", "Turned over"], func(): pass)
	_head(v, "Keys"); _wide(g._lab(v, _said if _said != "" else "Click a key to change it. Every action can have two. While it waits: Backspace clears it, Esc leaves it alone.", 17, GOLD if _said != "" else DIM), 740)
	for q in g.K.LIST:
		_head(v, q[0]); var c := _card(v)
		for a in q[1]:
			var h: HBoxContainer = g._row(c); var l: Label = _wide(g._lab(h, a[1], 17, PAPER), 440); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var none: bool = g.K.now[a[0]][0] == 0 and g.K.now[a[0]][1] == 0
			for i in 2:
				var act: String = a[0]; var slot := i; var b: Button = g._btn(h, "No key" if none and i == 0 else g.K.key_name(g.K.now[act][i]), func(): pass); b.custom_minimum_size.x = 148; b.focus_mode = Control.FOCUS_NONE; if none and i == 0: b.add_theme_color_override("font_color", RED)
				b.pressed.connect(func(): b.text = "Press a key"; _catch(act, slot))
	_head(v, "Always the same"); var f := _card(v); g._lab(f, "Esc   pause, or head home", 17, DIM); g._lab(f, "Mouse   look around. Fast movement can be seen and heard", 17, DIM)
	g._gap(v, 4); g._btn(v, "Put every key back to normal", func(): g.cfg.binds = {}; g.K.load_({}); g._save(); _said = "Every key is back to normal."; settings())
class Catcher extends Node:
	signal got(k: int)
	var K
	func _input(e: InputEvent) -> void:
		if not (e is InputEventKey or e is InputEventMouseButton) or not e.pressed or e.is_echo(): return
		get_viewport().set_input_as_handled(); var k: int = K.code(e); got.emit(0 if k in [KEY_BACKSPACE, KEY_DELETE] else (99999999 if k == KEY_ESCAPE else k)); queue_free()
var _catching: Node = null
func _catch(a: String, slot: int) -> void:
	if is_instance_valid(_catching): _catching.queue_free()
	var c := Catcher.new(); c.K = g.K; _catching = c; g.add_child(c); c.got.connect(func(k: int):
		_said = ""
		if k == 0: g.K.now[a][slot] = 0
		elif k != 99999999:
			var was: String = g.K.bind(a, slot, k)
			if was != "": _said = "%s was used for \"%s\", so that let go of it.%s" % [g.K.key_name(k), _what(was), " It has no key now." if g.K.now[was][0] == 0 and g.K.now[was][1] == 0 else ""]
		g.cfg.binds = g.K.now.duplicate(true); g._save(); _keep_place())
## Redraw the page without jumping back to the top of the list
func _keep_place() -> void:
	var sc: ScrollContainer = g.panel.find_children("*", "ScrollContainer", true, false)[0]; var at := sc.scroll_vertical; settings(); await g.get_tree().process_frame; await g.get_tree().process_frame
	if g.panel != null: var s2: Array = g.panel.find_children("*", "ScrollContainer", true, false); if not s2.is_empty(): s2[0].scroll_vertical = at
func _what(a: String) -> String:
	for q in g.K.LIST: for b in q[1]: if b[0] == a: return b[1]
	return a
var _bug := {"kind": 0, "title": "", "text": ""}
func _report(v: Node) -> void:
	_head(v, "Something broken, or an idea?"); _wide(g._lab(v, "Write it here and it opens on the game's GitHub page, filled in and ready to post. You need a free GitHub account to post it, and anyone can read it there.", 17, DIM), 740)
	var h: HBoxContainer = g._row(v); for i in 2: var k := i; g._btn(h, ["Something's broken", "I have an idea"][i], func(): _bug.kind = k; settings(), _bug.kind == i)
	g._lab(v, "In a few words", 16, DIM); var t := _field(v, _bug.title, 740, 90); t.text_changed.connect(func(s): _bug.title = s)
	g._lab(v, "What happened? What did you expect?" if _bug.kind == 0 else "What would you like to see?", 16, DIM); var e := TextEdit.new(); e.text = _bug.text; e.custom_minimum_size = Vector2(740, 170); e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; _ink(e, 18); e.add_theme_stylebox_override("normal", g._style(Color(1, 0.95, 0.85, 0.10), 8)); e.add_theme_stylebox_override("focus", g._style(Color(1, 0.95, 0.85, 0.16), 8)); v.add_child(e); e.text_changed.connect(func(): _bug.text = e.text)
	var about := _about(); _wide(g._lab(v, "This goes with it, and nothing else: " + about, 15, DIM), 740); var h2: HBoxContainer = g._row(v)
	g._btn(h2, "Open it on GitHub", func():
		if (_bug.title as String).strip_edges() == "": _bug_say.call("Give it a few words first.")
		else: OS.shell_open(report_url()); _bug_say.call("It should be open in your web browser. Press the green button there to post it."), true)
	g._btn(h2, "Copy it instead", func(): DisplayServer.clipboard_set("%s\n\n%s\n\n%s" % [_bug.title, _bug.text, about]); _bug_say.call("Copied. Paste it into a message to whoever gave you the game."))
	var said: Label = _wide(g._lab(v, " ", 17, GOLD), 740); _bug_say = func(s: String): if is_instance_valid(said): said.text = s
var _bug_say := func(_s: String): pass
func _about() -> String: return "version %s, %s, graphics on %s, %s." % [g.VERSION, RenderingServer.get_video_adapter_name(), ["Low", "Medium", "High"][int(g.cfg.quality)], g.PLACE_NAMES[int(g.cfg.place)]]
func report_url() -> String:
	return ISSUES + "?labels=%s&title=%s&body=%s" % [["bug", "enhancement"][_bug.kind], (_bug.title as String).strip_edges().uri_encode(), ((_bug.text as String).substr(0, 4000) + "\n\n---\n" + _about()).uri_encode()]

# ------------------------------------------------------------------ how to play
func how_to() -> void:
	var K = g.K; var n := func(a: String) -> String: return K.nm(a)
	var v: VBoxContainer = g._box(760); g._lab(v, "How to Play", 38, PAPER); var c := _scroll(v, 760, minf(640.0, _tall(230.0)))
	for q in [
		["The idea", "You have one bow, a few tags and the month of November. Get close to a deer without it knowing, wait for a good shot, and make it count. It's slow on purpose. Some hunts you won't see a thing."],
		["A hunt", "Plan it first: pick a property and a time, then look at the weather and dress for it. Deer move most at first light and in the last hour or two before dark. Walk in, climb into a stand or carry a climber to a tree of your own, and wait. %s does whatever is in reach: climbing, tagging, checking a camera." % n.call("act")],
		["Stands and blinds", "You own four: two ladder stands, a tower blind and a ground blind. Each property starts with one of your ladder stands already up. %s gets out the next one you have with you, and %s puts it up where you're standing if it fits. At the foot of one that's up, %s takes it down again. It takes a while and makes some noise. A blind hides you when you move, and better once the deer have had a few days to get used to it. You shoot through its windows." % [n.call("stand"), n.call("act"), n.call("stand")]],
		["The bike", "Your e-bike is parked where you walk in. %s gets you on and off. %s goes, %s stops, and it goes where you look. It won't cross a fence or deep water, and thick brush slows it to a crawl. You can check a camera without getting off. Deer are mostly used to something rolling by. They don't care for it stopping." % [n.call("act"), n.call("fwd"), n.call("back")]],
		["Scout", "Deer walk the same trails between where they sleep and where they eat. Look for worn paths, tracks, rubbed trees and scrapes in the dirt. Hang trail cameras with %s, and mark what you find on your map with %s, because the map won't show you where you are. Every save has its own trails, and they shift a little each season.\nTo find your way in the dark, push reflector tacks into trees with %s. They shine back when your headlamp is on them, from the side you put them in.\nYou can make a scrape of your own with %s, under a young tree in the woods. Most are never touched, and the leaves cover them in a few days. Now and then a buck takes one over." % [n.call("camera"), n.call("map"), n.call("tack"), n.call("mock")]],
		["The deer", "They're meant to act like real ones. They feed, bed down, wander and watch each other, and in mid-November the bucks have other things on their mind. They remember, too. Scare a buck and he may stay away for a while, or stop using that trail."],
		["Don't get caught", "Keep still. Movement is what they see best, and quick movement most of all.\nMove when a deer has its head down or is behind something. If one stares at you, freeze.\nWalk slowly with %s. Dry leaves and brush are loud, and damp leaves are quiet.\nMind the wind. Wind powder (%s) shows where your smell is going. Deer that catch it get nervous.\nGet up high. They seldom look up.\nA bright headlamp gives you away. Red hardly shows." % [n.call("quiet"), n.call("powder")]],
		["The shot", "Take the bow in hand with %s, hold %s to draw, and let it settle. The pins are for 20, 30, 40, 50 and 60 yards, so use your rangefinder (%s) beforehand. %s makes a sound that stops a walking deer, but it puts him on alert. Aim just behind the shoulder, and don't shoot through brush: a twig can turn an arrow." % [n.call("bow"), n.call("draw"), n.call("range"), n.call("mert")]],
		["After the shot", "Watch how the deer runs and where. Then look at your arrow: what's on it tells you what you hit. Some deer need hours before you follow them. Push one too soon and you may never find it."],
		["Calling", "A grunt tube (%s) can turn a buck your way.\nA doe bleat (%s) is a softer call, for does and easygoing bucks.\nRattling antlers (%s) sound like two bucks fighting. They're for a buck who wants a fight, and take both hands and a lot of moving.\nToo much of any of them does the opposite." % [n.call("grunt"), n.call("bleat"), n.call("rattle")]],
		["The cold", "Sitting still in light clothes on a cold day will make you stiff and shaky. Walking warms you up. Light clothes are quiet and fine for scouting, and heavy ones are noisy and make you sweat."],
		["Tags and score", "Bucks are scored by their antlers, in inches. An antlerless tag covers does, button bucks, and spikes under 3 inches. Shoot a deer you have no tag for and its score comes off yours."]]:
		_head(c, q[0]); for line in (q[1] as String).split("\n"): _wide(g._lab(c, line, 18), 725)
	g._gap(v, 2); var h: HBoxContainer = g._row(v); g._btn(h, "Back", g._menu, true); g._btn(h, "See or change the keys", func(): settings("Controls"))

# ------------------------------------------------------------------ the score, and the deer themselves
func _cap(s: String) -> String: s = s.trim_prefix("the "); return s.left(1).to_upper() + s.substr(1)
func _name(q: Dictionary) -> String:
	if q.has("rack"): return _cap(g.season.label(q))
	return {"button": "Button buck", "spike": "Short spike"}.get(q.get("kind", ""), "Doe")
## Everything you have shot, best first, each with the year it was
func _shot(year := 0) -> Array:
	var S = g.season; var out := []; var add := func(l: Array, y: int, over: bool) -> void: for q in l: var d: Dictionary = q.duplicate(); d["year"] = y; d["over"] = over; out.append(d)
	add.call(S.taken, S.year, false); add.call(S.does, S.year, false); add.call(S.over, S.year, true)
	if year == 0: for p in S.past: add.call(p.taken, int(p.year), false); add.call(p.does, int(p.year), false); add.call(p.get("over", []), int(p.year), true)
	out.sort_custom(func(a, b): return S.worth(a) > S.worth(b)); return out
func score() -> void:
	g.trip = false; var S = g.season; var done: bool = S.closed(); var v: VBoxContainer = g._box(700); g._lab(v, "How your season went" if done else "Scorecard", 38, PAPER)
	g._lab(v, "%s:  %s" % ["Season score" if done else "Season score so far", S.inches(S.total(S.taken, S.does, S.over))], 25, GOLD)
	_wide(g._lab(v, ("%d hunt%s. " % [S.hunts, "" if S.hunts == 1 else "s"]) + (g._tag_words() if not done else "") + ("" if S.fast_ever else "  Never sped up time."), 17, DIM), 680); g._gap(v, 2)
	var c := _scroll(v, 700, minf(480.0, _tall(400.0))); var list := _shot(S.year)
	for q in list: _entry(c, q)
	if list.is_empty(): g._lab(c, "Nothing tagged." if done else "Nothing tagged yet.", 18)
	_wide(g._lab(c, "Bucks are measured the Boone and Crockett way, in inches: beams, points, circumferences and inside spread, less whatever doesn't match side to side. An antlerless deer is worth %d. Shoot one without a tag and its score comes off yours." % S.DOE_POINTS, 15, Color(0.62, 0.59, 0.52)), 670)
	if not S.past.is_empty():
		_head(c, "Earlier seasons")
		for p in S.past: var tk: Array = p.taken; var dn: Array = p.does; _wide(g._lab(c, "Year %d:  %s.  %d buck%s, %d antlerless" % [p.year, S.inches(p.score), tk.size(), "" if tk.size() == 1 else "s", dn.size()], 17), 670)
	g._gap(v, 2); if not _shot().is_empty(): g._btn(v, "Trophies", func(): trophies(0))
	if done: g._btn(v, "Start next season", func(): S.next_year(); g.cams.last.clear(); g._shown.clear(); g._lay_trails(); g.cams.show_all(); g._menu(), true)
	elif S.left(false) + S.left(true) == 0: g._btn(v, "Call it a season", func(): S.day = S.LAST; S.clock = 0; S.save(); score())
	g._btn(v, "Back", g._menu, not done)
func _entry(c: Node, q: Dictionary) -> void:
	var S = g.season; var b := _card(c, RED if q.over else Color(1, 0.95, 0.85, 0.16)); var h: HBoxContainer = g._row(b); var l: Label = g._lab(h, _name(q), 21, PAPER); l.add_theme_font_override("font", g.bold_font); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g._lab(h, ("-" if q.over else "") + S.inches(S.worth(q)), 21, RED if q.over else GOLD); g._lab(b, "%s, %d yards%s" % [S.date(int(q.day)), q.yd, ".  You had no tag for it" if q.over else ""], 16, RED if q.over else DIM)
	if q.has("rack"): var s: Dictionary = S.sheet(q); _wide(g._lab(b, "%d points, %s inside spread, longest point %s" % [s.points, S.inches(s.spread), S.inches(s.tine)], 16, DIM), 640)
	var me := q; g._btn(b, "Look at %s" % ("him" if q.has("rack") or q.get("kind", "doe") != "doe" else "her"), func(): trophies(_find(me)))
func _find(q: Dictionary) -> int:
	var all := _shot(); for k in all.size(): if all[k].hash() == q.hash(): return k
	return 0
## Your deer, standing in the open where you can walk all the way round them
var stage = null; var turn := 0.6; var far := 4.6; var _drag := false
func trophies(i: int) -> void:
	var S = g.season; var all := _shot(); if all.is_empty(): score(); return
	i = posmod(i, all.size()); var q: Dictionary = all[i]; var v: VBoxContainer = g._box(430); g._lab(v, "Trophies", 38, PAPER); g._lab(v, "%d of %d" % [i + 1, all.size()], 16, DIM); g._gap(v, 4)
	g._lab(v, _name(q), 30, PAPER); g._lab(v, ("-" if q.over else "") + S.inches(S.worth(q)) + ("  net" if q.has("rack") else "  points"), 25, RED if q.over else GOLD)
	if q.over: g._lab(v, "You had no tag for this one.", 17, RED)
	g._lab(v, "%s, season %d" % [S.date(int(q.day)), q.year], 18); g._lab(v, "%d yards" % q.yd, 18); _wide(g._lab(v, str(g.HOW.get(q.how, "")), 17, DIM), 410)
	if q.has("rack"):
		var s: Dictionary = S.sheet(q); g._gap(v, 4); for w in [["Gross", s.gross], ["Main beams", null], ["Inside spread", s.spread], ["Longest point", s.tine], ["Base, around", s.base]]: var h0: HBoxContainer = g._row(v); var l0: Label = g._lab(h0, w[0], 17, DIM); l0.custom_minimum_size.x = 170; g._lab(h0, S.inches(w[1]) if w[1] != null else "%s and %s" % [S.inches(s.beams[0]), S.inches(s.beams[1])], 17)
		var h1: HBoxContainer = g._row(v); var l1: Label = g._lab(h1, "Points", 17, DIM); l1.custom_minimum_size.x = 170; g._lab(h1, str(s.points), 17)
	g._gap(v, 6); g._lab(v, "Drag to turn. Wheel to get closer.", 16, DIM); var h: HBoxContainer = g._row(v); g._btn(h, "Previous", func(): trophies(i - 1)); g._btn(h, "Next", func(): trophies(i + 1)); g._btn(v, "Back", score, true); _stand(q)
func _stand(q: Dictionary) -> void:
	var kd := str(q.get("kind", "")); var buck_: bool = q.has("rack") or kd == "spike"; var b := Kit.new_body(); g.add_child(b); var S = g.season
	if buck_: if not q.has("rack"): q["rack"] = "spike"; S.looks(q); q.erase("rack")
	if buck_: S.looks(q)
	elif not q.has("look"): var r := RandomNumberGenerator.new(); r.seed = hash("%s %s" % [q.day, q.yd]); q["look"] = S.Kin.born(r, kd != "button")      # shot before anyone kept track of who she was
	b.setup(g.land, {"look": q.look, "age": maxi(1, int(q.get("age", 3))), "doe": kd == "doe" or not buck_ and kd != "button", "young": kd == "button" or bool(q.get("young", false)), "button": kd == "button"}, 0.8, int(q.day))
	var at := Vector2(14, -3); var best := -1e9
	for r in [12, 18, 26, 36, 48, 62]:
		for a in 16:
			var p: Vector2 = Vector2.from_angle(TAU * a / 16) * r; var s: float = g.land.openness(p.x, p.y) * 3.0 - r * 0.02 - 4.0 * g.land.near_trunks(p, 6.0).size() - 0.5 * g.land.near_brush(p, 5.0).size() - 9.0 * g.land.depth(p.x, p.y); if s > best: best = s; at = p
	stage = {"b": b, "p": Vector3(at.x, g.land.height(at.x, at.y), at.y), "t": 0.0}; turn = 0.6; far = 4.6; for i in 40: _pose(0.03)
	g.scenery.time_of_day(0.22); (g.view_edge.material as ShaderMaterial).set_shader_parameter("dark", 0.0); g.scenery.follow(stage.p, true)
func _pose(dt: float) -> void: stage.t += dt; stage.b.pose(dt, stage.p, 0.0, 0.0, "up", 0.55 * sin(stage.t * 0.35) + 0.25 * sin(stage.t * 0.9), 0, false, 0); stage.b.visible = true; stage.b.dress(true, g._hairy())
## Called every frame while a trophy is up
func show_stage(dt: float) -> void:
	_pose(dt); if not _drag: turn += dt * 0.12
	var c: Vector3 = stage.p + Vector3(0, 0.95, 0); var d := Vector3(sin(turn), 0.10, cos(turn)).normalized(); var eye: Vector3 = c + d * far; eye.y = maxf(eye.y, g.land.height(eye.x, eye.z) + 0.5); var side := d.cross(Vector3.UP).normalized() * far * 0.24
	g.cam.fov = 45; g.cam.position = eye; g.cam.look_at(c + side, Vector3.UP); g.scenery.follow(stage.p)
func spin(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _drag = e.pressed
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: far = clampf(far * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 2.6, 9.0)
	elif e is InputEventMouseMotion and _drag: turn -= e.relative.x * 0.008
func unstage() -> void:
	if stage == null: return
	stage.b.queue_free(); stage = null; _drag = false; if not g.playing: g._backdrop(); (g.view_edge.material as ShaderMaterial).set_shader_parameter("dark", 0.25)

# ------------------------------------------------------------------ deer you have seen
func seen() -> void:
	var S = g.season; var v: VBoxContainer = g._box(640); g._lab(v, "Deer you've seen", 38, PAPER); var list: Array = S.bucks.filter(func(b): return int(b.seen) > 0); list.sort_custom(func(a, b): return int(a.last_seen) * 1440 + int(a.get("last_min", 0)) > int(b.last_seen) * 1440 + int(b.get("last_min", 0)))
	if list.is_empty(): _wide(g._lab(v, "None yet. A buck goes on this list once you've had a good look at him, or pulled his picture off a camera.", 18), 600)
	else:
		var c := _scroll(v, 640, minf(620.0, minf(150.0 * list.size(), _tall(230.0))))
		for b in list:
			var k := _card(c); var l: Label = g._lab(k, _cap(S.label(b)), 22, PAPER); l.add_theme_font_override("font", g.bold_font); var ago: int = S.day - int(b.last_seen)
			g._lab(k, "Last seen   %s%s" % [S.date(int(b.last_seen)), "" if not b.has("last_min") else ",  " + g.cams.clock(int(b.last_min))], 18, GOLD)
			g._lab(k, "%s%s.  Seen %s.  About %d years old." % ["Today" if ago <= 0 else ("Yesterday" if ago == 1 else "%d days ago" % ago), "" if str(b.get("last_by", "")) == "" else ", on " + str(b.last_by), "once" if int(b.seen) == 1 else "%d times" % b.seen, b.age], 16, DIM); _wide(g._lab(k, S.Kin.tell(b.look, int(b.age)) + ".", 16, Color(0.80, 0.77, 0.69)), 600)
			if bool(b.get("knew", false)) and str(b.get("was", "")) != "": g._lab(k, "You knew him last year as %s." % b.was, 16, GOLD)
	g._gap(v, 2); g._btn(v, "Back", g._menu, true)

# ------------------------------------------------------------------ trail cameras
func _when(p: Dictionary) -> String: return "%s,  %s" % [g.season.date(int(p.day)), g.cams.clock(int(p.min))]
func photos() -> void:
	var C = g.cams; var v: VBoxContainer = g._box(720); g._lab(v, "Trail cameras", 38, PAPER)
	_wide(g._lab(v, "You own 4. Walk up to a tree beside a deer trail, look at it and press %s to hang one. It faces back at where you're standing, and takes a picture of any deer that comes by, day or night. Go back to it to see what it got. Mark each one on your map (%s) so you can find it again." % [g.K.nm("camera"), g.K.nm("map")], 17, DIM), 700)
	g._lab(v, "%d in your pack." % C.left(), 18, GOLD); var c := _scroll(v, 720, minf(470.0, _tall(400.0))); var any := false
	for q in g.season.cams + g.season.film:
		any = true; var got: Array = q.photos.filter(func(p): return p.get("pulled", false)); var up: bool = q in g.season.cams; var k := _card(c); var h: HBoxContainer = g._row(k); var me: Dictionary = q
		if up: var e := _field(h, str(q.name), 250, 22); e.text_changed.connect(func(s): C.rename(me, s)); g._lab(h, "click the name to change it", 14, DIM)
		else: var l: Label = g._lab(h, str(q.name), 21, PAPER); l.add_theme_font_override("font", g.bold_font)
		g._lab(k, ("Hanging now" if up else "Taken down") + (".  No pictures pulled from it yet." if got.is_empty() else ".  %d picture%s.  Newest: %s" % [got.size(), "" if got.size() == 1 else "s", _when(got[-1])]), 17, DIM)
		if not got.is_empty(): g._btn(k, "Look through them", func(): album(me, got.size() - 1))
	if not any: g._lab(c, "None hung on this property.", 18)
	g._gap(v, 2); g._btn(v, "Back", g._menu, true)
func album(c: Dictionary, i: int) -> void:
	var got: Array = c.photos.filter(func(p): return p.get("pulled", false)); if got.is_empty(): photos(); return
	i = posmod(i, got.size()); var one := c.duplicate(); one.photos = [got[i]]; g._look_photos(one, 0, true); var v: Node = g.panel.get_child(0); var h: HBoxContainer = g._row(v); v.move_child(h, v.get_child_count() - 2); g._btn(h, "Older", func(): album(c, i - 1)); g._btn(h, "Newer", func(): album(c, i + 1)); g._lab(h, "%d of %d" % [i + 1, got.size()], 17, DIM)

# ------------------------------------------------------------------ the forecast
func forecast(v: Node) -> Callable:
	var k: Dictionary = g._forecast(); var mph := roundi(float(k.speed) * 2.237); var sky: String = {"clear": "Clear", "clouds": "Some cloud", "overcast": "Overcast", "fog": "Foggy", "drizzle": "Light drizzle"}[k.weather]
	var c := _card(v, GOLD); g._lab(c, "Today's weather", 16, DIM); var big: Label = g._lab(c, "", 22, PAPER); _wide(g._lab(c, "Wind %s.  Leaves are %s." % ["light and hard to pin down" if mph <= 1 else "from the %s, about %d mph" % [["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(float(k.from) / 45.0)) % 8], mph], "damp and quiet" if k.wet else "dry and loud"], 17), 470); var note_ := _wide(g._lab(c, " ", 17, GOLD), 470); note_.custom_minimum_size.y = 50
	return func() -> void:
		if not is_instance_valid(big): return
		var at := float(g.cfg.go); var now := roundi(g._temp_at(float(k.temp), at)); var end := roundi(g._temp_at(float(k.temp), 1040.0 if at >= 600.0 else 600.0)); big.text = "%s,  %d°F%s" % [sky, now, "" if absi(end - now) < 3 else ", %s to %d" % ["dropping" if end < now else "warming", end]]
		var worst: float = minf(now, end); var w: int = int(g.cfg.clothes); var bite: float = clampf((56.0 - worst) / 30.0, 0, 1.2) * (1.0 - [0.12, 0.62, 0.86][w]) * 1.9
		note_.text = "You'll be comfortable in those." if bite < 0.38 else ("You'll get stiff if you sit a long time." if bite < 0.70 else "Too cold to sit in those for long. You'd be stiff in about %d minutes and shaking soon after. Fine for walking and scouting." % maxi(2, roundi(0.38 / bite * g.SIT / 60.0)))
		if worst > 44 and w == 2: note_.text = "That's a lot of clothes for today. You'll sweat walking in."
