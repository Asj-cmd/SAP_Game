class_name GameAudio
extends Node
## Presentation-only sound (P5-3). Ordinary household sounds, nothing cartoon (D2).
##
## Never touched by `sim/`: GameMain spots events from the confirmed state and
## calls `play` / `footstep` here. Variants are chosen with this node's own RNG, never
## the simulation's. A missing file plays nothing (the art fallback rule), so a build
## without the audio folder, or the headless dummy driver, stays silent and error-free.
##
## World sounds are attenuated by hand against the listener (the chase camera) instead of
## AudioStreamPlayer3D: the seats live in SubViewports and the world is in centimetres.
## PT15-10 adds left/right through a panner on each pool voice's own bus (`pan_of`).

const SFX_DIR: String = "res://art/audio/sfx/"
## The menu music (PT3-1). One file, so a swap is a rename (HOW_TO_PLAY.md,
## "Changing the menu music").
const MUSIC_PATH: String = "res://content/music/menu.ogg"
## Voices shared by `play` and `play_flat` (PT15-1: 8 -> 12; `pick_voice` shares them out).
const POOL_SIZE: int = 12
## PT15-1 voice classes (every EVENTS row has one, `class`):
##   key    a game event a player must hear (seize, jailed, free, grab, cash, drop,
##          throw, spotted, sting, tick): uses the reserved voices, steals a step
##   step   footsteps and landings: capped, dropped when quiet, stolen first
##   minor  small world sounds (bundle_land): never in the reserve, stolen after steps
##   fixed  the jingles and the receipt's till and stamp: like key, never stolen
const CLASS_KEY: StringName = &"key"
const CLASS_STEP: StringName = &"step"
const CLASS_MINOR: StringName = &"minor"
const CLASS_FIXED: StringName = &"fixed"
## At most this many step-class voices at once.
const STEP_VOICES_MAX: int = 4
## A step quieter than this (final volume_db) is not played.
const STEP_FLOOR_DB: float = -40.0
## The last this many free voices are kept for key and fixed sounds.
const RESERVED_VOICES: int = 3
## Nothing farther than this (world units, 25 m) from the listener is heard.
const HEARING_RANGE: float = 2500.0
## One footstep per this much ground travelled.
const STEP_DISTANCE: float = 120.0
## Other bodies' sounds are never louder than the player's own steps.
const OTHER_BODY_DB: float = -5.0
const MUSIC_MENU_DB: float = 0.0
## Where a fade-out ends before the stream is paused.
const MUSIC_SILENT_DB: float = -80.0
const MUSIC_FADE_SECONDS: float = 1.0
## PT15-10 (REVIEW): left/right direction of world sounds. Never hard-panned, so both
## ears always hear a sound; centre within PAN_DEADZONE (world units) of the body the
## camera follows.
const PAN_MAX: float = 0.8
const PAN_DEADZONE: float = 50.0
## Each pool voice plays on its own bus, `VOICE_BUS_PREFIX + index`, holding one
## AudioEffectPanner and sending to the event's bus (SFX, Footsteps or Music), so the
## volume sliders still set it. Made at runtime; `default_bus_layout.tres` is untouched.
const VOICE_BUS_PREFIX: String = "Voice"
## The screens with music (PT3-1); see `music_wanted`.
const MUSIC_SCREENS: Array[StringName] = [&"menu", &"lobby", &"results"]

## Where the music is sent back to the start, if the file has silence after its last
## note (measured with `tools/audio_probe.gd --ends`). 0 = play the whole file.
## "Trouble in the Garden" (106 s) is silent after 104.3 s (PT3-1).
const MUSIC_LOOP_END: float = 104.4

