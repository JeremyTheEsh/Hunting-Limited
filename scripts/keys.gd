extends RefCounted
## What every key does. Each action can have two keys (or mouse buttons), and the player can change all of them.
## A key is kept as its place on the keyboard; a mouse button is kept as a minus number.
const LMB := -1; const RMB := -2; const MMB := -3
const LIST := [
	["Getting around", [["fwd", "Walk forward, or climb up", KEY_W, KEY_UP], ["back", "Walk back, or climb down", KEY_S, KEY_DOWN], ["left", "Step left", KEY_A, KEY_LEFT], ["right", "Step right", KEY_D, KEY_RIGHT], ["quiet", "Crouch and move quietly", KEY_SHIFT, 0], ["fast", "Walk fast (loud, and you'll sweat)", KEY_CTRL, 0], ["act", "Do whatever is in reach: climb, tag, check a camera", KEY_SPACE, 0]]],
	["Shooting", [["draw", "Draw and hold. Let go to let down", RMB, 0], ["use", "Shoot, or use what's in your hand", LMB, 0], ["bow", "Bow in hand, or hung up", KEY_1, KEY_B]]],
	["Calls", [["mert", "Mert, to stop a walking deer", KEY_E, 0], ["grunt", "Grunt tube", KEY_2, KEY_G], ["bleat", "Doe bleat", KEY_8, KEY_X], ["rattle", "Rattling antlers", KEY_9, KEY_V]]],
	["Gear", [["range", "Rangefinder", KEY_3, KEY_R], ["binos", "Binoculars", KEY_4, KEY_Q], ["powder", "Wind powder", KEY_5, KEY_F], ["compass", "Compass, watch and thermometer", KEY_6, 0], ["lamp", "Headlamp: red, then bright if pressed again right away", KEY_L, 0]]],
	["Scouting", [["map", "Paper map", KEY_M, KEY_7], ["camera", "Hang a trail camera on the tree in front of you", KEY_C, 0], ["tack", "Push a reflector tack into the tree in front of you, or pull it out", KEY_K, 0], ["mock", "Make a scrape of your own under a young tree", KEY_N, 0], ["stand", "Take out a stand or blind, or take one down at its foot", KEY_J, 0]]],
	["Time", [["wait", "Let time run until you hear something, if this save allows it", KEY_Z, 0]]]]
static var now := {}             # action -> [first key, second key]
static func load_(saved: Dictionary) -> void:
	now = {}; var used := {}
	for g in LIST: for a in g[1]: var s = saved.get(a[0]); now[a[0]] = [int(s[0]), int(s[1])] if s is Array and s.size() == 2 else []; for k in now[a[0]]: used[k] = true
	for g in LIST: for a in g[1]: if now[a[0]].is_empty(): now[a[0]] = [0 if used.has(a[2]) else a[2], 0 if used.has(a[3]) else a[3]]      # something new since these were saved: it never takes a key you already use
static func has(k: int) -> String:
	for a in now: if k != 0 and k in now[a]: return a
	return ""
## Put a key on an action. If something else was using it, that lets go of it, and its name comes back
static func bind(a: String, slot: int, k: int) -> String:
	var was := has(k); if was != "": now[was][now[was].find(k)] = 0
	now[a][slot] = k; return was if was != a else ""
static func held(a: String) -> bool:
	for k: int in now.get(a, []):
		if k > 0 and (Input.is_physical_key_pressed(k) or k in [KEY_SHIFT, KEY_CTRL, KEY_ALT] and Input.is_key_pressed(k)) or k < 0 and Input.is_mouse_button_pressed(-k): return true
	return false
static func code(e: InputEvent) -> int:
	if e is InputEventKey: return e.physical_keycode if e.physical_keycode != 0 else e.keycode
	return -e.button_index if e is InputEventMouseButton else 0
static func which(e: InputEvent) -> String: return has(code(e))
static func key_name(k: int) -> String:
	if k == 0: return "-"
	if k < 0: return {-1: "Left mouse", -2: "Right mouse", -3: "Middle mouse", -4: "Wheel up", -5: "Wheel down", -8: "Mouse back", -9: "Mouse forward"}.get(k, "Mouse %d" % -k)
	var c := k; if DisplayServer.get_name() != "headless" and k < KEY_SPECIAL: c = DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(c if c != 0 else k)
## The key to tell the player about
static func nm(a: String) -> String:
	for k: int in now.get(a, []): if k != 0: return key_name(k)
	return "(no key set)"
