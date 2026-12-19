extends Node
## `--audio-focus-cycle[=N]` (PT19-9, debug): switches the window away and back N
## times (default 10) and checks after each switch that sound still plays, then quits.
##
## Each cycle, ~1.5 s apart:
##   alttab    a real Alt+Tab away (Windows: WScript.Shell SendKeys from a PowerShell
##             child), 1.5 s on the other window, a real Alt+Tab back;
##   minimise  DisplayServer minimise, 1.5 s, restore and bring to the front;
##   synthetic NOTIFICATION_APPLICATION_FOCUS_OUT / _IN sent through the tree;
##   device    (only when named in `--audio-focus-modes=`) the output moved to the first
##             named device and back to "Default".
## `--audio-focus-away=s` sets the time away (1.5 s).
## After each switch the menu music should be playing and one UI click is played; the
## Music and SFX buses' peaks are read every frame for PEAK_SECONDS (> HEARD_DB =
## heard). One line per switch: focus, music player state, bus volumes and mutes,
## output device (and whether it is in the device list), max_fps, low-processor mode,
## the two peaks, and how many focus recoveries GameAudio ran.
##
##   node autobuild/run_game.mjs --exe=build/CashGrab.exe --timeout=200 -- --audio-focus-cycle=10
##   node autobuild/run_game.mjs --timeout=200 -- --audio-focus-cycle=10 [--audio-focus-modes=minimise]
##
## On a music screen (menu) the music must be heard too; under a match (`--solo`)
## only the click counts. Presentation only; never in a normal run. Ends with "AUDIO FOCUS: n of m heard" and quits 0 if all were heard.

const HEARD_DB: float = -60.0
const SETTLE_SECONDS: float = 1.0
const PEAK_SECONDS: float = 0.6
const START_SECONDS: float = 6.0

var _cycles: int = 10
var _away: float = 1.5
var _modes: PackedStringArray = PackedStringArray(["alttab", "minimise", "synthetic"])
var _heard: int = 0
var _checks: int = 0

static func requested(args: PackedStringArray) -> bool:
	for arg: String in args:
		if arg.begins_with("--audio-focus-cycle"):
			return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--audio-focus-cycle="):
			_cycles = maxi(int(arg.substr(20)), 1)
		if arg.begins_with("--audio-focus-away="):
			_away = maxf(float(arg.substr(19)), 0.1)
		if arg.begins_with("--audio-focus-modes="):
			_modes = arg.substr(20).split(",", false)
	_run.call_deferred()

func _audio() -> GameAudio:
	var main: GameMain = get_parent() as GameMain
	return main.audio if main != null else null

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _run() -> void:
	await _wait(START_SECONDS)
	print("AUDIO FOCUS: start, devices %s" % [AudioServer.get_output_device_list()])
	_measure("before")
	await _wait(PEAK_SECONDS + 0.2)
	for cycle: int in _cycles:
		for mode: String in _modes:
			await _switch(mode)
			await _wait(SETTLE_SECONDS)
			await _measure("cycle %d %s" % [cycle + 1, mode])
	print("AUDIO FOCUS: %d of %d heard" % [_heard, _checks])
	get_tree().quit(0 if _heard == _checks else 1)

func _switch(mode: String) -> void:
	match mode:
		"alttab":
			_alt_tab()
			await _wait(_away)
			print("  away: focused %s" % DisplayServer.window_is_focused())
			_alt_tab()
		"minimise":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
			await _wait(_away)
			print("  away: mode %d" % DisplayServer.window_get_mode())
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_move_to_foreground()
		"device":
			# Only with `--audio-focus-modes=...,device`: the output moved to the first
			# named device and back to "Default", as a headset plugged in and out would.
			var named: PackedStringArray = AudioServer.get_output_device_list()
			named.erase("Default")
			if not named.is_empty():
				AudioServer.output_device = named[0]
			await _wait(_away)
			print("  away: device %s" % AudioServer.output_device)
			AudioServer.output_device = "Default"
		"synthetic":
			get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			await _wait(_away)
			get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)

## A real Alt+Tab, sent by a PowerShell child (no wait for it).
func _alt_tab() -> void:
	OS.create_process("powershell", PackedStringArray(["-NoProfile", "-Command",
		"(New-Object -ComObject WScript.Shell).SendKeys('%{TAB}')"]))

func _bus_text(bus: StringName) -> String:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return "%s none" % bus
	return "%s %.1f dB%s" % [bus, AudioServer.get_bus_volume_db(index),
		" MUTED" if AudioServer.is_bus_mute(index) else ""]

func _measure(label: String) -> void:
	var audio: GameAudio = _audio()
	if audio == null:
		print("AUDIO FOCUS: no GameMain")
		return
	audio.play_ui()
	var music_bus: int = AudioServer.get_bus_index(&"Music")
	var sfx_bus: int = AudioServer.get_bus_index(&"SFX")
	var music_peak: float = -200.0
	var sfx_peak: float = -200.0
	var until: int = Time.get_ticks_msec() + int(PEAK_SECONDS * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if music_bus >= 0:
			music_peak = maxf(music_peak, AudioServer.get_bus_peak_volume_left_db(music_bus, 0))
		if sfx_bus >= 0:
			sfx_peak = maxf(sfx_peak, AudioServer.get_bus_peak_volume_left_db(sfx_bus, 0))
	var music: AudioStreamPlayer = audio._music
	var device: String = AudioServer.output_device
	# Under a match the music is meant to be silent: only the click counts there.
	var wants_music: bool = GameAudio.music_wanted(audio._screen)
	var heard: bool = (music_peak > HEARD_DB or not wants_music) and sfx_peak > HEARD_DB
	_checks += 1
	if heard:
		_heard += 1
	print("AUDIO FOCUS: %s | %s | screen %s | focused %s | music playing %s paused %s %.1f dB | %s, %s, %s, %s | device %s (listed %s) | max_fps %d low_cpu %s | peak music %.1f sfx %.1f | recoveries %d" % [
		label, "HEARD" if heard else "SILENT", audio._screen, DisplayServer.window_is_focused(),
		music.playing if music != null else false, music.stream_paused if music != null else false,
		music.volume_db if music != null else 0.0,
		_bus_text(&"Master"), _bus_text(&"Music"), _bus_text(&"SFX"), _bus_text(&"Footsteps"),
		device, device in AudioServer.get_output_device_list(), Engine.max_fps,
		OS.low_processor_usage_mode, music_peak, sfx_peak, audio.focus_recoveries])
