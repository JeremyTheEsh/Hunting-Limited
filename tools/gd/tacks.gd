extends SceneTree
## The reflector tacks: put in, pulled out, saved, sixty to a property, dark without a lamp on them. And sitting up in a stand: moving fast makes no sound
var bad := 0; var g
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
func _run(secs: float) -> void: for i in int(secs / 0.05): g._hands(0.05)
func _stand_at(q: Vector3, a: float) -> void: g.feet = Vector2(q.x, q.y) + Vector2.from_angle(a) * (q.z + 0.6); g.yaw = atan2(g.feet.x - q.x, g.feet.y - q.y)
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	g = current_scene; var S = g.season; S.slot = 7; g.ears.muted = true; S.fresh(); g.test = {"walk": ""}
	for place in ["farm", "pocomoke"]:
		if g.land.id != place: g.travel(place)
		g.new_hunt(5); g._no_deer(); g.mode = "ground"; print("--- ", place); say(S.tacks.is_empty(), "none to start with")
		var trees := []; for k in 400: for t: Vector3 in g.land.near_trunks(Vector2.from_angle(k * 2.4) * (5.0 + k * 0.2) + Vector2(-30, 30), 2.0): if t.z > 0.09 and not t in trees: trees.append(t)
		var put := 0; var off := 0.0; var k2 := 0
		while put < 60 and k2 < trees.size():
			_stand_at(trees[k2], k2 * 1.1); k2 += 1; var tr = g._tree_ahead(); if tr == null: continue
			var n: int = S.tacks.size(); g._tack(); _run(3.5); if S.tacks.size() == n + 1: put += 1; var q: Array = S.tacks[-1]; var c := Vector2(tr.x, tr.y); off = maxf(off, Vector2(q[0], q[2]).distance_to(c) - tr.z)
		say(put == 60, "sixty go in (%d)" % put); say(off < 0.25, "each on the bark, %.2f m out at most" % off)
		_stand_at(trees[k2], 0.3); g._tack(); _run(3.0); say(S.tacks.size() == 60, "and no more than that")
		g.feet = Vector2(S.tacks[5][0], S.tacks[5][2]); var fa: float = S.tacks[5][3]; var tr5: Vector3 = Vector3.ZERO; for t: Vector3 in trees: if Vector2(t.x, t.y).distance_to(g.feet) < t.z + 0.3: tr5 = t
		g.feet += Vector2(sin(fa), cos(fa)) * 0.5; g.yaw = atan2(g.feet.x - tr5.x, g.feet.y - tr5.y); var was: Array = S.tacks[5].duplicate(); g._tack(); _run(3.0); say(S.tacks.size() == 59 and not was in S.tacks, "one comes out again")
		var kept := JSON.stringify(S.tacks); S.save(); S.tacks = []; S.load_(); S.use(place); g._open_season(); say(JSON.stringify(S.tacks) == JSON.stringify(JSON.parse_string(kept)) and g.tacks.mm.multimesh.instance_count == 59, "they're there after saving and opening again")
	g.travel("farm"); say(S.tacks.size() == 59, "and the farm still has its own"); S.next_year(); say(S.tacks.size() == 59, "a new season doesn't lose them")
	var m: ShaderMaterial = g.tacks.paint(); g._lamp(0); var dark: Vector3 = m.get_shader_parameter("beam"); g._lamp(1); var red: Vector3 = m.get_shader_parameter("beam"); g._lamp(2); var white: Vector3 = m.get_shader_parameter("beam"); g._lamp(0)
	say(dark == Vector3.ZERO and red.x > 1.0 and red.y < 0.5 and white.y > 3.0, "nothing shines without the lamp, red by red light and white by white")
	# moving fast up in the stand
	g.new_hunt(5); g._no_deer(); g.perch = g._built_stand(); g.mode = "stand"; g.climb = 1.0; g._add_deer(null, {"who": "x", "info": S._buck(3), "kin": S._buck(3), "day": 9, "rut": 0.0}); var d: Buck = g.herd[0]; d.pos = Vector3(20, g.land.height(20, 0), 0); d.state = Buck.BED; d.alarm = 0.0; g.gear.has_bow = true; _run(3.0)
	d.alarm = 0.0
	for i in 200: g.turn = Vector2(900, 0); g._hands(0.05)
	var quick: float = g.motion; var stir: float = g.stir; say(d.alarm < 0.01 and d.state == Buck.BED, "whipping round for ten seconds in the stand makes no sound a deer can hear"); say(quick > 1.0 and stir > 0.9, "but you're easier to see"); g.turn = Vector2.ZERO
	_run(2.5); say(g.stir > 0.2 and g.motion < 0.2, "for a little while after"); _run(4.0); say(g.stir == 0.0, "and then you aren't")
	g._no_deer(); print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