## event -> {files: [names without .ogg], db: float, optional pitch: float, optional
## bus: StringName (default `DEFAULT_BUS`), optional path: a full res:// path that wins
## over SFX_DIR + file}. Each bus has its own volume slider (PT2-3).
const DEFAULT_BUS: StringName = &"SFX"
## The jail sound lives on its own in content/ so the user can swap in their own
## recording (HOW_TO_PLAY.md, "Changing the jail sound").
const JAILED_PATH: String = "res://content/sfx/jailed.ogg"
const EVENTS: Dictionary = {
	&"step": {"files": ["step_wood_1", "step_wood_2", "step_wood_3"], "db": -8.0, "bus": &"Footsteps", "class": &"step"},
	&"grab": {"files": ["grab_1", "grab_2"], "db": 3.0, "class": &"key"},
	&"throw": {"files": ["throw"], "db": -3.0, "class": &"key"},
	&"seize": {"files": ["seize_thump", "seize_cloth"], "db": -2.0, "class": &"key"},
	&"free": {"files": ["free"], "db": -3.0, "class": &"key"},
	&"land": {"files": ["land"], "db": -6.0, "class": &"step"},
	&"cash": {"files": ["cash_1", "cash_2"], "db": -11.0, "class": &"key"},
	# PT3-2: paper, not metal. `grab` is a banknote flutter, `cash` (banked) and
	# `drop` (let go straight down) a soft bundle thud, `bundle_land` a quieter one
	# where a thrown or dropped bundle comes to rest. The dB levels bring each file to
	# the loudness of the files they replaced (rms of the first 0.25 s, audio_probe).
	&"drop": {"files": ["drop"], "db": -7.0, "class": &"key"},
	&"bundle_land": {"files": ["bundle_land"], "db": -13.0, "class": &"minor"},
	&"sting": {"files": ["sting"], "db": -6.0, "class": &"key"},
	# PT2-4: match end, heard by the local seat's family only, on the Music bus so the
	# Music slider sets them. PT15-16 (REVIEW): made by `tools/make_jingles.gd`, the
	# losers' sad trombone "womp womp womp wommmp" (2.6 s) and the winners' kazoo and
	# brass "ta-da-DAAA" with a trill (2.1 s), each at the menu track's loud-part level
	# (-26.3 dBFS), so 0 dB here plays them as loud as the menu music. `win` (a match
	# with no end sequence) plays the same ta-da as the winners' scene.
	&"win": {"files": ["jingle_winners"], "db": 0.0, "bus": &"Music", "path": "res://art/audio/music/jingle_winners.ogg", "class": &"fixed"},
	&"lose": {"files": ["jingle_lose"], "db": 0.0, "bus": &"Music", "path": "res://art/audio/music/jingle_lose.ogg", "class": &"fixed"},
	# PT13-2: the winners' scene of the end sequence. The losers' scene plays `lose`;
	# both follow the SCENE for every viewer (`EndSequence.jingle_between`).
	&"win_scene": {"files": ["jingle_winners"], "db": 0.0, "bus": &"Music", "path": "res://art/audio/music/jingle_winners.ogg", "class": &"fixed"},
	# PT15-16 (REVIEW): the front page: a camera shutter, then a printing-press thunk
	# at 0.35 s (0.8 s, `tools/make_jingles.gd`). On SFX like the receipt's stamp; its
	# loudest 100 ms (-11.5 dBFS) is the stamp's as played (-10.4 at -1 dB; PT21-8's
	# new stamp is kept at that level).
	# PT17-6 (REVIEW): the page now spins in, so it opens with a whoosh and a paper slap
	# as it lands (1.4 s); the shutter went to the photo (PT17-5). `front_page.ogg` stays
	# in the music folder, unused. `page_stamp` is the "RICH!" rubber stamp landing on it,
	# and since PT22-2 the receipt's WINNER stamp too.
	&"front_page": {"files": ["page_whoosh"], "db": -4.0, "path": "res://art/audio/music/page_whoosh.ogg", "class": &"fixed"},
	&"page_stamp": {"files": ["page_stamp"], "db": -2.0, "path": "res://art/audio/music/page_stamp.ogg", "class": &"fixed"},
	# PT17-5 (REVIEW): the family photo's flash: the front page's shutter alone (two
	# clicks and a spring tick, 0.3 s, `tools/make_jingles.gd` page "shutter").
	&"shutter": {"files": ["photo_shutter"], "db": 0.0, "path": "res://art/audio/music/photo_shutter.ogg", "class": &"fixed"},
	# PT19-5 (REVIEW): a gold coin from the losers' piggy bank hitting the pavement, once
	# per coin at its first landing (`EndFlow`): a tick and a bright metal ring with a
	# small second tap (0.42 s, `tools/make_jingles.gd` page "clink", peak -3 dBFS).
	&"coin_clink": {"files": ["coin_clink"], "db": -10.0, "class": &"fixed"},
	&"jailed": {"files": ["jailed"], "db": -3.0, "path": JAILED_PATH, "class": &"key"},
	# PT2-2: a carrier spotted by the family whose cash it holds. Placeholder: the
	# sting, pitched up; PT2-4 may give it its own file.
	&"spotted": {"files": ["sting"], "db": -5.0, "pitch": 1.25, "class": &"key"},
	&"tick": {"files": ["tick"], "db": -8.0, "class": &"key"},
	&"ui": {"files": ["ui_click"], "db": -8.0, "class": &"fixed"},
	# PT12-3: the results receipt. A small till bell (Kenney Impact Sounds
	# impactBell_heavy_002, pitched up) as each raid line prints. PT21-8 (REVIEW): the
	# WINNER stamp is a firm short thunk (Kenney impactPunch_heavy_002, unpitched: 0.28 s
	# to die away, against the old seize thump's boomy 0.40 s slowed to 0.85), played on
	# the frame it lands (`ResultsPanel.cues_between`). -1.2 dB keeps its loudest 100 ms
	# (-10.2 dBFS in the file) at the old stamp's -11.4 as played. PT22-2: the receipt's
	# stamp now plays the newspaper's `page_stamp` (`ResultsPanel.STAMP_CUE`); `stamp`
	# is kept, unused.
	&"till": {"files": ["till_bell"], "db": -10.0, "pitch": 1.45, "class": &"fixed"},
	&"stamp": {"files": ["stamp_thunk"], "db": -1.2, "class": &"fixed"},
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary[String, AudioStream] = {} # by res:// path
var _pool: Array[AudioStreamPlayer] = []
## One record per `_pool` voice, kept apart from the nodes (PT15-1):
## {busy: bool, klass: StringName, db: float, started: int}.
var _voices: Array[Dictionary] = []
## Counts every voice started, so the oldest busy voice is the lowest `started`.
var _voice_serial: int = 0
var _ui: AudioStreamPlayer = null
## PT15-6: the hover tick's own player, and when it last played.
var _ui_hover: AudioStreamPlayer = null
var _hover_last_ms: int = -1
const HOVER_DB: float = -20.0
const HOVER_PITCH: float = 1.5
const HOVER_GAP_MS: int = 60
var _music: AudioStreamPlayer = null
var _screen: StringName = &"menu"
## The music's state as `music_step` last left it (PT13-2): volume_db, paused,
## playing (has a playback, running or paused), position (seconds).
var _music_state: Dictionary = {}
## PT15-11: the match background (wind, room tone, far-off one-shots), own players.
var ambience: Ambience = null
var _listener: Vector3 = Vector3.ZERO
var _has_listener: bool = false
## PT15-10: the body the camera follows (pan is measured from it) and the camera's
## flat right; a zero `_listen_right` means no direction (every sound centred).
var _listen_centre: Vector3 = Vector3.ZERO
var _listen_right: Vector3 = Vector3.ZERO
## Per pool voice: its bus index (-1: none, plays on the event's bus unpanned) and
## its panner.
var _voice_bus: Array[int] = []
var _voice_panner: Array[AudioEffectPanner] = []
## PT19-9: how many times the window came back and `_recover_focus` ran (debug readout).
var focus_recoveries: int = 0

# Per-body footstep and landing state, and the match-level trackers.
var _step_last: Dictionary[int, Vector3] = {}
var _step_travel: Dictionary[int, float] = {}
var _air_frames: Dictionary[int, int] = {}
var _scores: Dictionary[StringName, int] = {}
var _phase: int = -1
var _last_count_second: int = -1

func _ready() -> void:
	_rng.randomize()
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_pool.append(player)
		_voices.append({"busy": false, "klass": CLASS_MINOR, "db": 0.0, "started": 0})
		_make_voice_bus(i)
	_ui = AudioStreamPlayer.new()
	_ui.bus = &"SFX"
	add_child(_ui)
	_ui_hover = AudioStreamPlayer.new()
	_ui_hover.bus = &"SFX"
	add_child(_ui_hover)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	if ResourceLoader.exists(MUSIC_PATH):
		var loop: AudioStream = load(MUSIC_PATH) as AudioStream
		if loop is AudioStreamOggVorbis:
			(loop as AudioStreamOggVorbis).loop = true
		_music.stream = loop
		_music.volume_db = MUSIC_MENU_DB
		_music.play()
		_music_state = {"volume_db": MUSIC_MENU_DB, "paused": false, "playing": true, "position": 0.0}
	ambience = Ambience.new()
	add_child(ambience)
	# Every button in every panel clicks, whoever builds it.
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node as BaseButton
		button.pressed.connect(func() -> void: play_ui())
		# PT15-6: a soft tick when the mouse comes onto a button, or a pad /
		# keyboard moves the focus there (not the focus a click gives).
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				play_ui_hover())
		button.focus_entered.connect(func() -> void:
			if not button.disabled and not UiTheme.is_click_focus():
				play_ui_hover())

