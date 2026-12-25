extends SceneTree
## Saved audio volumes (PT2-3): master, music, effects and footsteps.
##
##   godot --headless --path godot --script res://tests/player_settings_test.gd
##
## A test of `game/`, an exception the PLAN asks for (as family_names_test): the
## values live in a file the player's machine keeps between versions, so an old file
## without a key, a 0 that must stay 0 and out-of-range values are worth pinning.
## Uses its own file in user://, never the player's settings.cfg, and deletes it.

const EXPECTED_CHECKS: int = 459 # +5 PT26-1 map;+12 PT19-7 colour-blind patterns; +8 PT15-14 lighting; +6 PT15-11 background ambience; +53 PT16-6 performance settings, first preset, 3D scale, renderer override; +15 PT15-8 emote binding / wheel, +20 PT15-6 screen fade / hover tick, +5 PT14-8 bot difficulty, +23 PA-1 palette, +31 PA-2 error log, +83 PA-5 rebinding / pad, +42 PA-7 guide steps, +11 PT15-2 kid swap
const TEST_PATH: String = "user://settings_test.cfg"

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Player settings (audio) ===")
	_test_load()
	_test_round_trip()
	_test_hints()
	_test_guide_steps()
	_test_light_moods()
	_test_retired_free_key()
	_test_bindings()
	_test_palette()
	_test_error_log()
	_test_kid_swap_setting()
	_test_screen_fade()
	_test_performance()
	_test_ambience()
	_test_lighting()
	_remove()

	var ran: int = _passed + _failed
	if ran != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [ran, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("\nFAILURES:")
		for failure: String in _failures:
			print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

## PT15-6: the screen fade is a fade-IN over the new screen: its alpha over time,
## that it never takes the mouse or focus, that a cover during a fade restarts it,
## that a screen key change covers (the first key does not), that a long frame
## does not eat it, and that covering never pauses the tree or slows time (so the
## match's start tick and clock cannot wait for it). Plus the hover tick's gap.
func _test_screen_fade() -> void:
	var fade_script: GDScript = load("res://game/match/screen_fade.gd") as GDScript
	# [seconds, alpha]
	var rows: Array[Array] = [[-0.1, 0.85], [0.0, 0.85], [0.125, 0.2125], [0.25, 0.0], [0.4, 0.0]]
	for row: Array in rows:
		_check("fade/alpha at %.3f s is %.4f" % [row[0], row[1]],
			absf(float(fade_script.call(&"alpha_at", row[0])) - float(row[1])) < 0.0005, true)
	var highest: float = 0.0
	for i: int in 60:
		highest = maxf(highest, fade_script.call(&"alpha_at", i * 0.01))
	_check("fade/never above 0.85", highest <= 0.85, true)
	var fade: CanvasLayer = fade_script.new() as CanvasLayer
	var rect: ColorRect = fade.call(&"rect")
	_check("fade/over every UI layer (menu is 10)", fade.layer > 10, true)
	_check("fade/takes no mouse, no focus", [rect.mouse_filter, rect.focus_mode],
		[Control.MOUSE_FILTER_IGNORE, Control.FOCUS_NONE])
	_check("fade/clear and hidden before any cover", [fade.call(&"alpha"), fade.visible], [0.0, false])
	fade.call(&"cover")
	_check("fade/a cover starts at 0.85", [_round3(fade.call(&"alpha")), fade.visible], [0.85, true])
	fade.call(&"step", 0.04)
	_check("fade/0.04 s in", _round3(fade.call(&"alpha")), _round3(fade_script.call(&"alpha_at", 0.04)))
	fade.call(&"cover")
	_check("fade/a cover during a fade restarts it", _round3(fade.call(&"alpha")), 0.85)
	fade.call(&"step", 1.0)
	_check("fade/a 1 s frame counts as 0.05 s", _round3(fade.call(&"alpha")),
		_round3(fade_script.call(&"alpha_at", 0.05)))
	for i: int in 10:
		fade.call(&"step", 0.05)
	_check("fade/done: clear and hidden", [fade.call(&"alpha"), fade.visible], [0.0, false])
	var key: Array[StringName] = [&"title"]
	fade.set(&"source", func() -> StringName: return key[0])
	fade.call(&"_process", 0.016)
	_check("fade/the first screen is not covered", fade.call(&"alpha"), 0.0)
	key[0] = &"lineup"
	fade.call(&"_process", 0.016)
	_check("fade/a new screen is covered at once", _round3(fade.call(&"alpha")), 0.85)
	_check("fade/covering never pauses the tree or slows time", [paused, Engine.time_scale], [false, 1.0])
	fade.free()
	# [now ms, last ms, due?]
	for row: Array in [[1000, -1, true], [1000, 950, false], [1000, 940, true]]:
		_check("hover tick/at %d, last %d" % [row[0], row[1]], GameAudio.hover_due(row[0], row[1]), row[2])

## Rounded to 0.001, so a float32 colour and a float64 literal compare equal.
func _round3(value: float) -> float:
	return roundf(value * 1000.0) / 1000.0

## PT15-2: Kid Swap is the match's while one is live (the host's choice) and
## this machine's saved setting otherwise; the match value never touches the
## saved one. Nothing here saves (only the in-memory setting is flipped, then
## put back).
func _test_kid_swap_setting() -> void:
	var tell: TeamTell = TeamTell.current()
	var saved: bool = tell.kid_swap
	for value: int in [0, 1]:
		TeamTell.match_kid_swap = value
		_check("kid swap/match %d is active" % value, TeamTell.active_kid_swap(), value == 1)
		_check("kid swap/match %d leaves the saved one" % value, tell.kid_swap, saved)
	for own: bool in [false, true]:
		tell.kid_swap = own
		TeamTell.match_kid_swap = -1
		_check("kid swap/no match: own %s" % own, TeamTell.active_kid_swap(), own)
		# A host or solo game takes its own setting as the match's.
		var host: MatchLink = MatchLink.new()
		host.role = MatchLink.Role.HOST
		host.follow_kid_swap()
		_check("kid swap/host follows own %s" % own, TeamTell.match_kid_swap, 1 if own else 0)
		# A guest never does: the host's value stays in force.
		var guest: MatchLink = MatchLink.new()
		guest.role = MatchLink.Role.GUEST
		TeamTell.match_kid_swap = 0 if own else 1
		guest.follow_kid_swap()
		_check("kid swap/guest keeps the host's with own %s" % own, TeamTell.active_kid_swap(), not own)
	tell.kid_swap = saved
	TeamTell.match_kid_swap = -1
	_check("kid swap/cleared back to the saved one", TeamTell.active_kid_swap(), saved)

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])

