extends SceneTree
## Looks for the white flash. Three times in this game's life a broken dot on a deer (a sum that came out infinite, or far too bright) has met the
## game's glow and lit up his whole face for one frame. This draws him a few hundred times, close up and with the sun behind him and beside him,
## and measures the brightest dot in every frame. A sum that goes wrong altogether is turned into a very bright dot first, so it can't hide.
##   -- --n=600 frames, --half imitates the rougher sums of a graphics card (done by itself on a computer that has none), --out=<folder> keeps the brightest frame
## It has to run in a window. On a real graphics card it is the real thing: that is where the 1.7 flash lived, and no computer without one ever showed it.
const MOST := 6.0                  # the brightest a dot may be, where plain white paper in the sun is about 1. Since 1.7.3 the worst is near 2.5. Before, a real card gave over 20 in two frames out of five, while a computer without one saw nothing wrong in 1.7.2
class Flat extends Land:
	func height(_x: float, _z: float) -> float: return 0.0
var bad := 0
func say(good: bool, s: String) -> void: print(("ok     " if good else "WRONG  ") + s); bad += int(not good)
## A shader with its included files written out in full
func _whole(code: String, dir: String) -> String:
	var out := PackedStringArray()
	for l in code.split("\n"):
		var inc := l.get_slice("\"", 1) if l.strip_edges().begins_with("#include") else ""
		if inc == "": out.append(l)
		else: if not inc.begins_with("res://"): inc = dir.path_join(inc)
		if inc != "": out.append(_whole(FileAccess.get_file_as_string(inc), inc.get_base_dir()))
	return "\n".join(out)
## Where the { } block that opens after `from` closes
func _close(s: String, from: int) -> int:
	var k := 0
	for i in range(s.find("{", from), s.length()):
		if s[i] == "{": k += 1
		elif s[i] == "}": k -= 1; if k == 0: return i
	return -1
func _rig(code: String, half: bool) -> String:
	var a := code.find("void fragment()"); var z := _close(code, a) if a >= 0 else -1
	if z > 0 and not code.contains("unshaded"): code = code.insert(z, " { vec3 n_ = NORMAL, e_ = EMISSION+ALBEDO; if(!(dot(n_,n_)<4.0)||!(dot(e_,e_)<1e6)||!(ROUGHNESS<9.0)){ NORMAL = vec3(0.0,0.0,1.0); ALBEDO = vec3(0.0); ROUGHNESS = 1.0; EMISSION = vec3(900.0); } } ")
	a = code.find("void light()"); z = _close(code, a) if a >= 0 else -1
	if z < 0: return code
	var body := code.substr(a, z - a) + " { vec3 a_ = DIFFUSE_LIGHT, b_ = SPECULAR_LIGHT; if(!(dot(a_,a_)<1e9)||!(dot(b_,b_)<9e8)){ DIFFUSE_LIGHT = vec3(0.0); SPECULAR_LIGHT = vec3(900.0); } } }"; var add := ""
	if half:
		add = "vec3 hf_(vec3 v){ vec2 a = unpackHalf2x16(packHalf2x16(v.xy)), b = unpackHalf2x16(packHalf2x16(vec2(v.z,0.0))); return vec3(a,b.x); }\nvec3 hn_(vec3 v){ return hf_(normalize(hf_(v))); }\n"
		for w in ["LIGHT", "NORMAL", "VIEW"]: var r := RegEx.create_from_string("\\b%s\\b" % w); body = r.sub(body, "hf_(%s)" % w, true)
		body = body.replace("normalize(", "hn_(").replace("vec3 hn_(", "vec3 normalize(")
	return code.substr(0, a) + add + body + code.substr(z + 1)
