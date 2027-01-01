extends Node
## Looks for a newer version on the game's GitHub page and installs it when asked. Only ever runs from the start
## screen. An update is cut into pieces and only the ones that changed are fetched; the rest are copied from the version
## already here. The whole file is checked before it goes in, and the old one is kept in "Previous update".
const HOME := "https://raw.githubusercontent.com/JeremyTheEsh/Hunting-Limited/main/"
var g                                  # the game
var from := HOME; var dir := ""        # where updates come from, where the game lives
var state := "idle"                    # idle, checking, none, offer, loading, failed, done
var info := {}; var why := ""; var slot: VBoxContainer; var bar: ProgressBar; var line: Label; var ask := {}
var trust := TLSOptions.client()       # only real, signed pages. The checks use a page of their own
var clock := 0; var _then := 0         # its own time in ms, in which no frame counts for more than a quarter of a second: see _process()
var have := {}; var need := 0; var got := 0; var stop := false; var busy := false   # pieces we hold, bytes to fetch, bytes fetched

func setup(game) -> void:
	g = game; dir = OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ""
	if g.test.has("updates-from"): from = g.test["updates-from"]
	if g.test.has("updates-dir"): dir = g.test["updates-dir"]
	if FileAccess.file_exists("user://updated.json"):      # we have just come back from an update
		var j = JSON.parse_string(FileAccess.get_file_as_string("user://updated.json")); DirAccess.remove_absolute("user://updated.json")
		if j is Dictionary: info = j; state = "done" if str(j.get("version", "")) == g.VERSION else "failed"; why = "The update didn't take. You're still on %s." % g.VERSION
	if dir != "" and FileAccess.file_exists(dir.path_join("update.new")): DirAccess.remove_absolute(dir.path_join("update.new"))

static func newer(a: String, b: String) -> bool:
	var x := a.split("."); var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0; var q := int(y[i]) if i < y.size() else 0
		if p != q: return p > q
	return false

## One file from the page. Gives back an empty array if it can't be had.
## It's read by hand, a bit in every frame, because the engine's own way, HTTPRequest, has a fault in both its forms. With use_threads, a line that goes
## dead freezes the game for good as soon as you stop it, close the game or run out of time. Without, an answer is lost if the other side hangs up right
## behind it, and a game that can't hear of a new version can't be repaired by one.
func _fetch(what: String, most: int, wait: float) -> PackedByteArray:
	var mine := {"got": 0, "stop": false, "till": clock + int(wait * 1000.0)}; ask = mine; var url := from + what
	for hop in 9:                    # a page may send us on to another address, but never from a secure one to one that isn't
		var a: Array = await _answer(url, most, mine); mine.line.close(); mine.got = 0
		if a[0] == 200: return a[1]
		if not a[0] in [301, 302, 303, 307, 308] or a[2].get_slice("//", 0) != url.get_slice("//", 0): break
		url = a[2]
	return PackedByteArray()

