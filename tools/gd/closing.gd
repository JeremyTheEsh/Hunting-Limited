extends SceneTree
## Things that used to freeze or crash the game, or pile up in its memory: an update page that takes the call and never answers,
## a camera picture still opening as the game closes, and deer that hold on to each other as a hunt is cleared away. And things that go wrong
## without a sound: two camera pictures asked for at once, and news of an update that's there but never heard. Every line should start with ok,
## and it has to end by itself, with 0. HL_PAGE is the address of a page that never answers.
var bad := 0
func say(good: bool, what: String) -> void: print(("ok     " if good else "WRONG  ") + what); if not good: bad += 1
## A secure page, made here. It hangs up right behind its answer: asked the engine's own way, such an answer is lost. It's asked as it should be, by a game
## so slow to draw its first picture that the page's time is over by the clock on the wall, for a file that has moved, for one that comes zipped though
## nobody asked for that, and by a name whose first address leads nowhere (localhost is ::1 first on most computers, and this page is only at 127.0.0.1)
func _page(up: Node) -> void:
	var c := Crypto.new(); var key := c.generate_rsa(2048); var me := TLSOptions.server(key, c.generate_self_signed_certificate(key, "CN=localhost,O=A check,C=US")); var door := TCPServer.new(); door.listen(0, "127.0.0.1")
	var says := PackedByteArray(); says.resize(15000); says.fill(65); var was: String = up.from; var real: TLSOptions = up.trust; up.trust = TLSOptions.client_unsafe()
	for q in [["here", 10.0, 0, "an answer is heard even if the page hangs up right behind it"], ["here", 3.0, 3200, "and even if the game takes longer over its first picture than the page is given"], ["moved", 10.0, 0, "a page that only says where the file is now is followed there"],
			["zipped", 10.0, 0, "an answer that comes zipped is unzipped"], ["here", 30.0, 0, "a page is reached even if its first address leads nowhere"]]:
		up.from = "https://%s:%d/" % ["localhost" if q[3].contains("address") else "127.0.0.1", door.get_local_port()]; var heard := []; var listen := func() -> void: heard.append(await up._fetch(q[0], 1 << 20, q[1]))
		listen.call(); OS.delay_msec(q[2]); var lines := []; var t0 := Time.get_ticks_msec()      # lines: [the line, the same made secure, what was asked on it]
		while heard.is_empty() and Time.get_ticks_msec() - t0 < 15000:
			await process_frame
			if door.is_connection_available(): var tcp := door.take_connection(); var safe := StreamPeerTLS.new(); safe.accept_stream(tcp, me); lines.append([tcp, safe, ""])
			for o in lines:
				if o[1] == null: continue
				o[0].poll(); if o[0].get_status() == StreamPeerTCP.STATUS_CONNECTED: o[1].poll()
				if o[1].get_status() != StreamPeerTLS.STATUS_CONNECTED: continue
				if o[1].get_available_bytes() > 0: o[2] += o[1].get_utf8_string(o[1].get_available_bytes())
				if not o[2].contains("\r\n\r\n"): continue
				if o[2].begins_with("GET /moved "): o[1].put_data("HTTP/1.1 302 Found\r\nLocation: /here\r\n\r\n".to_utf8_buffer()); o[2] = ""
				else:
					var zip: bool = o[2].begins_with("GET /zipped "); var b := says.compress(FileAccess.COMPRESSION_GZIP) if zip else says
					o[1].put_data(("HTTP/1.1 200 OK\r\n%sContent-Length: %d\r\n\r\n" % ["Content-Encoding: gzip\r\n" if zip else "", b.size()]).to_utf8_buffer() + b); o[0].disconnect_from_host(); o[1] = null
		say(heard.size() == 1 and heard[0] == says, q[3])
	up.from = was; up.trust = real; door.stop()
## Ties all of them together in every way the game does, and gives back a way to see later whether they are still there
func _tied(g) -> Array:
	g.herd[0].lead = g.herd[-1]; for a in g.herd: for b in g.herd: if a != b: a.nudged[b] = true
	return g.herd.map(func(d): return weakref(d))

func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); while current_scene == null or current_scene.panel == null: await process_frame
	var g = current_scene; var up = g.updater; up.from = OS.get_environment("HL_PAGE")
	# ---- a buck and the doe he runs after hold on to each other, and so do a fawn and the doe she follows once one has set the other running
	g.new_hunt(84); var on := false; for i in 60: if not on: on = g._start_chase()
	var pair: int = g.herd.filter(func(d): return d.mate != null).size(); var all_ := _tied(g); g.new_hunt(85); await process_frame
	say(pair == 2 and all_.size() > 2 and all_.all(func(w: WeakRef) -> bool: return w.get_ref() == null), "deer that chase, follow or scare each other are let go for good when the hunt is over")
	# ---- the page that never answers
	var t0 := Time.get_ticks_msec(); var got: PackedByteArray = await up._fetch("a", 1000, 1.0); say(got.is_empty() and Time.get_ticks_msec() - t0 < 10000, "an update page that never answers is given up when its time is over")
	var back := [false]; var one_more := func() -> void: await up._fetch("b", 1000, 600.0); back[0] = true
	t0 = Time.get_ticks_msec(); one_more.call(); while Time.get_ticks_msec() - t0 < 500: await process_frame
	up.cancel(); await process_frame; await process_frame; say(back[0], "and can be stopped by hand")
	await _page(up)
	# ---- and now the game closes with one of those still open, and a picture just being taken
	t0 = Time.get_ticks_msec(); up._fetch("c", 1000, 600.0); while Time.get_ticks_msec() - t0 < 500: await process_frame
	var e: Vector2 = g.feet; var one := {"x": e.x, "z": e.y, "yaw": 0.0, "photos": [{"day": 0, "min": 500, "who": "doe", "x": e.x, "z": e.y - 6.0, "yaw": 1.2, "head": "up"}]}
	g._look_photos(one, 0, true); await process_frame; g._look_photos(one, 0, true); for i in 3: await process_frame
	say(g.get_children().filter(func(q): return "fixed" in q and q.fixed == 1).size() == 1, "two camera pictures asked for at once are taken one after the other")
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d WRONG" % bad)); quit(bad)