# Each case: file text (null = no file), then read?, master, music, effects, footsteps.
func _test_load() -> void:
	var cases: Array[Array] = [
		["no file: defaults", null, false, 1.0, 0.6, 1.0, 0.4],
		["empty file: defaults", "", true, 1.0, 0.6, 1.0, 0.4],
		["old file without footsteps", "[audio]\nmaster=0.8\neffects=0.5\nmusic=0.3\n",
			true, 0.8, 0.3, 0.5, 0.4],
		["footsteps 0 stays off", "[audio]\nfootsteps=0.0\n", true, 1.0, 0.6, 1.0, 0.0],
		["out of range clamped", "[audio]\nmaster=1.7\neffects=-0.3\nmusic=2\nfootsteps=-1\n",
			true, 1.0, 1.0, 0.0, 0.0],
		["other sections only", "[team_tell]\nmarker=true\n", true, 1.0, 0.6, 1.0, 0.4],
	]
	for case: Array in cases:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		_check("%s: read" % case[0], settings.load_from(TEST_PATH), case[2])
		_check("%s: master" % case[0], settings.volume_of(&"Master"), case[3])
		_check("%s: music" % case[0], settings.volume_of(&"Music"), case[4])
		_check("%s: effects" % case[0], settings.volume_of(&"SFX"), case[5])
		_check("%s: footsteps" % case[0], settings.volume_of(&"Footsteps"), case[6])

# PT10-3: the separate free key (R) is gone; E seizes or frees. A file saved by an
# older build still has `[keys] free`: it loads, the other keys are kept, and the
# stale entry is dropped on the next save.
func _test_retired_free_key() -> void:
	_remove()
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[keys]\nseize=%d\nfree=%d\njump=%d\n" % [KEY_F, KEY_R, KEY_J])
	file.close()
	var settings: PlayerSettings = PlayerSettings.new()
	_check("old free key: file read", settings.load_from(TEST_PATH), true)
	_check("old free key: seize kept", settings.key_for(&"seize"), KEY_F)
	_check("old free key: jump kept", settings.key_for(&"jump"), KEY_J)
	_check("old free key: no free action", PlayerSettings.ACTIONS.has(&"free") or settings.keys.has(&"free"), false)
	settings.save_to(TEST_PATH)
	var after: ConfigFile = ConfigFile.new()
	after.load(TEST_PATH)
	_check("old free key: dropped on save", after.has_section_key("keys", "free"), false)

# PT13-6: the bindings are physical key positions. Every action has a default and a
# label, no two share a key, Q throws, a file saved before throw existed loads to the
# same codes with throw on Q, and a rebind stores where the key IS (an AZERTY press
# of the US-W position, labelled Z, stores KEY_W).
func _test_bindings() -> void:
	var used: Dictionary[int, StringName] = {}
	var shared: Array[String] = []
	for action: StringName in PlayerSettings.ACTIONS:
		var has_both: bool = PlayerSettings.DEFAULT_KEYS.has(action) and PlayerSettings.ACTION_LABELS.has(action)
		_check("bindings: %s has a default key and a label" % action, has_both, true)
		var code: int = int(PlayerSettings.DEFAULT_KEYS.get(action, KEY_NONE))
		if used.has(code):
			shared.append("%s+%s" % [used[code], action])
		used[code] = action
	_check("bindings: no two actions share a key", shared, [] as Array[String])
	_check("bindings: throw is Q", PlayerSettings.DEFAULT_KEYS.get(&"throw"), KEY_Q)
	_remove()
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[keys]\nforward=%d\nback=%d\nleft=%d\nright=%d\njump=%d\ncrouch=%d\nseize=%d\nmap=%d\n"
		% [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_E, KEY_TAB])
	file.close()
	var old: PlayerSettings = PlayerSettings.new()
	_check("bindings: old file read", old.load_from(TEST_PATH), true)
	_check("bindings: old file forward stays W", old.key_for(&"forward"), KEY_W)
	_check("bindings: old file crouch stays Shift", old.key_for(&"crouch"), KEY_SHIFT)
	_check("bindings: old file map stays Tab", old.key_for(&"map"), KEY_TAB)
	_check("bindings: old file gets throw on Q", old.key_for(&"throw"), KEY_Q)
	var azerty: InputEventKey = InputEventKey.new()
	azerty.keycode = KEY_Z
	azerty.physical_keycode = KEY_W
	_check("bindings: rebind stores the position", PlayerSettings.physical_of(azerty), KEY_W)
	var bare: InputEventKey = InputEventKey.new()
	bare.keycode = KEY_K
	_check("bindings: no physical code falls back to the letter", PlayerSettings.physical_of(bare), KEY_K)
	old.keys[&"throw"] = KEY_F
	old.save_to(TEST_PATH)
	var back: PlayerSettings = PlayerSettings.new()
	back.load_from(TEST_PATH)
	_check("bindings: rebound throw saved and read back", back.key_for(&"throw"), KEY_F)
	_check("bindings: headless label is the US name", PlayerSettings.key_label(KEY_W), "W")
	_test_window_fit()
	_test_rebinding()