## PT19-9: the window coming back (Alt+Tab back, restore from minimised, a phone-style
## resume) runs `_recover_focus`. The game never mutes or pauses sound when it loses
## focus; this only puts back anything that went wrong while it was away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_recover_focus()

## Reads the audio state, asks `focus_recovery` what to put right and does it. Cheap and
## idempotent: runs on every focus-in, not only when something looks wrong.
func _recover_focus() -> void:
	if not is_inside_tree():
		return
	focus_recoveries += 1
	var state: Dictionary = {
		"music_wanted": music_wanted(_screen),
		"has_music": _music != null and _music.stream != null,
		"music_playing": _music != null and _music.playing,
		"music_paused": _music != null and _music.stream_paused,
		"device": AudioServer.output_device,
		"devices": AudioServer.get_output_device_list(),
	}
	var actions: Dictionary = focus_recovery(state)
	if bool(actions["apply_volumes"]):
		PlayerSettings.current().apply_audio()
		# Buses no slider drives (each voice's panner bus, the outdoor filter) are never
		# muted on purpose.
		for bus: int in AudioServer.bus_count:
			if not PlayerSettings.AUDIO_BUSES.has(AudioServer.get_bus_name(bus)):
				AudioServer.set_bus_mute(bus, false)
	if String(actions["device"]) != "":
		AudioServer.output_device = String(actions["device"])
	if bool(actions["unpause_music"]):
		_music.stream_paused = false
	if bool(actions["restart_music"]):
		_music.play(float(_music_state.get("position", 0.0)))

