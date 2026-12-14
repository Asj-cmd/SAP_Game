class_name Ambience
extends Node
## Match background sound (PT15-11, REVIEW): outdoors a light wind and now and then a
## far-off bird, dog or passing car; indoors a quiet room tone with the outdoors heard
## muffled through the walls. Presentation only, never in `sim/`.
##
## Owned by GameAudio, which steps it every frame with the screen and the setting. It has
## its own players (never GameAudio's voice pool, so it can never take a voice a seize or
## a footstep needs), and its own RandomNumberGenerator (never the world's).
##
## Indoors or out is `SimWorld.zone_at` of the body the camera follows (`set_indoors`,
## from MatchRender). The 30 cm gaps between room boxes read as yard, so a changed answer
## must HOLD for HOLD_SECONDS before it counts, and then the mix moves over FADE_SECONDS:
## walking through a doorway never opens the outdoors.
##
## Levels (measured with `tools/make_ambience.gd level`; every file is made at -24 dBFS
## RMS for the beds and a -12 dBFS loudest 100 ms for the one-shots, so the dB here are
## what moves them): heard at full Effects slider, the wind bed is about -55 dBFS RMS, the
## room tone about -62, a one-shot's loudest moment about -46. A player's own footstep at
## the default Footsteps slider (0.4) is about -36.5 dBFS RMS, so both beds sit at least
## 18 dB under it.

const DIR: String = "res://content/ambience/"
const WIND_PATH: String = DIR + "wind.ogg"
const ROOM_PATH: String = DIR + "room_tone.ogg"
## Far-off one-shots, picked by weight: birds most often, dog and car rarer.
const ONE_SHOTS: Array[Dictionary] = [
	{"files": ["birds_1", "birds_2", "birds_3"], "weight": 3},
	{"files": ["dog_bark"], "weight": 1},
	{"files": ["car_pass"], "weight": 1},
]
const WIND_DB: float = -31.0
const ROOM_DB: float = -38.0
const ONE_SHOT_DB: float = -34.0
## The outdoor bed indoors: this much quieter, as well as muffled (CUTOFF_IN).
const OUTDOOR_INSIDE_DB: float = -9.0
const SILENT_DB: float = -80.0
## An indoors / outdoors answer must stay the same this long before it counts.
const HOLD_SECONDS: float = 0.5
## Then the mix moves from one to the other over this long.
const FADE_SECONDS: float = 1.5
## In and out of a match (the end sequence, results, menus).
const SCREEN_FADE_SECONDS: float = 0.5
## Seconds between one-shots (one at a time, never two at once).
const GAP_MIN: float = 12.0
const GAP_MAX: float = 30.0
## The outdoor bus's low-pass: open outdoors, 800 Hz indoors (muffled).
const CUTOFF_OUT: float = 20000.0
const CUTOFF_IN: float = 800.0
## Made at runtime like GameAudio's voice buses: a low-pass, sending to SFX (so the
## Effects slider sets every ambience sound). `default_bus_layout.tres` is untouched.
const OUTDOOR_BUS: String = "AmbOutdoor"
const SEND_BUS: StringName = &"SFX"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wind: AudioStreamPlayer = null
var _room: AudioStreamPlayer = null
var _shot: AudioStreamPlayer = null
var _shots: Array[Array] = [] # per ONE_SHOTS row, its loaded streams
var _filter: AudioEffectLowPassFilter = null
## How indoors the mix is, 0 (outdoors) .. 1 (indoors), and its hold state.
var _mix: Dictionary = {"fraction": 0.0, "counted": false, "seen": false, "held": 0.0}
## 0 .. 1: in a match with the setting on (fades over SCREEN_FADE_SECONDS).
var _level: float = 0.0
var _gap: float = 0.0
var _indoors: bool = false
## `--ambience-log` (debug): prints when the mix turns in or out and each one-shot.
var _log: bool = OS.get_cmdline_user_args().has("--ambience-log")

func _ready() -> void:
	_rng.randomize()
	_gap = _rng.randf_range(GAP_MIN * 0.5, GAP_MAX * 0.5)
	if not allowed():
		return
	var bus: StringName = _make_bus()
	_wind = _player(_load(WIND_PATH, true), bus)
	_room = _player(_load(ROOM_PATH, true), SEND_BUS)
	_shot = _player(null, bus)
	for row: Dictionary in ONE_SHOTS:
		var streams: Array = []
		for file: String in row["files"]:
			var stream: AudioStream = _load(DIR + file + ".ogg", false)
			if stream != null:
				streams.append(stream)
		_shots.append(streams)

## Capture, pilot and net-smoke runs and headless runs make no ambience at all
## (`--ambience-log` keeps it on in a pilot run, to log it).
static func allowed() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if OS.get_cmdline_user_args().has("--ambience-log"):
		return true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture") or arg.begins_with("--pilot") or arg.begins_with("--net-smoke"):
			return false
	return true

## Where the listener is this frame: indoors (a room's zone) or not (a yard, or no zone).
func set_indoors(indoors: bool) -> void:
	_indoors = indoors