# PA-5: a rebind that clashes is refused (key on key, mouse on mouse, a key another
# action holds) and keeps the old binding; reserved keys and the wheel are refused;
# mouse buttons are minus their index, named, saved and read back; a file from
# before PA-5 loads grab / throw_alt at their defaults; the stick sensitivity is
# clamped and kept; each action's pad button; the controls line for keys and pad.
# Refusals never save, and a bind is tested through `clash_for` (no save), so the
# player's own settings.cfg is never written.
func _test_rebinding() -> void:
	var reserved: StringName = PlayerSettings.RESERVED
	var lmb: int = PlayerSettings.mouse_code(MOUSE_BUTTON_LEFT)
	var rmb: int = PlayerSettings.mouse_code(MOUSE_BUTTON_RIGHT)
	# name, action, code, what clash_for / set_key answers
	var cases: Array[Array] = [
		["key on a key another action holds", &"seize", KEY_W, &"forward"],
		["mouse on a mouse button another action holds", &"throw", lmb, &"grab"],
		["Q, the throw key, onto grab", &"grab", KEY_Q, &"throw"],
		["right click onto jump", &"jump", rmb, &"throw_alt"],
		["its own key again", &"jump", KEY_SPACE, &""],
		["a free key", &"jump", KEY_J, &""],
		["a free mouse button (middle)", &"seize", PlayerSettings.mouse_code(MOUSE_BUTTON_MIDDLE), &""],
		["a side button", &"grab", PlayerSettings.mouse_code(MOUSE_BUTTON_XBUTTON1), &""],
		["Esc reserved", &"jump", KEY_ESCAPE, reserved],
		["Enter reserved", &"jump", KEY_ENTER, reserved],
		["keypad Enter reserved", &"jump", KEY_KP_ENTER, reserved],
		["F1 reserved", &"map", KEY_F1, reserved],
		["F12 reserved", &"map", KEY_F12, reserved],
		["wheel up reserved", &"throw", PlayerSettings.mouse_code(MOUSE_BUTTON_WHEEL_UP), reserved],
		["wheel down reserved", &"throw", PlayerSettings.mouse_code(MOUSE_BUTTON_WHEEL_DOWN), reserved],
		["no key reserved", &"throw", 0, reserved],
		# PT15-8: the emote wheel's T is taken like any key, and moves like any key.
		["T, the emote key, onto jump", &"jump", KEY_T, &"emote"],
		["a free key for the emote wheel", &"emote", KEY_G, &""],
	]
	for case: Array in cases:
		var settings: PlayerSettings = PlayerSettings.new()
		var before: int = settings.key_for(case[1])
		_check("rebind, %s: answer" % case[0], settings.clash_for(case[1], case[2]), case[3])
		if case[3] != &"":
			_check("rebind, %s: refused by set_key" % case[0], settings.set_key(case[1], case[2]), case[3])
			_check("rebind, %s: old binding kept" % case[0], settings.key_for(case[1]), before)
	_check("rebind: an unknown action is refused", PlayerSettings.new().set_key(&"dance", KEY_J), reserved)
	_check("refusal words: taken", SettingsPanel.refusal_text(&"grab"), "Already used by Grab / drop")
	_check("refusal words: reserved", SettingsPanel.refusal_text(reserved), "That key is reserved")

	# code -> label
	var labels: Array[Array] = [[lmb, "LMB"], [rmb, "RMB"], [-3, "MMB"], [-8, "Mouse 4"], [-9, "Mouse 5"],
		[-10, "Mouse 10"], [KEY_Q, "Q"]]
	for each: Array in labels:
		_check("binding label %d" % each[0], PlayerSettings.binding_label(each[0]), each[1])
	_check("defaults: grab is left click", PlayerSettings.DEFAULT_KEYS[&"grab"], lmb)
	_check("defaults: second throw is right click", PlayerSettings.DEFAULT_KEYS[&"throw_alt"], rmb)

	# A file from before PA-5 (no grab / throw_alt, no stick sensitivity).
	_remove()
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[controls]\nsensitivity=1.5\n[keys]\nforward=%d\nthrow=%d\nseize=%d\n" % [KEY_W, KEY_F, KEY_E])
	file.close()
	var old: PlayerSettings = PlayerSettings.new()
	old.load_from(TEST_PATH)
	_check("old file: grab gets left click", old.key_for(&"grab"), lmb)
	_check("old file: second throw gets right click", old.key_for(&"throw_alt"), rmb)
	_check("old file: its throw key kept", old.key_for(&"throw"), KEY_F)
	_check("old file: emote wheel gets T", old.key_for(&"emote"), KEY_T)
	_check("defaults: emote wheel is T", PlayerSettings.DEFAULT_KEYS[&"emote"], KEY_T)
	# PT15-8: the wheel's slot from the mouse's travel since T went down (screen
	# +y is down): up clap, right shrug, down point, left money rub; inside the
	# dead zone nothing.
	var slots: Array[Array] = [
		[Vector2(0, -60), EmoteCommand.CLAP], [Vector2(60, 0), EmoteCommand.SHRUG],
		[Vector2(0, 60), EmoteCommand.POINT], [Vector2(-60, 0), EmoteCommand.RUB],
		[Vector2(40, -50), EmoteCommand.CLAP], [Vector2(10, 10), 0],
		[Vector2(-24.9, 0), 0],
	]
	for each: Array in slots:
		_check("emote wheel slot %s" % each[0], LocalPlayerInput.wheel_slot(each[0]), each[1])
	_check("old file: stick sensitivity default", old.stick_sensitivity, 1.0)
	# A mouse binding and a stick sensitivity saved and read back.
	old.keys[&"throw_alt"] = PlayerSettings.mouse_code(MOUSE_BUTTON_MIDDLE)
	old.keys[&"grab"] = PlayerSettings.mouse_code(MOUSE_BUTTON_XBUTTON2)
	old.stick_sensitivity = 1.5
	old.save_to(TEST_PATH)
	var back: PlayerSettings = PlayerSettings.new()
	back.load_from(TEST_PATH)
	_check("mouse binding round trip: middle", back.key_for(&"throw_alt"), -3)
	_check("mouse binding round trip: side", back.key_for(&"grab"), -9)
	_check("mouse binding round trip: label", back.label_for(&"grab"), "Mouse 5")
	_check("stick sensitivity round trip", back.stick_sensitivity, 1.5)
	# saved text -> stick sensitivity read
	var sticks: Array[Array] = [["too high", "5.0", 2.0], ["too low", "0.1", 0.5], ["in range", "0.75", 0.75]]
	for each: Array in sticks:
		_remove()
		file = FileAccess.open(TEST_PATH, FileAccess.WRITE)
		file.store_string("[controls]\nstick_sensitivity=%s\n" % each[1])
		file.close()
		var read: PlayerSettings = PlayerSettings.new()
		read.load_from(TEST_PATH)
		_check("stick sensitivity %s" % each[0], read.stick_sensitivity, each[2])
	var clamped: PlayerSettings = PlayerSettings.new()
	clamped.stick_sensitivity = clampf(9.0, PlayerSettings.STICK_SENSITIVITY_MIN, PlayerSettings.STICK_SENSITIVITY_MAX)
	_check("stick sensitivity range", [PlayerSettings.STICK_SENSITIVITY_MIN, clamped.stick_sensitivity], [0.5, 2.0])

	# The pad's fixed layout, every action listed.
	var pad: Dictionary[StringName, String] = {
		&"forward": "L stick", &"back": "L stick", &"left": "L stick", &"right": "L stick",
		&"jump": "A", &"crouch": "L3", &"seize": "B", &"grab": "X", &"throw": "RB",
		&"throw_alt": "-", &"map": "Back", &"emote": "D-pad",
	}
	_check("pad: every action has a label", pad.keys().size(), PlayerSettings.ACTIONS.size())
	for action: StringName in PlayerSettings.ACTIONS:
		_check("pad label %s" % action, PlayerSettings.pad_label(action), pad.get(action, "missing"))
	_check("pad: no two actions share a button",
		PlayerSettings.PAD_BUTTONS.values().size(), _unique(PlayerSettings.PAD_BUTTONS.values()).size())
	# The controls strip: bindings by name, or the pad's buttons.
	var keys_line: String = FirstRunGuide.controls_line(PlayerSettings.new(), false)
	var pad_line: String = FirstRunGuide.controls_line(PlayerSettings.new(), true)
	_check("controls line, keys: grab on LMB", keys_line.contains("LMB grab/drop"), true)
	_check("controls line, keys: throw on RMB or Q", keys_line.contains("RMB or Q throw"), true)
	_check("controls line, pad: grab on X", pad_line.contains("X grab/drop"), true)
	_check("controls line, pad: Start menu, no mouse", pad_line.contains("Start menu") and not pad_line.contains("Mouse"), true)
	_remove()