## What to put right when the window comes back (PT19-9), as a pure rule. `state`:
## music_wanted (the screen has music), has_music (a player with a stream), music_playing,
## music_paused, device (`AudioServer.output_device`), devices (the output device list).
## Returns:
## - apply_volumes: always (the volume sliders and mutes pushed to the buses again);
## - device: "Default" when the device in use (not already "Default") is empty or no
##   longer in the list (the headset was unplugged while away), else "" (leave it);
## - unpause_music: a music screen with the music paused;
## - restart_music: a music screen with a stream that lost its playback.
## Under a match nothing about the music changes (`music_step` keeps it paused there).
static func focus_recovery(state: Dictionary) -> Dictionary:
	var wanted: bool = bool(state.get("music_wanted", false)) and bool(state.get("has_music", false))
	var paused: bool = bool(state.get("music_paused", false))
	var playing: bool = bool(state.get("music_playing", false))
	var device: String = String(state.get("device", ""))
	var devices: PackedStringArray = PackedStringArray(state.get("devices", PackedStringArray()))
	# "Default" is never re-set: it follows Windows' default device by itself, and an
	# empty list (the dummy driver) lists nothing.
	var reset: bool = device != "Default" and not devices.has(device)
	return {
		"apply_volumes": true,
		"device": "Default" if reset else "",
		"unpause_music": wanted and paused,
		"restart_music": wanted and not playing and not paused,
	}

func _process(delta: float) -> void:
	_collect_warm(false)
	_step_music(delta)
	if ambience != null:
		ambience.step(delta, _screen == &"match", PlayerSettings.current().ambience)

## One frame of the music (PT13-2): read what the player is really doing, step it
## with `music_step` toward what `_screen` wants, and copy the result onto the
## player. Nothing else touches the player, so whatever stopped, paused or muted it
## is put right within one fade.
func _step_music(delta: float) -> void:
	if _music == null or _music.stream == null:
		return
	var position: float = float(_music_state.get("position", 0.0))
	if _music.playing:
		position = _music.get_playback_position()
	var now: Dictionary = {
		"volume_db": _music.volume_db,
		# A paused playback reads `playing` false in Godot 4; it still exists.
		"paused": _music.stream_paused,
		"playing": _music.playing or _music.stream_paused,
		"position": position,
	}
	var next: Dictionary = music_step(now, _screen, delta)
	_music_state = next
	_music.volume_db = float(next["volume_db"])
	if bool(next["seek"]) and _music.playing:
		_music.seek(float(next["position"]))
	if bool(next["paused"]):
		if _music.playing:
			_music.stream_paused = true
	elif bool(next["playing"]):
		if _music.stream_paused:
			_music.stream_paused = false
		if not _music.playing:
			# Lost its playback (ended, or never started): carry on where it was.
			_music.play(float(next["position"]))

