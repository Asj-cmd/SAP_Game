extends SceneTree
## When the menu music plays (PT3-1): menu, lobby and results yes; a match, the
## end sequence and any screen nobody added to the rule no. PT13-2: the fades, driven
## through `GameAudio.music_step` screen by screen, always end playing at
## MUSIC_MENU_DB on a music screen and paused at MUSIC_SILENT_DB on a silent one,
## whatever happened on the way (quick switches, a switch mid-fade, no player yet,
## loop wraps, a player that stopped or paused by itself).
##
##   godot --headless --path godot --script res://tests/music_rule_test.gd

const EXPECTED_CHECKS: int = 59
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