static func _unique(values: Array) -> Array:
	var seen: Array = []
	for value: Variant in values:
		if not seen.has(value):
			seen.append(value)
	return seen

# PT13-6: the 2D layer of a window smaller than 1600x900 (in screen points) is
# fitted down to it; a Retina screen counts its points, not its pixels.
func _test_window_fit() -> void:
	var cases: Array[Array] = [
		# name, window pixels, screen scale, fit
		["1600x900", Vector2(1600, 900), 1.0, 1.0],
		["1920x1080", Vector2(1920, 1080), 1.0, 1.0],
		["2560x1440", Vector2(2560, 1440), 1.0, 1.0],
		["1366x768", Vector2(1366, 768), 1.0, 768.0 / 900.0],
		["1280x720", Vector2(1280, 720), 1.0, 0.8],
		["Retina 2880x1800", Vector2(2880, 1800), 2.0, 0.9],
		["Retina 3024x1964", Vector2(3024, 1964), 2.0, 0.945],
		["no window yet", Vector2(0, 0), 1.0, 1.0],
	]
	for case: Array in cases:
		var fit: float = PlayerSettings.ui_fit(case[1], case[2])
		_check("window fit: %s" % case[0], snappedf(fit, 0.001), snappedf(case[3], 0.001))
	_check("ui scale: screen's own", PlayerSettings.ui_scale(PackedStringArray(), 2.0), 2.0)
	_check("ui scale: --ui-scale wins", PlayerSettings.ui_scale(PackedStringArray(["--ui-scale=2"]), 1.0), 2.0)
	_check("ui scale: never under 1", PlayerSettings.ui_scale(PackedStringArray(), 0.0), 1.0)

# Saved values come back, and another section in the file (TeamTell's) survives.
func _test_round_trip() -> void:
	_remove()
	var other: ConfigFile = ConfigFile.new()
	other.set_value("team_tell", "marker", true)
	other.save(TEST_PATH)
	var written: PlayerSettings = PlayerSettings.new()
	written.master_volume = 0.5
	written.music_volume = 0.25
	written.effects_volume = 0.75
	written.footsteps_volume = 0.0
	written.save_to(TEST_PATH)
	var read: PlayerSettings = PlayerSettings.new()
	read.load_from(TEST_PATH)
	_check("round trip: master", read.master_volume, 0.5)
	_check("round trip: music", read.music_volume, 0.25)
	_check("round trip: effects", read.effects_volume, 0.75)
	_check("round trip: footsteps off", read.footsteps_volume, 0.0)
	var after: ConfigFile = ConfigFile.new()
	after.load(TEST_PATH)
	_check("round trip: other section kept", after.get_value("team_tell", "marker", false), true)
	_test_player_name()

# PT5-1: the typed name is kept under [player] name=, cleaned when read back
# (a hand-edited file), and shown as "Player" when empty.
func _test_player_name() -> void:
	# file text (null = no file), expected stored name, expected shown name
	var cases: Array[Array] = [
		["no name saved", "[audio]\nmaster=1.0\n", "", "Player"],
		["a name", "[player]\nname=\"Sam\"\n", "Sam", "Sam"],
		["a hand-edited name is cleaned", "[player]\nname=\"  S@m!!  Lee  \"\n", "Sm Lee", "Sm Lee"],
		["only spaces", "[player]\nname=\"   \"\n", "", "Player"],
	]
	for case: Array in cases:
		_remove()
		var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
		file.store_string(case[1])
		file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("name, %s: stored" % case[0], settings.player_name, case[2])
		_check("name, %s: shown" % case[0], settings.shown_name(), case[3])
	_remove()
	var written: PlayerSettings = PlayerSettings.new()
	written.player_name = LobbyState.clean_player("Zoë O'Neil-2")
	written.save_to(TEST_PATH)
	var read: PlayerSettings = PlayerSettings.new()
	read.load_from(TEST_PATH)
	_check("name round trip", read.player_name, "Zoë O'Neil-2")