## The music rule as a pure step (PT13-2), replacing the Tween fade whose kill and
## pause callback could leave the music paused or at -80 with nothing running to
## bring it back. `state` {volume_db, paused, playing, position}: what the player is
## doing now (missing keys: no player yet, silent and stopped). Returns the state to
## copy onto the player, plus `seek` (true: jump to `position`).
## - The screen wants music: playing, not paused, the volume moving linearly in dB to
##   MUSIC_MENU_DB at (MUSIC_MENU_DB - MUSIC_SILENT_DB) / MUSIC_FADE_SECONDS per second.
##   Whatever the state was (stopped, paused, stuck at -80), that is where it goes.
## - It does not: the volume moves the same way to MUSIC_SILENT_DB, and the stream is
##   paused once it gets there (so it resumes where it was).
## - Playing and audible: the position moves on, and at MUSIC_LOOP_END it goes back
##   to the start.
static func music_step(state: Dictionary, screen: StringName, delta: float) -> Dictionary:
	var wanted: bool = music_wanted(screen)
	var volume: float = float(state.get("volume_db", MUSIC_SILENT_DB))
	if not is_finite(volume):
		volume = MUSIC_SILENT_DB
	volume = clampf(volume, MUSIC_SILENT_DB, MUSIC_MENU_DB)
	var paused: bool = bool(state.get("paused", false))
	var playing: bool = bool(state.get("playing", false))
	var position: float = float(state.get("position", 0.0))
	if not is_finite(position) or position < 0.0:
		position = 0.0
	var rate: float = (MUSIC_MENU_DB - MUSIC_SILENT_DB) / MUSIC_FADE_SECONDS
	var step: float = rate * maxf(delta, 0.0)
	if wanted:
		playing = true
		paused = false
		volume = move_toward(volume, MUSIC_MENU_DB, step)
	else:
		volume = move_toward(volume, MUSIC_SILENT_DB, step)
		paused = volume <= MUSIC_SILENT_DB
	var seek: bool = false
	if playing and not paused:
		position += maxf(delta, 0.0)
		if MUSIC_LOOP_END > 0.0 and position >= MUSIC_LOOP_END:
			position = 0.0
			seek = true
	return {"volume_db": volume, "paused": paused, "playing": playing, "position": position,
		"seek": seek}

## The rule for when the menu music plays (PT3-1): around a match, never under it.
## The end sequence (PT2-7) is silent apart from its jingle; it calls
## `set_screen(&"end_sequence")` while it runs and `&"results"` when the panel opens.
## An unknown screen is silent, so a new screen has to be added here on purpose.
static func music_wanted(screen: StringName) -> bool:
	return screen in MUSIC_SCREENS

## What the player is looking at now (`&"menu"`, `&"lobby"`, `&"match"`,
## `&"end_sequence"`, `&"results"`). Safe to call every frame, and before the player
## exists: it only records the screen; `_step_music` fades toward it each frame
## (in over MUSIC_FADE_SECONDS out of a match; out, then paused, into one).
func set_screen(screen: StringName) -> void:
	_screen = screen

## Where sounds are heard from. `position` (the camera) sets the fall-off; `centre`
## (the body the camera follows: the own body, or the teammate a jailed player
## watches, PT15-7) and the camera's `right` set the left/right pan (PT15-10). With no
## `right`, every sound is centred.
func set_listener(position: Vector3, centre: Vector3 = position,
		right: Vector3 = Vector3.ZERO) -> void:
	_listener = position
	_has_listener = true
	_listen_centre = centre
	_listen_right = right

## The left/right pan of a sound at `at` (PT15-10), -PAN_MAX (left) .. +PAN_MAX
## (right): the flat (x, z) direction from `centre` to the sound, dotted with the
## flat `right`, times PAN_MAX; the sine of the bearing, so straight ahead and
## straight behind are both centre (stereo has no front or back). 0 within
## PAN_DEADZONE of `centre`, with no listener, or with no `right`.
static func pan_of(at: Vector3, centre: Vector3, right: Vector3, has_listener: bool) -> float:
	if not has_listener:
		return 0.0
	var offset: Vector2 = Vector2(at.x - centre.x, at.z - centre.z)
	var side: Vector2 = Vector2(right.x, right.z)
	if offset.length() <= PAN_DEADZONE or side.length_squared() < 0.000001:
		return 0.0
	return clampf(offset.normalized().dot(side.normalized()), -1.0, 1.0) * PAN_MAX