func _initialize() -> void:
	if DisplayServer.get_name() == "headless": print("WRONG  this one needs a window"); quit(1); return
	var o := {}; for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var card := RenderingServer.get_video_adapter_name(); print("       drawing on: ", card)
	var soft := ["llvmpipe", "swiftshader", "software", "basic render"].any(func(q): return card.to_lower().contains(q))      # no real graphics card: fewer frames, and the card's rougher sums imitated
	var half := soft or o.has("half"); var rigged := 0
	for f in DirAccess.get_files_at("res://deer"):
		if f.get_extension() != "gdshader": continue
		var sh: Shader = load("res://deer/" + f); sh.set_meta("keep", true); set_meta(f.get_basename(), sh); var c := _rig(_whole(sh.code, "res://deer"), half); rigged += int(c.contains("900.0")); sh.code = c
	say(rigged >= 3, "%d of the deer's shaders are being watched%s" % [rigged, ", with a graphics card's rougher sums" if half else ""])
	var w := Node3D.new(); root.add_child(w); var e := WorldEnvironment.new(); var v := Environment.new(); e.environment = v; v.background_mode = Environment.BG_COLOR; v.background_color = Color.BLACK; v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; v.ambient_light_color = Color(.6, .6, .6); w.add_child(e)
	v.tonemap_mode = Environment.TONE_MAPPER_LINEAR; const EXPOSE := 0.05; v.tonemap_exposure = EXPOSE      # so dark that only a dot 20 times too bright comes out white
	var s := DirectionalLight3D.new(); s.light_energy = 4.3; w.add_child(s); var c := Camera3D.new(); w.add_child(c); c.near = 0.05; root.msaa_3d = Viewport.MSAA_2X
	var B = load("res://deer/body.gd"); var K = load("res://deer/kin.gd"); B.ground_canopy = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8)); B._fill = Color(.42, .43, .45); await process_frame
	var land := Flat.new(); var deer := []; var R := RandomNumberGenerator.new(); R.seed = int(o.get("seed", "5"))
	for q in [[249, 4, false], [31, 3, true]]:
		var r := RandomNumberGenerator.new(); r.seed = q[0]; var b = B.new(); w.add_child(b); b.setup(land, {"look": K.born(r, q[2]), "age": q[1], "doe": q[2], "young": false, "button": false}, .8, 9); b.dress(true); b.fixed = 0; deer.append(b)
	var N := int(o.get("n", "40" if soft else "600")); var most := 0.0; var over := 0; var black: Image; var t0 := Time.get_ticks_msec(); var drew := 0.0
	for k in N + 3:
		var b = deer[k % 2]; deer[1 - k % 2].visible = false; b.visible = true; var side := k % 3      # sun behind him, beside him, in front
		s.rotation = Vector3(R.randf_range(-.5, -.05), [0.0, 1.3, PI][side], 0); var L := s.global_transform.basis.z
		b.pose(0.016, Vector3.ZERO, R.randf() * TAU, 0.0, ["up", "graze", "peer"][k / 7 % 3], R.randf_range(-.8, .8), 0.0, false, 0.0)
		var close := k % 5 != 4; var at: Vector3 = b.eyes() if close else b.heart(); var d: Vector3 = (-L * float([1.0, 0.3, 0.0][side]) + Vector3(R.randf_range(-.8, .8), R.randf_range(-.1, .5), R.randf_range(-.8, .8))).normalized(); c.fov = 10.0 if close else 30.0; c.look_at_from_position(at + d * 4.6, at)
		await process_frame; await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		if black == null or black.get_size() != im.get_size(): black = Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8)
		if k < 3: continue                 # the first frames are still being got ready
		var m: Dictionary = im.compute_image_metrics(black, false); var lit := Color(float(m.max) / 255.0, 0, 0).srgb_to_linear().r / EXPOSE; drew += float(m.mean); over += int(lit > MOST)
		if lit > most: most = lit; if o.has("out"): im.save_png(str(o.out).path_join("flash-brightest.png"))
	say(drew / N > 0.05, "he is really being drawn"); say(over == 0, "%d frames in %.0f s: the brightest dot was %s, and %d frames went over %.0f" % [N, (Time.get_ticks_msec() - t0) / 1000.0, "20 or more" if most > 19.5 else "%.1f" % most, over, MOST]); quit(bad)