# PA-7: the guide's steps (order and advance rules), the practice clock, keyboard vs
# pad words, and Practice forcing the step line on. Default bindings, words.cfg.
func _test_guide_steps() -> void:
	# step, moved, across, carrying, scored, seconds on the step -> done
	var advance: Array[Array] = [
		["move: not far enough", 0, 299.0, false, false, false, 5.0, false],
		["move: 300 walked", 0, 300.0, false, false, false, 0.1, true],
		["move: other facts don't count", 0, 0.0, true, true, true, 30.0, false],
		["cross: still on own side", 1, 900.0, false, false, false, 9.0, false],
		["cross: on their ground", 1, 0.0, true, false, false, 0.1, true],
		["grab: not carrying", 2, 0.0, true, false, false, 9.0, false],
		["grab: carrying", 2, 0.0, true, true, false, 0.1, true],
		["stash: carrying, no score", 3, 0.0, false, true, false, 9.0, false],
		["stash: score went up", 3, 0.0, false, false, true, 0.1, true],
		["catch: under 8 s", 4, 0.0, false, false, false, 7.9, false],
		["catch: 8 s", 4, 0.0, false, false, false, 8.0, true],
		["after the last step", 5, 999.0, true, true, true, 99.0, false],
	]
	for case: Array in advance:
		_check("guide advance, %s" % case[0],
			FirstRunGuide.step_done(case[1], case[2], case[3], case[4], case[5], case[6]), case[7])
	# seconds left -> clock
	var clocks: Array[Array] = [[120.0, "2:00"], [65.0, "1:05"], [64.2, "1:05"], [0.0, "0:00"], [-3.0, "0:00"]]
	for case: Array in clocks:
		_check("practice clock %.1f" % case[0], FirstRunGuide.practice_clock(case[0]), case[1])
	var keys: PlayerSettings = PlayerSettings.new()
	# step, pad -> the words
	var texts: Array[Array] = [
		[0, false, "Move with WASD, look with the mouse."],
		[0, true, "Move with the left stick, look with the right stick."],
		[1, false, "Cross the fence into the other family's yard."],
		[1, true, "Cross the fence into the other family's yard."],
		[2, false, "Find their cash and grab it (LMB)."],
		[2, true, "Find their cash and grab it (X)."],
		[4, false, "Catch intruders at home with E. If you get busted, a teammate breaks you out."],
		[4, true, "Catch intruders at home with B. If you get busted, a teammate breaks you out."],
		[5, false, "Keep stealing and stashing until the clock runs out."],
	]
	for case: Array in texts:
		_check("guide text, step %d %s" % [case[0], "pad" if case[1] else "keys"],
			FirstRunGuide.step_text(case[0], keys, case[1]), case[2])
	_check("guide help, step 3 keys", FirstRunGuide.help_text(2, keys, false).ends_with("press LMB."), true)
	_check("guide help, step 3 pad", FirstRunGuide.help_text(2, keys, true).ends_with("press X."), true)
	_check("guide help, step 5 has none", FirstRunGuide.help_text(4, keys, false), "")
	# The whole line: plain, with help after 20 s, in practice, practice after the steps.
	_check("line: step 2", FirstRunGuide.line_text(1, 3.0, keys, false),
		"Step 2 of 5: Cross the fence into the other family's yard.")
	_check("line: help after 20 s", FirstRunGuide.line_text(1, 20.0, keys, false).split("\n").size(), 2)
	_check("line: practice clock in front", FirstRunGuide.line_text(1, 3.0, keys, false, 83.0),
		"Practice 1:23 · Step 2 of 5: Cross the fence into the other family's yard.")
	_check("line: practice after the steps", FirstRunGuide.line_text(5, 0.0, keys, true, 30.0),
		"Practice 0:30 · Keep stealing and stashing until the clock runs out.")
	# The strip, as before PA-7 with the default words.
	_check("strip, keys", FirstRunGuide.controls_line(keys, false),
		"WASD move · Mouse look · Space jump · Shift crouch · LMB grab/drop · RMB or Q throw · E seize/free · Esc menu")
	# hints, first_round_done, steps_left, running, practice -> step line, strip
	var practice: Array[Array] = [
		["practice, hints off, later round", false, true, true, true, true, true, true],
		["practice, steps done", false, true, false, true, true, true, true],
		["practice, not running", true, false, true, false, true, false, false],
		["no practice, steps done", false, true, false, true, false, false, false],
	]
	for case: Array in practice:
		var show: Array[bool] = FirstRunGuide.shows(case[1], case[2], case[3], case[4], case[5])
		_check("shows, %s: step line" % case[0], show[0], case[6])
		_check("shows, %s: strip" % case[0], show[1], case[7])

# PT6-4: when the step line and the controls strip show (FirstRunGuide.shows), and
# that "Hints" (default off) and "first round done" survive the settings file.
func _test_hints() -> void:
	# hints, first_round_done, steps_left, running -> step line, strip
	var cases: Array[Array] = [
		["first round ever, hints off", false, false, true, true, false, true],
		["after the first round, hints off", false, true, true, true, false, false],
		["hints on, steps left", true, true, true, true, true, true],
		["hints on, steps done", true, true, false, true, false, true],
		["hints on, first round", true, false, true, true, true, true],
		["not running (match over / skipped)", true, false, true, false, false, false],
		["not running, first round, hints off", false, false, false, false, false, false],
	]
	for case: Array in cases:
		var show: Array[bool] = FirstRunGuide.shows(case[1], case[2], case[3], case[4])
		_check("shows, %s: step line" % case[0], show[0], case[5])
		_check("shows, %s: strip" % case[0], show[1], case[6])
	# file text (null = no file) -> hints, first_round_done
	var files: Array[Array] = [
		["no file", null, false, false],
		["old file without the keys", "[firstrun]\nguide_done=true\n", false, false],
		["both saved", "[firstrun]\nhints=true\nfirst_round_done=true\n", true, true],
	]
	for case: Array in files:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("hints, %s: hints" % case[0], settings.hints, case[2])
		_check("hints, %s: first round done" % case[0], settings.first_round_done, case[3])
	_remove()
	var written: PlayerSettings = PlayerSettings.new()
	written.hints = true
	written.first_round_done = true
	written.save_to(TEST_PATH)
	var read: PlayerSettings = PlayerSettings.new()
	read.load_from(TEST_PATH)
	_check("hints round trip", read.hints, true)
	_check("first round done round trip", read.first_round_done, true)
	_test_crouch_rule()