## Voice `index`'s own bus with a panner (PT15-10), or the one of that name already
## there (a second GameAudio, or a reload, never adds more buses).
func _make_voice_bus(index: int) -> void:
	var bus_name: String = VOICE_BUS_PREFIX + str(index)
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, bus_name)
		AudioServer.add_bus_effect(bus, AudioEffectPanner.new())
		AudioServer.set_bus_send(bus, DEFAULT_BUS)
	var panner: AudioEffectPanner = null
	if AudioServer.get_bus_effect_count(bus) > 0:
		panner = AudioServer.get_bus_effect(bus, 0) as AudioEffectPanner
	_voice_bus.append(bus if panner != null else -1)
	_voice_panner.append(panner)

## Points `player` (pool voice `index`) at `event`'s bus with `pan`: through its own
## voice bus when it has one, else straight onto the event's bus, centred.
func _route_voice(index: int, player: AudioStreamPlayer, event: StringName, pan: float) -> void:
	var target: StringName = _bus_of(event)
	var bus: int = _voice_bus[index] if index < _voice_bus.size() else -1
	if bus < 0 or AudioServer.get_bus_name(bus) != VOICE_BUS_PREFIX + str(index):
		player.bus = target
		return
	AudioServer.set_bus_send(bus, target)
	_voice_panner[index].pan = pan
	player.bus = StringName(VOICE_BUS_PREFIX + str(index))

func play_ui() -> void:
	var stream: AudioStream = _pick(&"ui")
	if stream != null:
		_ui.stream = stream
		_ui.volume_db = float(EVENTS[&"ui"]["db"])
		_ui.play()

## PT15-6 (REVIEW): the hover tick, the click's own sound pitched up and quiet,
## on its own player so it never cuts a click; not again within HOVER_GAP_MS.
func play_ui_hover() -> void:
	var now: int = Time.get_ticks_msec()
	if not hover_due(now, _hover_last_ms):
		return
	var stream: AudioStream = _pick(&"ui")
	if stream == null or _ui_hover == null:
		return
	_hover_last_ms = now
	_ui_hover.stream = stream
	_ui_hover.volume_db = HOVER_DB
	_ui_hover.pitch_scale = HOVER_PITCH
	_ui_hover.play()

## Is a hover tick allowed at `now_ms`, the last one at `last_ms` (-1 = never)?
static func hover_due(now_ms: int, last_ms: int) -> bool:
	return last_ms < 0 or now_ms - last_ms >= HOVER_GAP_MS

## A world sound at `at`. `own` marks the local player's body, heard at full level.
func play(event: StringName, at: Vector3, own: bool = false) -> void:
	var distance: float = 0.0
	if _has_listener:
		distance = Vector2(at.x - _listener.x, at.z - _listener.z).length()
		if distance > HEARING_RANGE:
			return
	var db: float = float(EVENTS[event]["db"])
	if not own:
		db += OTHER_BODY_DB
	# Plain linear fall-off to silence at the edge of hearing.
	db += linear_to_db(maxf(1.0 - distance / HEARING_RANGE, 0.001))
	var stream: AudioStream = _pick(event)
	if stream == null:
		return
	var index: int = _take_voice(event, db)
	if index < 0:
		return
	var player: AudioStreamPlayer = _pool[index]
	player.stream = stream
	# PT15-10: the own body's sounds stay centred.
	var pan: float = 0.0 if own else pan_of(at, _listen_centre, _listen_right, _has_listener)
	_route_voice(index, player, event, pan)
	player.volume_db = db
	player.pitch_scale = _rng.randf_range(0.94, 1.06)
	player.play()

## PT22-2: loads `events`' files now (if not loaded yet), so that playing one later
## is not a load on that frame. The receipt asks as it opens.
func prepare(events: Array[StringName]) -> void:
	for event: StringName in events:
		var row: Dictionary = EVENTS.get(event, {})
		for file: String in row.get("files", []):
			_stream_at(String(row.get("path", SFX_DIR + file + ".ogg")))