## One frame: `in_match` (the match screen: raids, countdown, jail) and `enabled`
## (Settings "Background ambience").
func step(delta: float, in_match: bool, enabled: bool) -> void:
	if _wind == null:
		return
	var wanted: float = 1.0 if in_match and enabled else 0.0
	_level = move_toward(_level, wanted, maxf(delta, 0.0) / SCREEN_FADE_SECONDS)
	if _level <= 0.0:
		_indoors = false
		_mix = {"fraction": 0.0, "counted": false, "seen": false, "held": 0.0}
		for player: AudioStreamPlayer in [_wind, _room, _shot]:
			if player.playing:
				player.stop()
		return
	var was: bool = bool(_mix["counted"])
	_mix = mix_step(_mix, _indoors, delta)
	if _log and bool(_mix["counted"]) != was:
		print("AMBIENCE %s" % ("indoors" if bool(_mix["counted"]) else "outdoors"))
	var f: float = float(_mix["fraction"])
	# Equal-power-ish: the room tone comes up as a sine, the outdoors drops by
	# OUTDOOR_INSIDE_DB and closes its low-pass (log-spaced) as the listener goes in.
	var outdoor_db: float = WIND_DB + OUTDOOR_INSIDE_DB * f
	var room_gain: float = sin(f * PI * 0.5)
	_bed(_wind, outdoor_db + linear_to_db(maxf(_level, 0.0001)))
	_bed(_room, ROOM_DB + linear_to_db(maxf(_level * room_gain, 0.0001)))
	if _filter != null:
		_filter.cutoff_hz = CUTOFF_OUT * pow(CUTOFF_IN / CUTOFF_OUT, f)
	if _shot.playing:
		_shot.volume_db = ONE_SHOT_DB + linear_to_db(maxf(_level, 0.0001))
	elif _level >= 1.0:
		_gap -= delta
		if _gap <= 0.0:
			_play_one_shot()
			_gap = _rng.randf_range(GAP_MIN, GAP_MAX)

## The indoors fraction as a pure step. `state` {fraction, counted, seen, held}:
## `counted` the answer the mix follows, `seen` the last raw answer, `held` how long
## `seen` has differed from `counted`. A new raw answer counts once it has held
## HOLD_SECONDS; the fraction moves toward the counted answer at 1 / FADE_SECONDS a
## second.
static func mix_step(state: Dictionary, indoors: bool, delta: float) -> Dictionary:
	var counted: bool = bool(state.get("counted", false))
	var seen: bool = bool(state.get("seen", counted))
	var held: float = float(state.get("held", 0.0))
	var step_seconds: float = maxf(delta, 0.0)
	if indoors != seen:
		seen = indoors
		held = 0.0
	if seen != counted:
		held += step_seconds
		if held >= HOLD_SECONDS:
			counted = seen
			held = 0.0
	else:
		held = 0.0
	var target: float = 1.0 if counted else 0.0
	var fraction: float = move_toward(float(state.get("fraction", 0.0)), target,
		step_seconds / FADE_SECONDS)
	return {"fraction": fraction, "counted": counted, "seen": seen, "held": held}

func _play_one_shot() -> void:
	var total: int = 0
	for i: int in ONE_SHOTS.size():
		if not _shots[i].is_empty():
			total += int(ONE_SHOTS[i]["weight"])
	if total <= 0:
		return
	var pick: int = _rng.randi_range(0, total - 1)
	for i: int in ONE_SHOTS.size():
		if _shots[i].is_empty():
			continue
		pick -= int(ONE_SHOTS[i]["weight"])
		if pick < 0:
			var streams: Array = _shots[i]
			_shot.stream = streams[_rng.randi_range(0, streams.size() - 1)]
			_shot.pitch_scale = _rng.randf_range(0.95, 1.05)
			_shot.volume_db = ONE_SHOT_DB + linear_to_db(maxf(_level, 0.0001))
			_shot.play()
			if _log:
				print("AMBIENCE one-shot %s at %.1f dB" % [_shot.stream.resource_path.get_file(), _shot.volume_db])
			return

## Plays a bed at `db` (starting it if it stopped), or stops it when silent.
func _bed(player: AudioStreamPlayer, db: float) -> void:
	if player.stream == null:
		return
	if db <= SILENT_DB:
		if player.playing:
			player.stop()
		return
	player.volume_db = db
	if not player.playing:
		# Each bed starts somewhere new in its loop, so no two matches open alike.
		player.play(_rng.randf_range(0.0, maxf(player.stream.get_length() - 1.0, 0.0)))
		if _log:
			print("AMBIENCE start %s at %.1f dB on %s" % [player.stream.resource_path.get_file(), db, player.bus])

func _player(stream: AudioStream, bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = SILENT_DB
	add_child(player)
	return player

## A missing file plays nothing (the art fallback rule).
static func _load(path: String, loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	return stream

## The outdoor bus (or the one of that name already there: a second Ambience never
## adds another), and its low-pass. Falls back to SFX if the bus cannot be made.
func _make_bus() -> StringName:
	var bus: int = AudioServer.get_bus_index(OUTDOOR_BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, OUTDOOR_BUS)
		var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		filter.cutoff_hz = CUTOFF_OUT
		AudioServer.add_bus_effect(bus, filter)
		AudioServer.set_bus_send(bus, SEND_BUS)
	if AudioServer.get_bus_effect_count(bus) > 0:
		_filter = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	return StringName(OUTDOOR_BUS) if _filter != null else SEND_BUS