## Asks for one address. Gives back what the page said (200 is good, 0 is no answer), the file, and where it sends us if it does.
func _answer(url: String, most: int, mine: Dictionary) -> Array:
	var host := url.get_slice("/", 2); var path := url.substr(url.find(host) + host.length()); var h := HTTPClient.new(); var b := PackedByteArray(); var code := 0; var to := ""; var asked := false; var to_end := false
	var heard := clock; var since := 0; var empty := 0; var zip := -1; h.read_chunk_size = 1 << 18; mine.line = h
	if g.test.has("updates-proxy"): h.set_https_proxy(g.test["updates-proxy"].get_slice(":", 0), int(g.test["updates-proxy"].get_slice(":", 1)))
	# A page has several addresses. Left alone, the engine waits half a minute for each, and where the newer kind (IPv6) is set up but dead, those come first
	ProjectSettings.set_setting("network/limits/tcp/connect_timeout_seconds", 4)
	h.connect_to_host(host.get_slice(":", 0), int(host.get_slice(":", 1)) if host.contains(":") else -1, trust if url.begins_with("https:") else null)
	while not mine.stop and clock < mini(mine.till, heard + 30000):      # a line that says nothing for half a minute is dead
		var s := h.get_status()
		if s in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING]:
			h.poll()
			if h.get_status() == s: await get_tree().process_frame
		elif s == HTTPClient.STATUS_CONNECTED and not asked:
			asked = true; h.request(HTTPClient.METHOD_GET, path if path.begins_with("/") else "/" + path, ["Accept-Encoding: identity"])
		elif code == 0 and s in [HTTPClient.STATUS_BODY, HTTPClient.STATUS_CONNECTED]:      # it has answered, with a file behind it or without
			code = h.get_response_code(); to_end = h.get_response_body_length() < 0 and not h.is_response_chunked(); since = Time.get_ticks_usec()
			for q in h.get_response_headers():
				var v := q.substr(q.find(":") + 1).strip_edges()
				if q.to_lower().begins_with("location:"): to = v
				elif q.to_lower().begins_with("content-encoding:"): zip = {"gzip": FileAccess.COMPRESSION_GZIP, "x-gzip": FileAccess.COMPRESSION_GZIP, "deflate": FileAccess.COMPRESSION_DEFLATE}.get(v.to_lower(), -1)      # not what was asked for, but it can be read
			if code != 200: return [code, b, url.trim_suffix(path) + to if to.begins_with("/") else to]
			if h.get_response_body_length() > most: break
		elif s == HTTPClient.STATUS_BODY:
			# Never poll() in here. It first looks if the line is still there, and if not, throws away what has already come
			var bit := h.read_response_body_chunk(); b.append_array(bit); mine.got = b.size(); empty = empty + 1 if bit.is_empty() else 0
			if b.size() > most: break
			if not bit.is_empty() or h.is_response_chunked(): heard = clock
			# everything that's here is taken, but no frame is held up more than a few ms. An answer in portions shows each one only when it's all here
			if h.get_status() == s and (empty > (60 if h.is_response_chunked() else 0) or Time.get_ticks_usec() - since > 4000): await get_tree().process_frame; since = Time.get_ticks_usec(); empty = 0
		elif s != HTTPClient.STATUS_CONNECTED and not to_end: break
		else: return [code, b if zip < 0 or b.is_empty() else b.decompress_dynamic(most, zip), ""]      # all of it is here, or the line is gone
	return [0, b, ""]

func _read(b: PackedByteArray) -> Dictionary:
	var j = JSON.parse_string(b.get_string_from_utf8()) if not b.is_empty() else null
	if not (j is Dictionary) or str(j.get("sha256", "")).length() != 64 or not (j.get("pieces") is Array): return {}
	for q in j.pieces:
		if not (q is Array) or q.size() != 2 or str(q[0]).length() != 64 or not str(q[0]).is_valid_hex_number() or int(q[1]) <= 0 or int(q[1]) > 64000000: return {}
	return j

func check() -> void:
	if dir == "" or busy or state in ["loading", "offer", "ready"]: return
	busy = true
	if state == "idle" or state == "none": state = "checking"
	_draw(); var j := _read(await _fetch("version.json", 1 << 20, 30.0))
	if not j.is_empty() and newer(str(j.get("version", "0")), g.VERSION):
		have = _layout(_read(await _fetch("versions/%s.json" % g.VERSION, 1 << 20, 30.0))); info = j; need = 0
		for q in j.pieces: need += 0 if have.has(q[0]) else int(q[1])
		state = "offer"
	elif state == "checking": state = "none"
	busy = false; _draw()

## Where each piece sits in the version we already have
func _layout(j: Dictionary) -> Dictionary:
	var o := {}; var at := 0; var f := FileAccess.open(dir.path_join("update.pck"), FileAccess.READ)
	if j.is_empty() or f == null or f.get_length() != int(j.size): return o
	for q in j.pieces: o[q[0]] = at; at += int(q[1])
	return o

static func sha(b: PackedByteArray) -> String: var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(b); return h.finish().hex_encode()