## A sound with no place: cash banked, the sting, the countdown.
func play_flat(event: StringName) -> void:
	var stream: AudioStream = _pick(event)
	if stream == null:
		return
	var index: int = _take_voice(event, float(EVENTS[event]["db"]))
	if index < 0:
		return
	var player: AudioStreamPlayer = _pool[index]
	player.stream = stream
	_route_voice(index, player, event, 0.0)
	player.volume_db = float(EVENTS[event]["db"])
	player.pitch_scale = float(EVENTS[event].get("pitch", 1.0))
	player.play()

## Called once per body per frame with where it is and whether it is walking on the floor.
## One step per STEP_DISTANCE travelled; landing after more than a few frames in the air.
## `silent` (PT6-5, the SNEAK crouch rule): the steps are counted but not played.
func body(entity_id: int, position: Vector3, grounded: bool, walking: bool, own: bool,
		silent: bool = false) -> void:
	var last: Vector3 = _step_last.get(entity_id, position)
	_step_last[entity_id] = position
	var moved: float = Vector2(position.x - last.x, position.z - last.z).length()
	if moved > 300.0:
		moved = 0.0 # a respawn or a snap, not a walk
	if grounded and walking:
		var travelled: float = _step_travel.get(entity_id, 0.0) + moved
		if travelled >= STEP_DISTANCE:
			travelled = fmod(travelled, STEP_DISTANCE)
			if not silent:
				play(&"step", position, own)
		_step_travel[entity_id] = travelled
	if grounded:
		if _air_frames.get(entity_id, 0) > 8 and walking:
			play(&"land", position, own)
		_air_frames[entity_id] = 0
	else:
		_air_frames[entity_id] = _air_frames.get(entity_id, 0) + 1

## Match-level sounds from the confirmed world: a deposit, the countdown, round end.
## The match-end jingle is not here: GameMain calls `match_end_jingle` when its
## end sequence starts (PT2-7), or at once when there is none.
func match_state(world: SimWorld, _local_team: StringName = &"") -> void:
	for team_id: StringName in world.teams:
		var score: int = world.score_for(team_id)
		if _scores.has(team_id) and score > _scores[team_id]:
			play_flat(&"cash")
		_scores[team_id] = score
	var phase: int = int(world.match_phase)
	if phase != _phase:
		if phase == SimWorld.MatchPhase.ROUND_END:
			play_flat(&"sting")
		_last_count_second = -1
		_phase = phase
	if phase == SimWorld.MatchPhase.COUNTDOWN:
		var second: int = int(ceil(SimWorld.ticks_to_seconds(world.phase_ticks_remaining)))
		if second != _last_count_second:
			if _last_count_second != -1:
				play_flat(&"tick")
			_last_count_second = second

## The match-end jingle (PT2-4), heard by the local seat's family only: win or
## lose, or the plain sting for a drawn match. `local_team` &"" (a dedicated host)
## hears nothing. Called once per match end, by GameMain (PT2-7).
func match_end_jingle(winner: StringName, local_team: StringName) -> void:
	if local_team == &"":
		return
	if winner == &"":
		play_flat(&"sting") # no winner: the plain round-end sting
	else:
		play_flat(&"win" if winner == local_team else &"lose")

## Forget per-body and match state (a new match starts).
func reset() -> void:
	_step_last.clear()
	_step_travel.clear()
	_air_frames.clear()
	_scores.clear()
	_phase = -1
	_last_count_second = -1

func _pick(event: StringName) -> AudioStream:
	var row: Dictionary = EVENTS.get(event, {})
	if row.is_empty():
		return null
	var files: Array = row["files"]
	var file: String = files[_rng.randi_range(0, files.size() - 1)]
	return _stream_at(String(row.get("path", SFX_DIR + file + ".ogg")))

