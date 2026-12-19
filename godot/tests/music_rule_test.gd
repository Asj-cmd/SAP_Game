extends SceneTree
## When the menu music plays (PT3-1): menu, lobby and results yes; a match, the
## end sequence and any screen nobody added to the rule no. PT13-2: the fades, driven
## through `GameAudio.music_step` screen by screen, always end playing at
## MUSIC_MENU_DB on a music screen and paused at MUSIC_SILENT_DB on a silent one,
## whatever happened on the way (quick switches, a switch mid-fade, no player yet,
## loop wraps, a player that stopped or paused by itself).
##
##   godot --headless --path godot --script res://tests/music_rule_test.gd

const EXPECTED_CHECKS: int = 109
## Frames of the simulated game loop (60 fps).
const DT: float = 1.0 / 60.0

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Music rule ===")
	# screen, music wanted
	var cases: Array[Array] = [
		[&"menu", true], [&"lobby", true], [&"results", true],
		[&"match", false], [&"end_sequence", false], [&"pause", false], [&"", false],
	]
	for case: Array in cases:
		_check(GameAudio.music_wanted(case[0]) == case[1],
			"%s: expected wanted %s" % [case[0], case[1]])
	_fade_sequences()
	_mid_fade_volume()
	_self_heal()
	_loop_wraps()
	_voice_picks()
	_pans()
	_focus_recoveries()
	var ran: int = _passed + _failed
	if ran != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d" % [ran, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		_failures.append(what)

## The menu at boot, as GameAudio._ready leaves it.
func _boot() -> Dictionary:
	return {"volume_db": GameAudio.MUSIC_MENU_DB, "paused": false, "playing": true, "position": 0.0}

## Steps `state` through `steps` ([screen, seconds] each) at DT a frame.
func _drive(state: Dictionary, steps: Array) -> Dictionary:
	for step: Array in steps:
		var frames: int = int(round(float(step[1]) / DT))
		for i: int in frames:
			state = GameAudio.music_step(state, step[0], DT)
	return state

## Four checks (three on a silent screen): the end state is what the last screen wants.
func _check_end(name: String, state: Dictionary, last: StringName) -> void:
	var wanted: bool = GameAudio.music_wanted(last)
	var volume: float = float(state["volume_db"])
	if wanted:
		_check(bool(state["playing"]), "%s: not playing" % name)
		_check(not bool(state["paused"]), "%s: paused" % name)
		_check(is_equal_approx(volume, GameAudio.MUSIC_MENU_DB), "%s: volume %.2f" % [name, volume])
	else:
		_check(bool(state["paused"]), "%s: not paused" % name)
		_check(is_equal_approx(volume, GameAudio.MUSIC_SILENT_DB), "%s: volume %.2f" % [name, volume])
	_check(is_finite(float(state["position"])) and float(state["position"]) < GameAudio.MUSIC_LOOP_END,
		"%s: position %.2f" % [name, float(state["position"])])

func _fade_sequences() -> void:
	# name, start state, [screen, seconds]...
	var quick_to_match: Array = []
	var quick_to_menu: Array = []
	for i: int in 5:
		quick_to_match.append([&"match" if i % 2 == 0 else &"menu", 0.1])
	for i: int in 6:
		quick_to_menu.append([&"match" if i % 2 == 0 else &"menu", 0.1])
	var rows: Array[Array] = [
		["menu > match > menu", _boot(), [[&"menu", 3.0], [&"match", 5.0], [&"menu", 3.0]]],
		["menu > lobby > match > end > results > menu", _boot(), [[&"menu", 3.0], [&"lobby", 3.0],
			[&"match", 30.0], [&"end_sequence", 10.0], [&"results", 3.0], [&"menu", 3.0]]],
		["five switches 0.1 s apart, then match", _boot(), quick_to_match + [[&"match", 2.0]]],
		["six switches 0.1 s apart, then menu", _boot(), quick_to_menu + [[&"menu", 2.0]]],
		["menu > match, back to menu mid fade-out", _boot(), [[&"match", 0.5], [&"menu", 2.0]]],
		["match, menu mid fade-in, back to match", _boot(), [[&"match", 3.0], [&"menu", 0.5],
			[&"match", 2.0]]],
		["set_screen before the player exists: menu", {}, [[&"menu", 2.0]]],
		["set_screen before the player exists: match", {}, [[&"match", 2.0]]],
		["results straight to menu", _boot(), [[&"results", 3.0], [&"menu", 3.0]]],
	]
	for row: Array in rows:
		var steps: Array = row[2]
		var end: Dictionary = _drive(row[1], steps)
		_check_end(row[0], end, (steps[steps.size() - 1] as Array)[0])