func start() -> void:
	if state == "loading" or not info.has("pieces"): return
	state = "loading"; stop = false; got = 0; _draw()
	var out := FileAccess.open(dir.path_join("update.new"), FileAccess.WRITE); var room := "Couldn't save the update here. Move the game folder somewhere like Documents, and check there's room on the drive."
	if out == null: _fail(room); return
	var old := FileAccess.open(dir.path_join("update.pck"), FileAccess.READ)
	var hunted := false              # nothing is fetched or copied during a hunt, so it can't make the woods stutter
	for q in info.pieces:
		while g.playing: hunted = true; await get_tree().process_frame
		var b := PackedByteArray(); var n := int(q[1])
		if old and have.has(q[0]): old.seek(int(have[q[0]])); b = old.get_buffer(n)
		if b.size() != n or sha(b) != q[0]:
			if have.has(q[0]): need += n
			for go in 3:                 # a bad line gets three tries at each piece
				b = await _fetch("pieces/" + str(q[0]), n + 4096, 600.0)
				if stop or (b.size() == n and sha(b) == q[0]): break
				await get_tree().create_timer(1.5).timeout
				if stop: break
			if stop: out.close(); _drop(); state = "offer"; _draw(); return
			if b.size() != n or sha(b) != q[0]: out.close(); _fail("The download didn't come through whole. Nothing was changed."); return
			got += n
		else: await get_tree().process_frame
		if stop: out.close(); _drop(); state = "offer"; _draw(); return
		if not out.store_buffer(b): out.close(); _fail(room); return
	out.close(); if old: old.close()
	if hunted or g.playing: state = "ready"; _draw(); return      # went hunting meanwhile: ask before restarting
	_install()

func _exit_tree() -> void: if ask.has("line"): ask.line.close()
func cancel() -> void: stop = true; ask.stop = true

func _drop() -> void:
	if FileAccess.file_exists(dir.path_join("update.new")): DirAccess.remove_absolute(dir.path_join("update.new"))
func _fail(s: String) -> void: _drop(); why = s; state = "failed"; _draw()

func _install() -> void:
	if FileAccess.get_sha256(dir.path_join("update.new")) != str(info.sha256).to_lower(): _fail("The update didn't go together right. Nothing was changed."); return
	if not swap(dir.path_join("update.new")): _fail("Couldn't put the update in place. Close any other copy of the game and try again."); return
	var o := FileAccess.open("user://updated.json", FileAccess.WRITE); o.store_string(JSON.stringify({"version": info.version, "notes": info.get("notes", [])})); o.close(); again()

## Old version to "Previous update", new one in. If the second half fails, the old one goes back.
func swap(f: String) -> bool:
	var now := dir.path_join("update.pck"); var keep := dir.path_join("Previous update"); var old := keep.path_join("update.pck")
	DirAccess.make_dir_recursive_absolute(keep)
	if FileAccess.file_exists(now):
		if FileAccess.file_exists(old) and DirAccess.remove_absolute(old) != OK: return false
		if DirAccess.rename_absolute(now, old) != OK: return false
		var n := FileAccess.open(keep.path_join("version.txt"), FileAccess.WRITE)
		if n: n.store_string(g.VERSION); n.close()
	if DirAccess.rename_absolute(f, now) == OK: return true
	if FileAccess.file_exists(old): DirAccess.rename_absolute(old, now)
	return false

## Which version is kept, or "" if there is none that could update itself again
func last() -> String:
	if dir == "" or not FileAccess.file_exists(dir.path_join("Previous update/update.pck")) or not FileAccess.file_exists(dir.path_join("Previous update/version.txt")): return ""
	return FileAccess.get_file_as_string(dir.path_join("Previous update/version.txt")).strip_edges().left(12)
## Trade places with the version before this one
func go_back() -> void:
	if state == "loading": return
	var t := dir.path_join("update.new")
	if DirAccess.rename_absolute(dir.path_join("Previous update/update.pck"), t) == OK and swap(t): again()

func again() -> void:
	print("installed, restarting")
	if not g.test.has("updates-stay"): OS.create_process(OS.get_executable_path(), ["--headless", "--", "--updates-go", "--updates-from=http://127.0.0.1:1/"] if g.test.has("updates-go") else [])
	get_tree().quit()

# ---------------------------------------------------------------- on the start screen
func card(v: Node) -> void:
	slot = VBoxContainer.new(); slot.add_theme_constant_override("separation", 8); v.add_child(slot); _draw()

func _notes(most: int) -> String:
	var n = info.get("notes", []); var o := ""
	if n is Array: for i in mini(n.size(), most): o += ("\n" if o else "") + str(n[i]).left(62)
	return o