# PT6-5: Settings "Crouch rule", saved by name under [match]; a missing key or
# an unknown name reads as Sneak.
func _test_crouch_rule() -> void:
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var files: Array[Array] = [
		["no file", null, sneak],
		["old file without the key", "[firstrun]\nhints=true\n", sneak],
		["low catch saved", "[match]\ncrouch_rule=\"low_catch\"\n", low],
		["sneak saved", "[match]\ncrouch_rule=\"sneak\"\n", sneak],
		["an unknown name", "[match]\ncrouch_rule=\"tiptoe\"\n", sneak],
	]
	for case: Array in files:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("crouch rule, %s" % case[0], int(settings.crouch_rule), case[2])
	_remove()
	var written: PlayerSettings = PlayerSettings.new()
	written.crouch_rule = GameModeDef.CrouchRule.LOW_CATCH
	written.save_to(TEST_PATH)
	var read: PlayerSettings = PlayerSettings.new()
	read.load_from(TEST_PATH)
	_check("crouch rule round trip", int(read.crouch_rule), low)

	# PT14-8: Settings "Bots", saved by name under [match]; missing or unknown is Medium.
	var difficulties: Array[Array] = [
		["no file", null, 1],
		["easy saved", "[match]\nbot_difficulty=\"easy\"\n", 0],
		["hard saved", "[match]\nbot_difficulty=\"hard\"\n", 2],
		["an unknown name", "[match]\nbot_difficulty=\"brutal\"\n", 1],
	]
	for case: Array in difficulties:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("bot difficulty, %s" % case[0], settings.bot_difficulty, case[2])
	_remove()
	var hard: PlayerSettings = PlayerSettings.new()
	hard.bot_difficulty = 2
	hard.save_to(TEST_PATH)
	var hard_read: PlayerSettings = PlayerSettings.new()
	hard_read.load_from(TEST_PATH)
	_check("bot difficulty round trip", hard_read.bot_difficulty, 2)

	# PT26-1: the map, saved by id under [match]; missing or unknown is House.
	for case: Array in [
		["no file", null, 0],
		["house saved", "[match]\nmap=\"house\"\n", 0],
		["suburban saved", "[match]\nmap=\"suburban\"\n", 1],
		["an unknown map", "[match]\nmap=\"castle\"\n", 0],
	]:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("map, %s" % case[0], settings.map_index, case[2])
	_remove()
	var away: PlayerSettings = PlayerSettings.new()
	away.map_index = 1
	away.save_to(TEST_PATH)
	var away_read: PlayerSettings = PlayerSettings.new()
	away_read.load_from(TEST_PATH)
	_check("map round trip", away_read.map_index, 1)

# PA-1: Settings "Colours", saved by name under [video]; missing or unknown is
# standard. The pick puts the safe pair (Okabe-Ito blue #0072B2 / orange #E69F00,
# contrast >= 2.0) into the theme in place and gives the standard set back exactly.
## PT15-11: Settings "Background ambience": on by default and for an older file
## without it; a saved value reads back.
func _test_ambience() -> void:
	var saved: Array[Array] = [
		# name, file text, ambience
		["no file", null, true],
		["old file without it", "[audio]\nmaster=0.5\nfootsteps=0.4\n", true],
		["saved off", "[audio]\nambience=false\n", false],
		["saved on", "[audio]\nambience=true\n", true],
	]
	for case: Array in saved:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("ambience, %s" % case[0], settings.ambience, case[2])
	for value: bool in [false, true]:
		_remove()
		var written: PlayerSettings = PlayerSettings.new()
		written.ambience = value
		written.save_to(TEST_PATH)
		var read: PlayerSettings = PlayerSettings.new()
		read.load_from(TEST_PATH)
		_check("ambience round trip %s" % value, read.ambience, value)
	_remove()

## PT15-14: Settings "Lighting": the default for no file, an older file and a
## hand-edited value; a saved name reads back.
func _test_lighting() -> void:
	var fallback: String = PlayerSettings.LIGHTING_DEFAULT
	var saved: Array[Array] = [
		# name, file text, lighting
		["no file", null, fallback],
		["old file without it", "[video]\nquality=\"high\"\n", fallback],
		["saved standard", "[video]\nlighting=\"standard\"\n", "standard"],
		["saved rich", "[video]\nlighting=\"rich\"\n", "rich"],
		["garbage", "[video]\nlighting=\"glow\"\n", fallback],
		["wrong case", "[video]\nlighting=\"Standard\"\n", fallback],
	]
	for case: Array in saved:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("lighting, %s" % case[0], settings.lighting, case[2])
	for value: String in PlayerSettings.LIGHTING_NAMES:
		_remove()
		var written: PlayerSettings = PlayerSettings.new()
		written.lighting = value
		written.save_to(TEST_PATH)
		var read: PlayerSettings = PlayerSettings.new()
		read.load_from(TEST_PATH)
		_check("lighting round trip %s" % value, read.lighting, value)
	_remove()

## PT16-6: the three Performance values (saved, old file, hand-edited values), the
## first-launch preset by graphics chip, the 3D scale product and its floor, and
## the Mac renderer override file.
func _test_performance() -> void:
	var saved: Array[Array] = [
		# name, file text, render_resolution, show_fps, mac_renderer, quality_saved
		["no file", null, 1.0, false, "opengl3", false],
		["old file without them", "[video]\nquality=\"low\"\n", 1.0, false, "opengl3", true],
		["no preset in the file", "[audio]\nmaster=0.5\n", 1.0, false, "opengl3", false],
		["saved values", "[video]\nrender_resolution=0.7\nshow_fps=true\nmac_renderer=\"opengl3_angle\"\n",
			0.7, true, "opengl3_angle", false],
		["too low, unknown driver", "[video]\nrender_resolution=0.1\nmac_renderer=\"metal\"\n",
			0.5, false, "opengl3", false],
		["too high, off step", "[video]\nrender_resolution=1.7\n", 1.0, false, "opengl3", false],
		["between steps", "[video]\nrender_resolution=0.83\n", 0.85, false, "opengl3", false],
	]
	for case: Array in saved:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("performance, %s: resolution" % case[0], is_equal_approx(settings.render_resolution, case[2]), true)
		_check("performance, %s: fps" % case[0], settings.show_fps, case[3])
		_check("performance, %s: renderer" % case[0], settings.mac_renderer, case[4])
		_check("performance, %s: preset saved" % case[0], settings.quality_saved, case[5])
	_remove()
	var written: PlayerSettings = PlayerSettings.new()
	written.render_resolution = 0.65
	written.show_fps = true
	written.mac_renderer = "opengl3_angle"
	written.save_to(TEST_PATH)
	var read: PlayerSettings = PlayerSettings.new()
	read.load_from(TEST_PATH)
	_check("performance round trip: resolution", is_equal_approx(read.render_resolution, 0.65), true)
	_check("performance round trip: fps", read.show_fps, true)
	_check("performance round trip: renderer", read.mac_renderer, "opengl3_angle")
	_check("performance round trip: preset saved", read.quality_saved, true)

	# The first-launch preset: name, vendor -> preset.
	var chips: Array[Array] = [
		["Apple M1", "Apple", "medium"],
		["ANGLE (Apple, ANGLE Metal Renderer: Apple M2, Unspecified Version)", "Google Inc. (Apple)", "medium"],
		["Intel(R) Iris(TM) Plus Graphics 655", "Intel Inc.", "low"],
		["Intel(R) UHD Graphics 630", "Intel", "low"],
		["Mesa Intel(R) HD Graphics 520", "", "low"],
		["llvmpipe (LLVM 15.0.7, 256 bits)", "Mesa", "low"],
		["SwiftShader Device", "Google", "low"],
		["NVIDIA - GeForce GT 730M", "NVIDIA", "high"],
		["AMD Radeon Pro 5500M", "ATI Technologies Inc.", "high"],
		["", "", "high"],
	]
	for chip: Array in chips:
		_check("first preset for %s" % chip[0], PlayerSettings.preset_for_adapter(chip[0], chip[1]), chip[2])

	# The 3D scale: preset x window fit x 3D resolution, floored.
	var scales: Array[Array] = [
		[1.0, 1.0, 1.0, 1.0], [0.75, 1.0, 1.0, 0.75], [1.0, 0.9, 1.0, 0.9],
		[1.0, 1.0, 0.5, 0.5], [0.75, 0.854, 0.5, 0.35], [0.75, 0.9, 0.6, 0.405],
	]
	for row: Array in scales:
		_check("3D scale %s x %s x %s" % [row[0], row[1], row[2]],
			is_equal_approx(PlayerSettings.render_scale_for(row[0], row[1], row[2]), row[3]), true)

	# The renderer override: nothing written for the default; only the .macos key.
	var override_path: String = "user://renderer_override_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(override_path))
	var plain: PlayerSettings = PlayerSettings.new()
	plain.write_renderer_override(override_path)
	_check("override: default writes no file", FileAccess.file_exists(override_path), false)
	plain.mac_renderer = "opengl3_angle"
	plain.write_renderer_override(override_path)
	var override_text: String = FileAccess.get_file_as_string(override_path)
	_check("override: the macos driver key", override_text.contains("gl_compatibility/driver.macos=\"opengl3_angle\""), true)
	_check("override: no other platform", override_text.contains("driver.windows") or override_text.contains("driver.linux"), false)
	plain.mac_renderer = "opengl3"
	plain.write_renderer_override(override_path)
	_check("override: back to OpenGL is written", FileAccess.get_file_as_string(override_path).contains(
		"driver.macos=\"opengl3\""), true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(override_path))
	_check("renderer label", [PlayerSettings.renderer_label("opengl3"), PlayerSettings.renderer_label("opengl3_angle")],
		["OpenGL", "ANGLE"])