## A fade is linear in dB from where it is: half way out after half the fade, and a
## switch back mid-fade starts from there, not from either end.
func _mid_fade_volume() -> void:
	var half: Dictionary = _drive(_boot(), [[&"match", 0.5]])
	var middle: float = (GameAudio.MUSIC_MENU_DB + GameAudio.MUSIC_SILENT_DB) * 0.5
	_check(absf(float(half["volume_db"]) - middle) < 1.5, "half fade-out at %.2f" % float(half["volume_db"]))
	_check(not bool(half["paused"]), "paused mid fade-out (must still be heard)")
	var back: Dictionary = _drive(half, [[&"menu", 0.25]])
	var expected: float = middle + (GameAudio.MUSIC_MENU_DB - GameAudio.MUSIC_SILENT_DB) * 0.25
	_check(absf(float(back["volume_db"]) - expected) < 1.5,
		"switch back mid fade: %.2f, expected %.2f" % [float(back["volume_db"]), expected])

## A music screen puts right a player that stopped, paused or went silent on its
## own, with no switch of screen to start a fade.
func _self_heal() -> void:
	var stuck: Array[Array] = [
		["stopped on the menu", {"volume_db": 0.0, "paused": false, "playing": false, "position": 50.0}],
		["paused on the menu", {"volume_db": 0.0, "paused": true, "playing": true, "position": 50.0}],
		["paused at -80 on the menu", {"volume_db": -80.0, "paused": true, "playing": true, "position": 50.0}],
		["volume not finite", {"volume_db": NAN, "paused": false, "playing": true, "position": 50.0}],
	]
	for row: Array in stuck:
		var one: Dictionary = GameAudio.music_step(row[1], &"menu", DT)
		_check(bool(one["playing"]) and not bool(one["paused"]), "%s: not resumed in one frame" % row[0])
		var later: Dictionary = _drive(one, [[&"menu", 1.1]])
		_check(is_equal_approx(float(later["volume_db"]), GameAudio.MUSIC_MENU_DB),
			"%s: volume %.2f after a fade" % [row[0], float(later["volume_db"])])
	# It resumes where it was, not from the start.
	var resumed: Dictionary = GameAudio.music_step(stuck[0][1], &"menu", DT)
	_check(float(resumed["position"]) > 49.9, "resumed at %.2f, not 50" % float(resumed["position"]))
	# Silent screens leave a stopped player stopped.
	var quiet: Dictionary = _drive({"volume_db": 0.0, "paused": false, "playing": false}, [[&"match", 2.0]])
	_check(not bool(quiet["playing"]) or bool(quiet["paused"]), "a stopped player started under a match")

## A voice record for `GameAudio.pick_voice`.
func _voice(busy: bool, klass: StringName, db: float = -10.0, started: int = 0) -> Dictionary:
	return {"busy": busy, "klass": klass, "db": db, "started": started}