func _draw() -> void:
	if g == null: return
	if g.test.has("updates-go"): _rehearse()
	if not is_instance_valid(slot): return
	for c in slot.get_children(): c.queue_free()
	bar = null; slot.visible = true; var warm := Color(0.95, 0.72, 0.42); var soft := Color(0.80, 0.77, 0.69)
	var mb := maxi(1, roundi(need / 1e6)); var vn := str(info.get("version", "")).left(12)
	match state:
		"offer":
			g._lab(slot, "Version %s is out" % vn, 20, warm); if _notes(2) != "": g._lab(slot, _notes(2), 15, soft)
			g._btn(slot, "Update now (%d MB)" % mb, start, true)
		"loading":
			line = g._lab(slot, "Getting version %s" % vn, 18, warm); bar = ProgressBar.new(); bar.max_value = 100; bar.custom_minimum_size = Vector2(0, 22); bar.show_percentage = false; bar.add_theme_stylebox_override("background", g._style(Color(1, 1, 1, 0.10), 0)); bar.add_theme_stylebox_override("fill", g._style(Color(0.62, 0.37, 0.16), 0)); slot.add_child(bar)
			g._btn(slot, "Stop", cancel)
		"ready":
			g._lab(slot, "Version %s is downloaded" % vn, 18, warm); g._btn(slot, "Restart and update", _install, true)
		"failed":
			g._lab(slot, why, 16, warm); if info.has("pieces") and newer(vn, g.VERSION): g._btn(slot, "Try again", start)
		"done":
			g._lab(slot, "Updated to version %s" % vn, 20, warm); if _notes(2) != "": g._lab(slot, _notes(2), 15, soft)
		_: slot.visible = false

func _process(_dt: float) -> void:
	# The start screen asks for news before its first picture is drawn, and a slow computer can take longer over that than a page is given to answer
	var now := Time.get_ticks_msec(); clock += mini(now - _then, 250); _then = now
	if state == "loading" and is_instance_valid(bar):
		var n := got + int(ask.get("got", 0)); bar.value = 100.0 * n / maxf(need, 1.0)
		line.text = "Getting version %s, %.1f of %.1f MB" % [str(info.version).left(12), minf(n, need) / 1e6, need / 1e6]

## Test only: prints each step, takes a picture of it, and presses Update by itself
var seen := ""
func _rehearse() -> void:
	if state == seen or seen == "show": return
	seen = state
	if g.test.has("updates-show"):      # every version of the card, without the woods behind it
		get_viewport().disable_3d = true; info = {"version": "1.1", "pieces": [], "notes": ["Deer look around more before they step out of the brush", "New sounds for the bow and for footsteps on frozen ground", "The third trail camera no longer runs out of battery early"]}
		need = 5540000; got = 2310000
		for q in ["loading", "failed", "ready", "done"]:
			seen = q; state = q; why = "Couldn't save the update here. Move the game folder somewhere like Documents, and check there's room on the drive."; g._menu()
			for i in 4: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/show-%s.png" % [g.test["updates-show"], q])
		g._page("Settings", g._setup_page)
		for i in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/show-settings.png" % g.test["updates-show"]); get_tree().quit(); return
	print("updater: ", state, " ", info.get("version", ""), " ", why if state == "failed" else "")
	if g.test.has("updates-pics"):
		if g.test.has("updates-flat"): get_viewport().disable_3d = true
		if state == "loading": await get_tree().create_timer(30.0).timeout
		for i in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s-%s.png" % [g.test["updates-pics"], g.VERSION, state])
	if g.test.has("updates-back") and last() != "": go_back(); return
	if state == "loading" and g.test.has("updates-hunt"): g.playing = true; print("hunting"); await get_tree().create_timer(6.0).timeout; print("back, got ", got); g.playing = false
	if state == "loading" and g.test.has("updates-stop"): await get_tree().create_timer(1.5).timeout; print("stopping, got ", got); g.test.clear(); cancel(); await get_tree().create_timer(3.0).timeout; print("then ", state, " new file there: ", FileAccess.file_exists(dir.path_join("update.new"))); get_tree().quit(); return
	if state == "ready": print("asks first"); _install(); return
	if state == "offer": start()
	elif state in ["none", "failed", "done"]: get_tree().quit()