## The stream at `path`, loaded on first use (or collected from `warm`) and kept.
func _stream_at(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	if not ResourceLoader.exists(path):
		return null
	var stamp: int = FrameLog.now()
	var stream: AudioStream = null
	if _warming.has(path):
		# Still on its way from `warm`: wait for that load and close its request.
		_warming.remove_at(_warming.find(path))
		stream = ResourceLoader.load_threaded_get(path) as AudioStream
	else:
		stream = load(path) as AudioStream
	FrameLog.add("load " + path.get_file(), stamp)
	if stream != null:
		_streams[path] = stream
	return stream

## Paths `warm` asked the loader for and nobody has collected yet (PT13-1). Every
## `load_threaded_request` has to end in a `load_threaded_get`: the loader keeps a
## load token per request until then, and the ~20 tokens of the sound warm-up were
## the "ObjectDB instances were leaked at exit" warning.
var _warming: PackedStringArray = PackedStringArray()

## Starts loading every event's files in the background (PT6-3: during the lineup),
## so the first footstep of a match is not a load. Finished loads are collected
## each frame (`_collect_warm`); `_pick` waits for one still on its way.
func warm() -> void:
	for event: StringName in EVENTS:
		var row: Dictionary = EVENTS[event]
		for file: String in row["files"]:
			var path: String = String(row.get("path", SFX_DIR + file + ".ogg"))
			if _streams.has(path) or _warming.has(path) or not ResourceLoader.exists(path):
				continue
			if ResourceLoader.load_threaded_request(path) == OK:
				_warming.append(path)

## Takes every finished warm-up load into `_streams` and closes its request; with
## `wait`, also waits for the ones still loading (on the way out).
func _collect_warm(wait: bool) -> void:
	if _warming.is_empty():
		return
	var left: PackedStringArray = PackedStringArray()
	for path: String in _warming:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait:
			left.append(path)
			continue
		if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			continue  # no request of ours is open for it
		var stream: AudioStream = ResourceLoader.load_threaded_get(path) as AudioStream
		if stream != null:
			_streams[path] = stream
	_warming = left

func _exit_tree() -> void:
	_collect_warm(true)

func _bus_of(event: StringName) -> StringName:
	var row: Dictionary = EVENTS.get(event, {})
	return StringName(row.get("bus", DEFAULT_BUS))

## The voice class of `event` (EVENTS' `class`; `minor` if a row has none).
static func class_of(event: StringName) -> StringName:
	var row: Dictionary = EVENTS.get(event, {})
	return StringName(row.get("class", CLASS_MINOR))

## Which voice a new sound of class `klass` at final level `db` gets (PT15-1), as a
## pure rule over the voice records ({busy, klass, db, started}); the index, or -1
## to drop the sound. In order:
## 1. A step quieter than STEP_FLOOR_DB is dropped.
## 2. A step when STEP_VOICES_MAX step voices are busy is dropped.
## 3. A free voice is taken (the first), except that a step or minor sound may not
##    take one of the last RESERVED_VOICES free voices.
## 4. Else a key or fixed sound steals the oldest busy step, else the quietest busy
##    minor; a step or minor sound is dropped. Key and fixed voices are never stolen.
static func pick_voice(voices: Array[Dictionary], klass: StringName, db: float) -> int:
	var important: bool = klass == CLASS_KEY or klass == CLASS_FIXED
	if klass == CLASS_STEP:
		if db < STEP_FLOOR_DB:
			return -1
		var steps: int = 0
		for voice: Dictionary in voices:
			if bool(voice["busy"]) and voice["klass"] == CLASS_STEP:
				steps += 1
		if steps >= STEP_VOICES_MAX:
			return -1
	var first_free: int = -1
	var free_count: int = 0
	for i: int in voices.size():
		if not bool(voices[i]["busy"]):
			free_count += 1
			if first_free < 0:
				first_free = i
	if first_free >= 0 and (important or free_count > RESERVED_VOICES):
		return first_free
	if not important:
		return -1
	var oldest_step: int = -1
	var quietest_minor: int = -1
	for i: int in voices.size():
		var voice: Dictionary = voices[i]
		if not bool(voice["busy"]):
			continue
		if voice["klass"] == CLASS_STEP:
			if oldest_step < 0 or int(voice["started"]) < int(voices[oldest_step]["started"]):
				oldest_step = i
		elif voice["klass"] == CLASS_MINOR:
			if quietest_minor < 0 or float(voice["db"]) < float(voices[quietest_minor]["db"]):
				quietest_minor = i
	return oldest_step if oldest_step >= 0 else quietest_minor

## The pool voice for a sound of `event` at final level `db`, or -1 to drop it: reads
## which voices are still sounding, asks `pick_voice`, stops a stolen voice and
## records the new one.
func _take_voice(event: StringName, db: float) -> int:
	for i: int in _pool.size():
		_voices[i]["busy"] = _pool[i].playing
	var klass: StringName = class_of(event)
	var index: int = pick_voice(_voices, klass, db)
	if index < 0:
		return -1
	var player: AudioStreamPlayer = _pool[index]
	if player.playing:
		player.stop()
	_voice_serial += 1
	_voices[index] = {"busy": true, "klass": klass, "db": db, "started": _voice_serial}
	return index
