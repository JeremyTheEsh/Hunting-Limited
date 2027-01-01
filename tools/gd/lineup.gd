extends SceneTree
## Deer on plain ground in good light, one picture each.   -- --out=<folder> --deer=seed:age:kind:head:turn:speed:steps:view,...
## kind: b buck, d doe, f fawn, t button buck.   head: up graze down nibble peer walk trail flag.   view: full side tq face rear head hoof high front back3 far (or several, side+head)
## --fixed=0 to 4 draws him the way he looks close up (0) or far away (4), whatever the real distance: a good way to see that every version of his skin is whole
class Flat extends Land:
	func height(_x: float, _z: float) -> float: return 0.0
func _initialize() -> void:
	var o := {}; for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var w := Node3D.new(); root.add_child(w); var e := WorldEnvironment.new(); e.environment = Environment.new(); var sk := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(.30, .36, .42); pm.sky_horizon_color = Color(.52, .53, .50); pm.ground_horizon_color = Color(.40, .38, .33); pm.ground_bottom_color = Color(.2, .18, .15); sk.sky_material = pm; e.environment.background_mode = Environment.BG_SKY; e.environment.sky = sk; e.environment.fog_enabled = true; e.environment.fog_density = 0.012; e.environment.fog_light_color = Color(.48, .49, .46); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.56, .58, .61); e.environment.ambient_light_energy = 1.05; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment.tonemap_exposure = 1.74; e.environment.adjustment_enabled = true; e.environment.adjustment_contrast = 1.14; e.environment.adjustment_saturation = 1.12; e.environment.ssao_enabled = true; e.environment.ssao_intensity = 2.4; e.environment.ssao_power = 1.6; w.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-.62, float(o.get("sun", "-0.6")), 0); s.light_energy = 5.0; s.light_color = Color(1, .93, .82); s.shadow_enabled = true; w.add_child(s)
	var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = Vector2(60, 60); var gm := StandardMaterial3D.new(); gm.albedo_texture = load("res://tex/turf.png"); gm.albedo_color = Color(.50, .50, .46); gm.uv1_scale = Vector3(16, 16, 16); gm.roughness = 0.95; g.material_override = gm; w.add_child(g)
	var c := Camera3D.new(); w.add_child(c); c.near = 0.05; root.msaa_3d = Viewport.MSAA_4X; var B = load("res://deer/body.gd"); var K = load("res://deer/kin.gd"); B.ground_canopy = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8)); B._fill = Color(.42, .43, .45); await process_frame
	var land = Flat.new(); var n := 0
	for q in (o.deer as String).split(","):
		var f := q.split(":"); var r := RandomNumberGenerator.new(); r.seed = int(f[0]); var kd := f[2]; var look: Dictionary = K.born(r, kd in ["d", "f"]); if o.has("patch"): look.patch = float(o.patch)
		var b = B.new(); w.add_child(b); b.setup(land, {"look": look, "age": int(f[1]), "doe": kd in ["d", "f"], "young": kd in ["f", "t"], "button": kd == "t"}, float(o.get("rut", "0.8")), 9); b.dress(true); if o.has("fixed"): b.fixed = int(o.fixed)
		var turn := float(f[4]) if f.size() > 4 else 0.0; var head: String = f[3] if f.size() > 3 else "up"
		for k in int(f[6]) if f.size() > 6 else 90: b.pose(0.05, Vector3(0, 0, 0), PI / 2 + turn, float(f[5]) if f.size() > 5 else 0.0, head, 0.95 * sin(float(f[0]) * 2.3) if head == "up" else 0.0, 0.0, head == "flag", 0.0)
		print(n, " ", kd, " ", int(f[1]), " ", "" if not look.has("horn") or kd == "t" else str(K.Horns.name_of(K.rack(look, maxi(int(f[1]), 1)))), " ", K.tell(look, int(f[1]) if kd != "t" else -1), " size %.2f" % b.sc)
		for v in (f[7] if f.size() > 7 else (o.get("view", "side") as String)).split("+"):
			var z: Array = {"full": [Vector3(-2.2, 1.35, 3.7), Vector3(-0.12, .98, 0), 29], "side": [Vector3(0.05, 1.05, 4.2), Vector3(-0.10, .74, 0), 24], "tq": [Vector3(-2.7, 1.25, 2.9), Vector3(-.12, .74, 0), 26], "face": [Vector3(-2.05, 1.30, 1.05), Vector3(-.70, 1.12, 0), 26], "rear": [Vector3(2.7, 1.3, 2.3), Vector3(.1, .74, 0), 28], "head": [Vector3(-.72, 1.16, 1.5), Vector3(-.70, 1.13, 0), 27], "hoof": [Vector3(.55, .40, 1.3), Vector3(.44, .26, 0), 34], "high": [Vector3(-2.2, 4.2, 3.6), Vector3(0, .70, 0), 26], "front": [Vector3(-4.0, 1.2, .9), Vector3(-.1, .76, 0), 24], "back3": [Vector3(3.2, 1.4, 2.0), Vector3(0, .72, 0), 25], "far": [Vector3(-6, 3, 12), Vector3(0, .7, 0), 20]}[v]
			c.fov = z[2]; var k2: float = b.sc; c.position = z[0] * k2; c.look_at(z[1] * k2)
			for _w in 3: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%02d_%s.png" % [o.get("out", "user://"), n, v])
		b.queue_free(); await process_frame; n += 1
	quit()