## `count` voices: the first `busy_steps` busy with steps (started 10, 11, ...),
## then `busy_minor` busy minor sounds, then `busy_key` busy key sounds, the rest free.
func _voices(count: int, busy_steps: int, busy_minor: int = 0, busy_key: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in count:
		if i < busy_steps:
			out.append(_voice(true, GameAudio.CLASS_STEP, -15.0, 10 + i))
		elif i < busy_steps + busy_minor:
			out.append(_voice(true, GameAudio.CLASS_MINOR, -20.0 - i, 5))
		elif i < busy_steps + busy_minor + busy_key:
			out.append(_voice(true, GameAudio.CLASS_KEY, -5.0, 1))
		else:
			out.append(_voice(false, GameAudio.CLASS_MINOR))
	return out

## PT15-1: who gets a voice. A 4v4 moment (8 runners, ~1.1 step voices each, plus
## landings) can never leave a bust, a grab or a jingle without a voice.
func _voice_picks() -> void:
	var n: int = GameAudio.POOL_SIZE
	var key: StringName = GameAudio.CLASS_KEY
	var step: StringName = GameAudio.CLASS_STEP
	var minor: StringName = GameAudio.CLASS_MINOR
	var fixed: StringName = GameAudio.CLASS_FIXED
	# Every voice busy: 4 steps (the cap), the rest key / minor sounds.
	var full: Array[Dictionary] = _voices(n, 4, 1, n - 5)
	var all_key: Array[Dictionary] = _voices(n, 0, 0, n)
	var all_steps_plus: Array[Dictionary] = _voices(n, 4, n - 4)
	# name, voices, class, db, expected index (-1 dropped)
	var rows: Array[Array] = [
		["empty pool, a step", _voices(n, 0), step, -13.0, 0],
		["empty pool, a key sound", _voices(n, 0), key, -2.0, 0],
		["3 steps busy, a 4th step", _voices(n, 3), step, -13.0, 3],
		["4 steps busy, a 5th step is dropped (cap)", _voices(n, 4), step, -13.0, -1],
		["a step at -41 dB is dropped", _voices(n, 0), step, -41.0, -1],
		["a step at -39 dB plays", _voices(n, 0), step, -39.0, 0],
		["a landing counts as a step at the cap", _voices(n, 4), step, -6.0, -1],
		["4v4 crowd, every voice busy: a seize steals the oldest step", full, key, -2.0, 0],
		["4v4 crowd, every voice busy: a jingle steals the oldest step", full, fixed, -3.0, 0],
		["every voice busy, a step: dropped", full, step, -13.0, -1],
		["every voice busy, a minor: dropped", full, minor, -13.0, -1],
		["key / fixed voices are never stolen", all_key, key, -2.0, -1],
		["no step busy: a key sound steals the quietest minor", _voices(n, 0, 3, n - 3), key, -2.0, 2],
		["steps before minors", all_steps_plus, key, -2.0, 0],
		["3 free voices are kept: a step is refused", _voices(n, 0, 0, n - 3), step, -13.0, -1],
		["3 free voices are kept: a minor is refused", _voices(n, 0, 0, n - 3), minor, -13.0, -1],
		["3 free voices: a key sound takes one", _voices(n, 0, 0, n - 3), key, -2.0, n - 3],
		["1 free voice: a fixed sound takes it", _voices(n, 0, 0, n - 1), fixed, -1.0, n - 1],
		["4 free voices: a minor takes one", _voices(n, 0, 0, n - 4), minor, -13.0, n - 4],
	]
	for row: Array in rows:
		var got: int = GameAudio.pick_voice(row[1], row[2], row[3])
		_check(got == int(row[4]), "voice: %s: got %d, expected %d" % [row[0], got, int(row[4])])
	# Oldest, not first: the step at index 2 started first.
	var mixed: Array[Dictionary] = _voices(n, 0, 0, n)
	mixed[1] = _voice(true, step, -15.0, 30)
	mixed[2] = _voice(true, step, -15.0, 7)
	mixed[5] = _voice(true, step, -15.0, 19)
	_check(GameAudio.pick_voice(mixed, key, -2.0) == 2, "voice: the oldest busy step is stolen")
	# A crowded run: 8 runners stepping for 4 s at 60 fps (a step every 0.22 s each,
	# 0.25 s long), a grab every second and a bust every 1.5 s. No important sound
	# is ever dropped, and steps never pass the cap.
	var pool: Array[Dictionary] = _voices(n, 0)
	var ends: Array[float] = []
	ends.resize(n)
	ends.fill(0.0)
	var dropped_key: int = 0
	var worst_steps: int = 0
	var serial: int = 0
	for frame: int in 240:
		var now: float = frame / 60.0
		for i: int in n:
			pool[i]["busy"] = ends[i] > now
		var wanted: Array[Array] = []
		for runner: int in 8:
			if (frame + runner * 2) % 13 == 0:
				wanted.append([step, -13.0 - runner * 2.0, 0.25])
		if frame % 60 == 30:
			wanted.append([key, 3.0, 0.4])
		if frame % 90 == 45:
			wanted.append([key, -2.0, 0.5])
			wanted.append([key, -3.0, 0.9])
		for sound: Array in wanted:
			var at: int = GameAudio.pick_voice(pool, sound[0], sound[1])
			if at < 0:
				if sound[0] == key:
					dropped_key += 1
				continue
			serial += 1
			pool[at] = _voice(true, sound[0], sound[1], serial)
			ends[at] = now + float(sound[2])
		var steps_now: int = 0
		for voice: Dictionary in pool:
			if bool(voice["busy"]) and voice["klass"] == step:
				steps_now += 1
		worst_steps = maxi(worst_steps, steps_now)
	_check(dropped_key == 0, "voice: crowded run dropped %d key sounds" % dropped_key)
	_check(worst_steps <= GameAudio.STEP_VOICES_MAX, "voice: crowded run had %d step voices" % worst_steps)
	# Every EVENTS row has a known class; the jingles and receipt sounds are fixed.
	var classes: Array[StringName] = [key, step, minor, fixed]
	var unclassed: PackedStringArray = PackedStringArray()
	for event: StringName in GameAudio.EVENTS:
		if not (GameAudio.EVENTS[event] as Dictionary).has("class") or not classes.has(GameAudio.class_of(event)):
			unclassed.append(String(event))
	_check(unclassed.is_empty(), "voice: events without a class: %s" % ", ".join(unclassed))
	var expect: Dictionary = {&"seize": key, &"jailed": key, &"free": key, &"grab": key, &"cash": key,
		&"drop": key, &"throw": key, &"spotted": key, &"sting": key, &"tick": key, &"step": step,
		&"land": step, &"bundle_land": minor, &"win": fixed, &"lose": fixed, &"win_scene": fixed,
		&"till": fixed, &"stamp": fixed}
	var wrong: PackedStringArray = PackedStringArray()
	for event: StringName in expect:
		if GameAudio.class_of(event) != expect[event]:
			wrong.append(String(event))
	_check(wrong.is_empty(), "voice: wrong class for %s" % ", ".join(wrong))

## PT15-10: left/right of a world sound, from the followed body with the camera's
## right. Right is +, left -, ahead and behind centre, never past PAN_MAX.
func _pans() -> void:
	var m: float = GameAudio.PAN_MAX
	var o: Vector3 = Vector3.ZERO
	var x: Vector3 = Vector3.RIGHT
	var diag: float = m * sqrt(0.5)
	# name, sound at, centre, right, has listener, expected pan
	var rows: Array[Array] = [
		["3 m to the right", Vector3(300, 0, 0), o, x, true, m],
		["3 m to the left", Vector3(-300, 0, 0), o, x, true, -m],
		["5 m straight ahead", Vector3(0, 0, -500), o, x, true, 0.0],
		["5 m straight behind", Vector3(0, 0, 500), o, x, true, 0.0],
		["ahead and to the right, 45 degrees", Vector3(300, 0, -300), o, x, true, diag],
		["behind and to the left, 45 degrees", Vector3(-300, 0, 300), o, x, true, -diag],
		["inside the dead zone, to the right", Vector3(GameAudio.PAN_DEADZONE - 1.0, 0, 0), o, x, true, 0.0],
		["no listener", Vector3(300, 0, 0), o, x, false, 0.0],
		["no right (no camera yet)", Vector3(300, 0, 0), o, Vector3.ZERO, true, 0.0],
		["height does not count (upstairs, to the right)", Vector3(300, 900, 0), o, x, true, m],
		["a long right vector counts as its direction", Vector3(300, 0, 0), o, x * 7.0, true, m],
		["camera turned: right is +z, sound at +z", Vector3(0, 0, 400), o, Vector3.BACK, true, m],
		["away from the origin: centre (1000, 1000), sound 1 m to -x", Vector3(900, 0, 1000),
			Vector3(1000, 0, 1000), x, true, -m],
	]
	for row: Array in rows:
		var got: float = GameAudio.pan_of(row[1], row[2], row[3], row[4])
		_check(absf(got - float(row[5])) < 0.0001, "pan: %s: got %.4f, expected %.4f" % [row[0], got, float(row[5])])
	# All the way round at 4 m: never past PAN_MAX, and the side's sign.
	var bad: PackedStringArray = PackedStringArray()
	for step: int in 72:
		var bearing: float = TAU * step / 72.0
		var at: Vector3 = Vector3(sin(bearing), 0.0, -cos(bearing)) * 400.0
		var got: float = GameAudio.pan_of(at, o, x, true)
		var side: float = sin(bearing)
		if absf(got) > m + 0.0001 or (absf(side) > 0.01 and signf(got) != signf(side)):
			bad.append("%d deg: %.3f" % [step * 5, got])
	_check(bad.is_empty(), "pan: sweep: %s" % ", ".join(bad))

## PT19-9: what the window coming back puts right. Volumes always; the device only
## when it vanished; the music only on a music screen.
func _focus_recoveries() -> void:
	var listed: PackedStringArray = PackedStringArray(["Default", "Speakers (Realtek)", "Headset (USB)"])
	var no_headset: PackedStringArray = PackedStringArray(["Default", "Speakers (Realtek)"])
	# name, music_wanted, has_music, playing, paused, device, devices,
	# expected device, unpause, restart
	var rows: Array[Array] = [
		["menu, all fine", true, true, true, false, "Default", listed, "", false, false],
		["menu, music paused while away", true, true, true, true, "Default", listed, "", true, false],
		["menu, music lost its playback", true, true, false, false, "Default", listed, "", false, true],
		["match, music paused (meant to be)", false, true, false, true, "Default", listed, "", false, false],
		["match, music stopped", false, true, false, false, "Default", listed, "", false, false],
		["menu, no music file", true, false, false, false, "Default", listed, "", false, false],
		["headset still there", true, true, true, false, "Headset (USB)", listed, "", false, false],
		["headset unplugged while away", true, true, true, false, "Headset (USB)", no_headset, "Default", false, false],
		["device name empty", false, true, false, true, "", listed, "Default", false, false],
		["dummy driver, no devices listed", true, true, true, false, "Default", PackedStringArray(), "", false, false],
		["empty state", false, false, false, false, "Default", PackedStringArray(), "", false, false],
	]
	for row: Array in rows:
		var got: Dictionary = GameAudio.focus_recovery({"music_wanted": row[1], "has_music": row[2],
			"music_playing": row[3], "music_paused": row[4], "device": row[5], "devices": row[6]})
		var ok: bool = bool(got["apply_volumes"]) and String(got["device"]) == String(row[7]) \
			and bool(got["unpause_music"]) == bool(row[8]) and bool(got["restart_music"]) == bool(row[9])
		_check(ok, "focus: %s: got %s" % [row[0], got])
	# Idempotent: applying the answer and asking again asks for nothing more but volumes.
	var after: Dictionary = GameAudio.focus_recovery({"music_wanted": true, "has_music": true,
		"music_playing": true, "music_paused": false, "device": "Default", "devices": no_headset})
	_check(String(after["device"]) == "" and not bool(after["unpause_music"]) and not bool(after["restart_music"]),
		"focus: second recovery after the first asks for more: %s" % after)

## Three wraps at MUSIC_LOOP_END: still playing at full volume, back near the start.
func _loop_wraps() -> void:
	var state: Dictionary = _boot()
	var seeks: int = 0
	var seconds: float = GameAudio.MUSIC_LOOP_END * 3.0 + 5.0
	for i: int in int(seconds / DT):
		state = GameAudio.music_step(state, &"menu", DT)
		if bool(state["seek"]):
			seeks += 1
	_check(seeks == 3, "loop wraps: %d, expected 3" % seeks)
	_check_end("three loop wraps", state, &"menu")
	_check(absf(float(state["position"]) - 5.0) < 0.5, "after three wraps at %.2f, expected ~5"
		% float(state["position"]))