func _test_palette() -> void:
	var saved: Array[Array] = [
		["no file", null, "standard"],
		["safe saved", "[video]\ncolours=\"safe\"\n", "safe"],
		["standard saved", "[video]\ncolours=\"standard\"\n", "standard"],
		["an unknown name", "[video]\ncolours=\"rainbow\"\n", "standard"],
	]
	for case: Array in saved:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("palette, %s" % case[0], settings.colour_palette, case[2])
	_remove()
	var safe_one: PlayerSettings = PlayerSettings.new()
	safe_one.colour_palette = "safe"
	safe_one.save_to(TEST_PATH)
	var safe_read: PlayerSettings = PlayerSettings.new()
	safe_read.load_from(TEST_PATH)
	_check("palette round trip", safe_read.colour_palette, "safe")

	var theme: ArtTheme = ArtTheme.current()
	var standard: Dictionary = theme.family_colours.duplicate()
	var standard_main: Color = theme.family_palettes[&"team_a"][&"main"]
	var standard_roof: Color = theme.family_roof_colours[&"team_b"]
	var kept: Dictionary = theme.family_colours  # a reference, as the map keeps it
	# Each case: settings name, team_a colour, team_b colour, contrast at least.
	var picks: Array[Array] = [
		["safe", Color.html("#0072B2"), Color.html("#E69F00"), 2.0],
		["standard", standard[&"team_a"], standard[&"team_b"], 1.0],
		["rainbow", standard[&"team_a"], standard[&"team_b"], 1.0],
	]
	for case: Array in picks:
		var before: int = ArtTheme.palette_revision
		var was_safe: bool = theme.safe_palette
		theme.use_palette(PlayerSettings.palette_named(case[0]) == "safe")
		var a: Color = theme.family_colour(&"team_a")
		var b: Color = theme.family_colour(&"team_b")
		var near: bool = _near(a, case[1]) and _near(b, case[2])
		_check("pick %s: the two family colours" % case[0], near, true)
		_check("pick %s: contrast >= %.1f" % [case[0], case[3]], ArtTheme.contrast(a, b) >= case[3], true)
		_check("pick %s: a kept reference follows" % case[0], _near(kept[&"team_b"], case[2]), true)
		_check("pick %s: revision bumped only on a switch" % case[0],
			ArtTheme.palette_revision - before, 1 if was_safe != theme.safe_palette else 0)
	_check("standard contrast under 2 (why PA-1 exists)",
		ArtTheme.contrast(standard[&"team_a"], standard[&"team_b"]) < 2.0, true)
	theme.use_palette(true)
	var safe_main: Color = theme.family_palettes[&"team_a"][&"main"]
	_check("safe outfit main is blue", safe_main.b > safe_main.r and safe_main.b > safe_main.g, true)
	_check("safe roof differs", theme.family_roof_colours[&"team_b"] != standard_roof, true)
	theme.use_palette(false)
	_check("standard back: outfit main", theme.family_palettes[&"team_a"][&"main"], standard_main)
	_check("standard back: roof", theme.family_roof_colours[&"team_b"], standard_roof)
	_check("standard back: colours", theme.family_colours == standard, true)

	# PT19-7: the Colour-blind patterns switch. Each case: saved file text (null =
	# no file), what loads.
	var pattern_files: Array[Array] = [
		["no file", null, false],
		["on saved", "[video]\ncolour_patterns=true\n", true],
		["off saved", "[video]\ncolour_patterns=false\n", false],
		["palette only", "[video]\ncolours=\"safe\"\n", false],
	]
	for case: Array in pattern_files:
		_remove()
		if case[1] != null:
			var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
			file.store_string(case[1])
			file.close()
		var settings: PlayerSettings = PlayerSettings.new()
		settings.load_from(TEST_PATH)
		_check("patterns, %s" % case[0], settings.colour_patterns, case[2])
	_remove()
	var on_one: PlayerSettings = PlayerSettings.new()
	on_one.colour_patterns = true
	on_one.save_to(TEST_PATH)
	var on_read: PlayerSettings = PlayerSettings.new()
	on_read.load_from(TEST_PATH)
	_check("patterns round trip", on_read.colour_patterns, true)
	_remove()
	# Each case: switch on, team, its pattern. Off: no family is patterned (the
	# two bar ends alike); on: one stripes, the other dots.
	var patterns: Array[Array] = [
		[false, &"team_a", &""], [false, &"team_b", &""],
		[true, &"team_a", ArtTheme.PATTERN_STRIPES], [true, &"team_b", ArtTheme.PATTERN_DOTS],
		[true, &"", &""],
	]
	for case: Array in patterns:
		_check("pattern %s, %s" % [case[0], case[1]], ArtTheme.team_pattern(case[1], case[0]), case[2])
	var was_on: bool = ArtTheme.patterns_on
	var revision: int = ArtTheme.palette_revision
	ArtTheme.use_patterns(not was_on)
	_check("patterns switch redraws the marks", ArtTheme.palette_revision - revision, 1)
	ArtTheme.use_patterns(not was_on)
	_check("patterns same again: no redraw", ArtTheme.palette_revision - revision, 1)
	ArtTheme.use_patterns(was_on)

static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.004 and absf(a.g - b.g) < 0.004 and absf(a.b - b.b) < 0.004

# PT8-2: the world's light walked through the screens a player goes through. After
# every MATCH step each lit value must be the theme's (the neutral daylight), never
# a leftover of the warm menu; after every MENU step the menu's sun and haze. The
# theme's daylight itself must be neutral (no channel more than 0.06 off the others).
func _test_light_moods() -> void:
	var theme: ArtTheme = ArtTheme.current()
	var far: float = ChaseCamera.FAR_PLANE
	var nodes: Array[Node] = WorldBackdrop.environment(far, theme)
	var sun: DirectionalLight3D = nodes[0] as DirectionalLight3D
	var sky_fill: DirectionalLight3D = nodes[2] as DirectionalLight3D
	var holder: WorldEnvironment = nodes[3] as WorldEnvironment
	var env: Environment = holder.environment
	var match_haze: float = minf(theme.haze_from, far - WorldBackdrop.HAZE_SHORT_OF_FAR - 1.0)
	var menu_haze: float = far - WorldBackdrop.HAZE_SHORT_OF_FAR - WorldBackdrop.MENU_HAZE_BAND
	var match_mood: WorldBackdrop.Mood = WorldBackdrop.Mood.MATCH
	var menu_mood: WorldBackdrop.Mood = WorldBackdrop.Mood.MENU
	var steps: Array[Array] = [
		["menu", menu_mood], ["start a raid", match_mood], ["back to menu", menu_mood],
		["start again", match_mood], ["results", match_mood], ["menu after results", menu_mood],
		["rematch from menu", match_mood],
	]
	for step: Array in steps:
		WorldBackdrop.apply_mood(holder, far, theme, step[1])
		var tag: String = "light, %s" % step[0]
		if step[1] == menu_mood:
			_check(tag + ": menu sun", sun.light_color, WorldBackdrop.MENU_SUN_COLOUR)
			_check(tag + ": menu haze", env.fog_depth_begin, menu_haze)
			continue
		_check(tag + ": sun rotation", sun.rotation_degrees.is_equal_approx(WorldBackdrop.SUN_ROTATION_DEG), true)
		_check(tag + ": sun colour", sun.light_color, theme.sun_colour)
		_check(tag + ": sun energy", is_equal_approx(sun.light_energy, theme.sun_energy), true)
		_check(tag + ": ambient colour", env.ambient_light_color, theme.ambient_colour)
		_check(tag + ": ambient energy", env.ambient_light_energy, theme.ambient_energy)
		_check(tag + ": haze", env.fog_depth_begin, match_haze)
		_check(tag + ": sky fill untouched", sky_fill.light_color, theme.sky_fill_colour)
	var neutral: Array[Array] = [["sun", theme.sun_colour], ["sky fill", theme.sky_fill_colour],
		["ambient", theme.ambient_colour]]
	for each: Array in neutral:
		var c: Color = each[1]
		var spread: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
		_check("light, daylight %s is neutral (spread %.2f)" % [each[0], spread], spread <= 0.06, true)
	for node: Node in nodes:
		node.free()

# PA-2: the error log's header, folder, copied text, words and (headless) buttons.
func _test_error_log() -> void:
	var header: PackedStringArray = ErrorLog.header_lines()
	_check("log header: first line names the version", header[0],
		"=== Cash Grab %s ===" % ProjectSettings.get_setting("application/config/version"))
	for field: String in ["Godot", "OS", "CPU", "GPU", "Renderer", "Window", "Locale", "Started", "Log"]:
		var value: String = ""
		for line: String in header:
			if line.begins_with(field + ": "):
				value = line.trim_prefix(field + ": ")
		_check("log header: %s has a value" % field, value != "", true)
	_check("log header: no full path (account name)", "\n".join(header).contains(ErrorLog.log_dir()), false)
	_check("log dir: absolute", ErrorLog.log_dir().is_absolute_path(), true)
	_check("log dir: ends in logs", ErrorLog.log_dir().trim_suffix("/").get_file(), "logs")
	_check("log file: godot.log", ErrorLog.log_file().get_file(), "godot.log")

	# Twenty 9-byte lines "line 000\n" .. "line 019\n" (180 bytes).
	var sample_path: String = "user://log_copy_test.log"
	var sample: String = ""
	for i: int in 20:
		sample += "line %03d\n" % i
	var file: FileAccess = FileAccess.open(sample_path, FileAccess.WRITE)
	file.store_string(sample)
	file.close()
	# Each case: name, cap in bytes, path, the copied text.
	var cases: Array[Array] = [
		["all of a small file", ErrorLog.COPY_CAP, sample_path, sample],
		["cut mid-line starts at the next line", 30, sample_path, "line 017\nline 018\nline 019\n"],
		["cut on a line start keeps that line", 27, sample_path, "line 017\nline 018\nline 019\n"],
		["cap under one line copies nothing", 5, sample_path, ""],
		["no file", ErrorLog.COPY_CAP, "user://no_such_log.log", ""],
	]
	for case: Array in cases:
		var copied: String = ErrorLog.copy_text(case[1], case[2])
		_check("copy log: %s" % case[0], copied, case[3])
		_check("copy log: %s within the cap" % case[0], copied.to_utf8_buffer().size() <= case[1], true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sample_path))

	for key: StringName in [&"log_row", &"log_open", &"log_copy", &"log_copied", &"log_none"]:
		_check("log words: %s" % key, Words.say(key, "") != "", true)
	# Headless is unattended: neither button opens a window or fills the clipboard.
	_check("log buttons: folder not opened headless", ErrorLog.open_folder(), false)
	_check("log buttons: nothing copied headless", ErrorLog.copy_to_clipboard(), 0)

func _remove() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
