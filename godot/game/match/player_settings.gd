class_name PlayerSettings
extends RefCounted
## What this player chose on this machine: mouse sensitivity, volumes, keyboard keys.
##
## Saved in `user://settings.cfg` in its own sections ([controls], [audio], [keys], [player]);
## TeamTell keeps its section in the same file and this never touches it. Capture
## runs, the pilot and the net smoke neither read nor write it, so injected default
## keys keep working (the same rule as TeamTell).
##
## Presentation only. The simulation never sees any of it.

const PATH: String = "user://settings.cfg"

const SENSITIVITY_MIN: float = 0.25
const SENSITIVITY_MAX: float = 3.0

## Keyboard actions, in the order the settings screen lists them, and their labels.
## PT10-3: there is no separate "free" key any more; `seize` (E) seizes or frees by
## context. A saved file's old `[keys] free` entry is ignored on load and dropped on save.
##
## PT13-6: every key here is a PHYSICAL keycode, the key's position on a US layout
## (Godot names physical keys by the US letter in that place), read with
## `Input.is_physical_key_pressed`. On AZERTY the forward key is the one labelled Z,
## on QWERTZ the same keys as QWERTY: the hands stay where they are. Logical and
## physical codes share one Key enum, so a file saved by an older build loads to
## the same positions. Shown to the player through `key_label` (the letter printed
## on THEIR keyboard).
##
## PA-5: a binding is one int. A key is its physical keycode (positive); a MOUSE
## button is minus its button index (left -1, right -2, middle -3, side -8 / -9),
## so grab/drop and the second throw are rebindable like keys. A file saved before
## PA-5 has no negatives and no `grab` / `throw_alt`, and loads to the defaults.
const ACTIONS: Array[StringName] = [&"forward", &"back", &"left", &"right", &"jump", &"crouch",
	&"seize", &"grab", &"throw", &"throw_alt", &"map", &"emote"]
const ACTION_LABELS: Dictionary[StringName, String] = {
	&"forward": "Forward", &"back": "Back", &"left": "Left", &"right": "Right",
	&"jump": "Jump", &"crouch": "Crouch (hold)", &"seize": "Seize / free",
	&"grab": "Grab / drop", &"throw": "Throw", &"throw_alt": "Throw (second)",
	&"map": "Big map (hold)", &"emote": "Emote wheel (hold)",
}
## Throw (PT13-6) is on Q as well as the right mouse button: a Mac trackpad's
## two-finger click is a right click, and Q is the free key nearest WASD.
const DEFAULT_KEYS: Dictionary[StringName, int] = {
	&"forward": KEY_W, &"back": KEY_S, &"left": KEY_A, &"right": KEY_D,
	&"jump": KEY_SPACE, &"crouch": KEY_SHIFT, &"seize": KEY_E,
	&"grab": -MOUSE_BUTTON_LEFT, &"throw": KEY_Q, &"throw_alt": -MOUSE_BUTTON_RIGHT,
	&"map": KEY_TAB, &"emote": KEY_T,
}
## What `set_key` answers when a binding is refused for being reserved.
const RESERVED: StringName = &"reserved"
## Keys a player can never bind (the menus, Enter's rematch and the F-keys own them).
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F1, KEY_F2, KEY_F3,
	KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]
## Mouse buttons a player can never bind: the wheel (it clicks in steps, never held).
const RESERVED_MOUSE: Array[int] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
	MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]

## PA-5: the gamepad, a FIXED layout (not rebindable, REVIEW), Xbox names. Move on
## the left stick and look on the right; the button each action is read from, and
## what the Settings "Pad" column shows for it. Start opens the pause menu.
const PAD_BUTTONS: Dictionary[StringName, int] = {
	&"jump": JOY_BUTTON_A, &"seize": JOY_BUTTON_B, &"grab": JOY_BUTTON_X,
	&"throw": JOY_BUTTON_RIGHT_SHOULDER, &"crouch": JOY_BUTTON_LEFT_STICK, &"map": JOY_BUTTON_BACK,
}
const PAD_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
}
const STICK_SENSITIVITY_MIN: float = 0.5
const STICK_SENSITIVITY_MAX: float = 2.0
## Keys a saved file may still hold from older builds; dropped when it is saved.
const RETIRED_ACTIONS: Array[String] = ["free"]

## Multiplier on ChaseCamera.MOUSE_SENSITIVITY.
var sensitivity: float = 1.0
## PA-5: multiplier on ChaseCamera.STICK_SENSITIVITY (the right stick's turn rate).
var stick_sensitivity: float = 1.0
var master_volume: float = 1.0
var effects_volume: float = 1.0
var music_volume: float = 0.6
## Footsteps have their own bus and slider (PT2-3); 0 turns them off.
const FOOTSTEPS_DEFAULT: float = 0.4
var footsteps_volume: float = FOOTSTEPS_DEFAULT
## Settings "Background ambience" (PT15-11): wind, room tone and far-off sounds in a
## match, on the Effects volume. Saved as `[audio] ambience`; an older file without it
## reads as on.
var ambience: bool = true
var keys: Dictionary[StringName, int] = DEFAULT_KEYS.duplicate()
## The first-run guide has been finished (or skipped) on this machine.
var guide_done: bool = false
## Settings "Hints" (PT6-4): the step line at the top and the controls strip in every
## match. Off by default; kept for first-time players later.
var hints: bool = false
## This player has seen a round end at least once (PT6-4): the controls strip shows
## only before that, unless Hints is on.
var first_round_done: bool = false
## The name this player typed on the main menu (PT5-1), cleaned by
## `LobbyState.clean_player`; "" until they type one (shown as "Player").
var player_name: String = ""
## Settings "Crouch rule" (PT6-5): what this player's solo games and hosted games
## use (`GameModeDef.CrouchRule`). A guest plays the host's rule. Saved by name as
## `[match] crouch_rule`, one of CROUCH_RULE_NAMES; anything else reads as Sneak.
const CROUCH_RULE_NAMES: Array[String] = ["sneak", "low_catch"]
var crouch_rule: GameModeDef.CrouchRule = GameModeDef.CrouchRule.SNEAK
## Settings / lobby "Bots" (PT14-8): the difficulty of the bots in this player's
## solo and hosted games, an index in MatchLevel.BOT_DIFFICULTIES. A guest
## plays the host's. Saved by name as `[match] bot_difficulty`; anything else
## reads as Medium.
var bot_difficulty: int = MatchLevel.DEFAULT_BOT_DIFFICULTY
## The map (PT26-1) this player last picked for a solo or hosted game, an index in
## MatchLevel.MAPS. A guest plays the host's. Saved by id as `[match] map`; anything
## else reads as House. A saved map whose file is missing is kept but plays House
## (MatchLevel.playable_map).
var map_index: int = MatchLevel.DEFAULT_MAP
## Settings "Colours" (PA-1): this machine's family colours, standard (sage and
## terracotta) or colour-blind safe (blue and orange, ArtTheme.SAFE_*). Each
## player's own view, never sent. Saved by name as `[video] colours`; anything
## else reads as standard. The 2D marks switch at once, the 3D world (outfits,
## doors, roofs) from the next match. `--colour-palette=` wins (capture runs).
const PALETTE_NAMES: Array[String] = ["standard", "safe"]
var colour_palette: String = "standard"
## Settings "Colour-blind patterns" (PT19-7): off, both families' 2D marks (cash
## bar, receipt chips, lobby stripe, name box, map footprints) are plain colour;
## on, team_a's carry stripes and team_b's dots (ArtTheme.team_pattern). Each
## player's own view, never sent. Saved as `[video] colour_patterns`; it
## switches at once. `--colour-patterns=on|off` wins (capture runs).
var colour_patterns: bool = false

## Graphics presets (P7-2). `shadow_size` -1 = the theme's own size, 0 = sun shadow
## off; `scale` is the 3D render scale; `msaa` the seat viewports' 3D multisample
## count, 0 = off in every preset. PT8-1 measured 2x on the GT 730M: +2.2 to
## 2.8 ms seat GPU, kitchen 8.7 -> 11.5 ms against the 9 ms budget (D6), so it
## stays off; a faster PC may set 2 here. `--msaa=0|2|4` overrides it (debug).
## `normal_maps` (PT15-12): the furniture's normal maps, off on Low.
## `small_props` (PT18-9): the small decor (FurnitureDresser.SMALL_DECOR), off on
## Low; read when a match builds its house, so a change shows from the next match.
const QUALITY_NAMES: Array[String] = ["low", "medium", "high"]
const QUALITY: Dictionary = {
	"high": {"shadow_size": -1, "scale": 1.0, "msaa": 0, "normal_maps": true, "small_props": true},
	"medium": {"shadow_size": 1024, "scale": 1.0, "msaa": 0, "normal_maps": true, "small_props": true},
	"low": {"shadow_size": 0, "scale": 0.75, "msaa": 0, "normal_maps": false, "small_props": false,
		"prop_lod_scale": 0.4},
}

## Whether the house draws its small decor (PT18-9: not on Low).
func shows_small_props() -> bool:
	return bool(QUALITY[quality].get("small_props", true))

## The realistic furniture's LOD bias for this preset (PT18-9): `base` times the
## preset's `prop_lod_scale` (Low drops to coarser LODs sooner).
func prop_lod_bias(base: float) -> float:
	return base * float(QUALITY[quality].get("prop_lod_scale", 1.0))
const MSAA_MODES: Dictionary = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}

## The 3D multisample mode for the current preset (or `--msaa=`).
func msaa_mode() -> Viewport.MSAA:
	var count: int = int(QUALITY[quality].get("msaa", 0))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--msaa="):
			count = int(arg.substr(7))
	return MSAA_MODES.get(count, Viewport.MSAA_DISABLED)
const MAX_FPS_CHOICES: Array[int] = [0, 30, 60, 120]

var quality: String = "high"
## PT15-14: Settings "Lighting", Standard or Rich (WorldBackdrop.apply_lighting:
## darker seams and corners, patches under furniture, window light). Saved by name
## as `[video] lighting`; missing or anything else reads as LIGHTING_DEFAULT.
## `--lighting=standard|rich` wins (capture runs).
const LIGHTING_NAMES: Array[String] = ["standard", "rich"]
const LIGHTING_DEFAULT: String = "rich"
var lighting: String = LIGHTING_DEFAULT
var fullscreen: bool = false
var vsync: bool = true

## PT16-6: Settings "3D resolution", a multiplier on the 3D render scale (the 2D
## stays sharp), 50-100 % in 5 % steps; saved as `[video] render_resolution`.
const RENDER_RESOLUTION_MIN: float = 0.5
const RENDER_RESOLUTION_MAX: float = 1.0
const RENDER_RESOLUTION_STEP: float = 0.05
## The 3D render scale never goes below this, whatever the multipliers.
const RENDER_SCALE_FLOOR: float = 0.35
var render_resolution: float = 1.0
## PT16-6: Settings "Show FPS", a small counter in the top-right corner (FpsCounter);
## saved as `[video] show_fps`. Off = no node at all.
var show_fps: bool = false
## PT16-6: the Mac's OpenGL driver, used from the NEXT start (Godot picks the driver
## before any script runs). Saved as `[video] mac_renderer` and written into
## RENDERER_OVERRIDE (project.godot's `application/config/project_settings_override`)
## as `rendering/gl_compatibility/driver.macos`, so other platforms never read it.
const MAC_RENDERERS: Array[String] = ["opengl3", "opengl3_angle"]
const RENDERER_OVERRIDE: String = "user://renderer_override.cfg"
var mac_renderer: String = "opengl3"
## Whether the file read last had a graphics preset in it; without one, this is the
## first launch on this machine and the preset is picked from the graphics chip.
var quality_saved: bool = false
var max_fps: int = 0

static var _current: PlayerSettings = null

static func current() -> PlayerSettings:
	if _current == null:
		_current = PlayerSettings.new()
		_current._load()
	return _current

static func transient() -> bool:
	return _transient()

static func _transient() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture") or arg.begins_with("--pilot") or arg.begins_with("--net-smoke"):
			return true
	return false

func key_for(action: StringName) -> int:
	return keys.get(action, DEFAULT_KEYS[action])

## Binds `code` (a physical key, or minus a mouse button) to `action`, unless it
## is refused (PA-5): answers `&""` when bound, RESERVED for a reserved key or
## button, or the action that already holds the code (the old binding is kept;
## there is no swap, REVIEW).
func set_key(action: StringName, code: int) -> StringName:
	if not ACTIONS.has(action):
		return RESERVED
	var refused: StringName = clash_for(action, code)
	if refused != &"":
		return refused
	keys[action] = code
	save()
	return &""

## Why `code` cannot go to `action`: RESERVED, the action holding it, or `&""`.
func clash_for(action: StringName, code: int) -> StringName:
	if is_reserved(code):
		return RESERVED
	for other: StringName in ACTIONS:
		if other != action and key_for(other) == code:
			return other
	return &""

static func is_reserved(code: int) -> bool:
	if code == 0:
		return true
	if code < 0:
		return RESERVED_MOUSE.has(-code)
	return RESERVED_KEYS.has(code)

## The binding code of a mouse button.
static func mouse_code(button: MouseButton) -> int:
	return -int(button)

## What to call a binding on screen: a mouse button's name, else `key_label`.
static func binding_label(code: int) -> String:
	if code >= 0:
		return key_label(code)
	match -code:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
		MOUSE_BUTTON_XBUTTON1:
			return "Mouse 4"
		MOUSE_BUTTON_XBUTTON2:
			return "Mouse 5"
	return "Mouse %d" % -code

## What this player presses for `action`, as shown in help text.
func label_for(action: StringName) -> String:
	return binding_label(key_for(action))

## The pad button shown for `action` in the Settings "Pad" column: the stick for
## the four moves, "-" for the second throw (the pad has one).
static func pad_label(action: StringName) -> String:
	if [&"forward", &"back", &"left", &"right"].has(action):
		return "L stick"
	if PAD_BUTTONS.has(action):
		return PAD_NAMES.get(PAD_BUTTONS[action], "?")
	if action == &"emote":
		return "D-pad" # PT15-8: each direction fires one emote, no wheel
	return "-"

func set_stick_sensitivity(value: float) -> void:
	stick_sensitivity = clampf(value, STICK_SENSITIVITY_MIN, STICK_SENSITIVITY_MAX)
	save()

## The physical key an event came from (its position); an event with no physical
## code (some injected ones) falls back to its logical code.
static func physical_of(event: InputEventKey) -> int:
	return int(event.physical_keycode) if event.physical_keycode != KEY_NONE else int(event.keycode)

## What to call a physical key on screen: the label on THIS player's keyboard at
## that position (Z for the forward key on AZERTY), else its US name.
static func key_label(physical: int) -> String:
	var shown: Key = physical as Key
	if DisplayServer.get_name() != "headless":
		var label: Key = DisplayServer.keyboard_get_label_from_physical(physical as Key)
		if label != KEY_NONE:
			shown = label
	return OS.get_keycode_string(shown)

func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate()
	save()

## Stores the typed name, cleaned (PT5-1).
func set_player_name(text: String) -> void:
	var cleaned: String = LobbyState.clean_player(text)
	if cleaned == player_name:
		return
	player_name = cleaned
	save()

## The name this player is shown as: the typed one, or "Player".
func shown_name() -> String:
	return player_name if player_name != "" else LobbyState.DEFAULT_PLAYER

func set_ambience(on: bool) -> void:
	ambience = on
	save()

func set_hints(on: bool) -> void:
	hints = on
	save()

func set_crouch_rule(rule: GameModeDef.CrouchRule) -> void:
	crouch_rule = rule
	save()

func set_bot_difficulty(index: int) -> void:
	bot_difficulty = clampi(index, 0, MatchLevel.BOT_DIFFICULTIES.size() - 1)
	save()

func set_map(index: int) -> void:
	map_index = MatchLevel.playable_map(index)
	save()

## The saved name read back as a difficulty; an unknown or missing name is Medium.
static func bot_difficulty_named(text: String) -> int:
	var index: int = MatchLevel.bot_difficulty_named(text)
	return index if index >= 0 else MatchLevel.DEFAULT_BOT_DIFFICULTY

## PA-1: a palette name read back; an unknown or missing name is "standard".
static func palette_named(text: String) -> String:
	return text if PALETTE_NAMES.has(text) else PALETTE_NAMES[0]

func set_colour_palette(name: String) -> void:
	colour_palette = palette_named(name)
	apply_palette()
	save()

func set_colour_patterns(on: bool) -> void:
	colour_patterns = on
	apply_palette()
	save()

## Pushes the chosen palette to the art theme (`--colour-palette=` wins; an
## unattended run, like the team tell's, ignores the saved choice).
func apply_palette() -> void:
	var chosen: String = "standard" if TeamTell._transient() else colour_palette
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--colour-palette="):
			chosen = palette_named(arg.trim_prefix("--colour-palette="))
	ArtTheme.current().use_palette(chosen == "safe")
	# PT19-7: the patterns likewise (an unattended run: off unless the flag says).
	var patterns: bool = false if TeamTell._transient() else colour_patterns
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--colour-patterns="):
			patterns = arg.trim_prefix("--colour-patterns=") == "on"
	ArtTheme.use_patterns(patterns)

## The saved name read back as a rule; an unknown or missing name is Sneak.
static func crouch_rule_named(text: String) -> GameModeDef.CrouchRule:
	var index: int = CROUCH_RULE_NAMES.find(text)
	return index as GameModeDef.CrouchRule if index >= 0 else GameModeDef.CrouchRule.SNEAK

## Remembers that the player's first round ever has ended (saved once).
func mark_first_round_done() -> void:
	if first_round_done:
		return
	first_round_done = true
	save()

func set_sensitivity(value: float) -> void:
	sensitivity = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)
	save()

## Which bus a slider drives.
func set_volume(bus: StringName, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match bus:
		&"Master":
			master_volume = value
		&"SFX":
			effects_volume = value
		&"Music":
			music_volume = value
		&"Footsteps":
			footsteps_volume = value
	apply_audio()
	save()

func volume_of(bus: StringName) -> float:
	match bus:
		&"Master":
			return master_volume
		&"SFX":
			return effects_volume
		&"Footsteps":
			return footsteps_volume
	return music_volume

## The buses a volume slider drives.
const AUDIO_BUSES: Array[StringName] = [&"Master", &"SFX", &"Music", &"Footsteps"]

## Pushes the volumes to the audio buses (a missing bus is skipped; 0 mutes it).
func apply_audio() -> void:
	for bus: StringName in AUDIO_BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume_of(bus), 0.0001)))
			AudioServer.set_bus_mute(index, volume_of(bus) <= 0.0)

func set_quality(value: String) -> void:
	if QUALITY.has(value):
		quality = value
		apply_video()
		save()

func set_lighting(value: String) -> void:
	lighting = lighting_named(value)
	apply_video()
	save()

static func lighting_named(text: String) -> String:
	return text if LIGHTING_NAMES.has(text) else LIGHTING_DEFAULT

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_video()
	save()

func set_vsync(value: bool) -> void:
	vsync = value
	apply_video()
	save()

func set_max_fps(value: int) -> void:
	max_fps = value
	apply_video()
	save()

func set_render_resolution(value: float) -> void:
	render_resolution = clean_render_resolution(value)
	apply_render_scale()
	save()

func set_show_fps(value: bool) -> void:
	show_fps = value
	FpsCounter.sync()
	save()

## Saved now, used from the next start (the override file is written by save()).
func set_mac_renderer(value: String) -> void:
	mac_renderer = value if MAC_RENDERERS.has(value) else MAC_RENDERERS[0]
	save()

## 0.5..1.0 in 5 % steps; anything else (a hand-edited file) is pulled in.
static func clean_render_resolution(value: float) -> float:
	var stepped: float = snappedf(value, RENDER_RESOLUTION_STEP)
	return clampf(stepped, RENDER_RESOLUTION_MIN, RENDER_RESOLUTION_MAX)

## The seat views' 3D render scale: the preset's, times the window's fit, times
## the player's 3D resolution, never under RENDER_SCALE_FLOOR. No high-DPI factor:
## the seat views are laid out in the 2D layer's units, so on a Retina screen the
## 3D already renders at the screen's point count (2880x1800 at scale 2 -> 1440x900,
## measured PT16-6) while the 2D draws at full pixels.
static func render_scale_for(preset_scale: float, fit: float, resolution: float) -> float:
	return maxf(preset_scale * fit * resolution, RENDER_SCALE_FLOOR)

## PT16-6: the graphics preset for a machine's first launch, from the chip's name and
## vendor (RenderingServer.get_video_adapter_name / _vendor), first match wins:
## Apple -> medium; Intel (Iris, UHD, HD Graphics) -> low; a software renderer -> low;
## anything else (NVIDIA, AMD, unknown, empty) -> high, today's default.
const ADAPTER_PRESETS: Array[Array] = [
	["apple", "medium"],
	["intel", "low"], ["iris", "low"], ["uhd graphics", "low"], ["hd graphics", "low"],
	["llvmpipe", "low"], ["swiftshader", "low"], ["software", "low"],
]
static func preset_for_adapter(adapter: String, vendor: String) -> String:
	var both: String = (adapter + " " + vendor).to_lower()
	for row: Array in ADAPTER_PRESETS:
		if both.contains(String(row[0])):
			return String(row[1])
	return "high"

## `--quality=low|medium|high` wins over the saved value, also in capture runs.
func _quality_override() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality=") and QUALITY.has(arg.substr(10)):
			quality = arg.substr(10)
		if arg.begins_with("--lighting=") and LIGHTING_NAMES.has(arg.substr(11)):
			lighting = arg.substr(11)

## Sun shadow atlas size for the current preset (0 = off).
func shadow_size(theme_size: int) -> int:
	var size: int = int(QUALITY[quality]["shadow_size"])
	return theme_size if size < 0 else mini(size, theme_size)

## The size every screen and the HUD are laid out for (project.godot's viewport).
const DESIGN_SIZE: Vector2 = Vector2(1600.0, 900.0)

## The 2D fit of the current window (PT13-6, `ui_fit`); the 3D render scale is
## multiplied by it, so a fitted-down window renders no more pixels than it shows.
static var render_fit: float = 1.0

## The screen's own scale (2 on a Retina Mac, 1 on Windows), or `--ui-scale=N`
## (debug, the Retina stand-in); between 1 and 4.
static func ui_scale(args: PackedStringArray, screen_scale: float) -> float:
	var scale: float = screen_scale
	for arg: String in args:
		if arg.begins_with("--ui-scale="):
			scale = float(arg.substr(11))
	return clampf(scale, 1.0, 4.0)

## PT13-6: how much a window smaller than DESIGN_SIZE (in screen points: pixels /
## `screen_scale`) shrinks the 2D layer so every screen still fits it, as at
## 1600x900; 1 for any window that size or bigger (the layout then spreads out).
## 1366x768 -> 0.854, so 14 px notes show 12 px tall there.
static func ui_fit(window_pixels: Vector2, screen_scale: float) -> float:
	if window_pixels.x <= 0.0 or window_pixels.y <= 0.0:
		return 1.0
	var points: Vector2 = window_pixels / maxf(screen_scale, 1.0)
	return minf(1.0, minf(points.x / DESIGN_SIZE.x, points.y / DESIGN_SIZE.y))

## The seat views' 3D render scale (render_scale_for).
func apply_render_scale() -> void:
	var scale: float = render_scale_for(float(QUALITY[quality]["scale"]), render_fit, render_resolution)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"seat_viewport"):
			var viewport: Viewport = node as Viewport
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			viewport.scaling_3d_scale = scale
			viewport.msaa_3d = msaa_mode()

## Pushes quality, window mode, vsync and the frame cap to the engine. Window
## settings are left alone in capture / pilot / net-smoke runs.
func apply_video() -> void:
	WorldBackdrop.apply_quality(shadow_size(ArtTheme.current().sun_shadow_size))
	# PT15-12: Low draws the furniture without its normal maps.
	ArtTheme.current().set_normal_maps(bool(QUALITY[quality].get("normal_maps", true)))
	WorldBackdrop.apply_lighting(lighting == "rich")
	apply_render_scale()
	if _transient():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen \
		else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync \
		else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps

func _load() -> void:
	if _transient():
		_quality_override()
		return
	load_from(PATH)
	# PT16-6: first launch on this machine (no preset saved yet): pick it from the
	# graphics chip once and save it, so it is never picked again.
	if not quality_saved and DisplayServer.get_name() != "headless":
		quality = preset_for_adapter(RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor())
		save()
	_quality_override()

## Reads every saved value from `path`; a missing file leaves the defaults. Returns
## whether the file was read. Separate from `_load` so a test can use its own file.
func load_from(path: String) -> bool:
	var file: ConfigFile = ConfigFile.new()
	quality_saved = false
	if file.load(path) != OK:
		return false
	quality_saved = file.has_section_key("video", "quality")
	sensitivity = clampf(float(file.get_value("controls", "sensitivity", sensitivity)),
		SENSITIVITY_MIN, SENSITIVITY_MAX)
	stick_sensitivity = clampf(float(file.get_value("controls", "stick_sensitivity", stick_sensitivity)),
		STICK_SENSITIVITY_MIN, STICK_SENSITIVITY_MAX)
	master_volume = clampf(float(file.get_value("audio", "master", master_volume)), 0.0, 1.0)
	effects_volume = clampf(float(file.get_value("audio", "effects", effects_volume)), 0.0, 1.0)
	music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
	footsteps_volume = clampf(float(file.get_value("audio", "footsteps", footsteps_volume)), 0.0, 1.0)
	ambience = bool(file.get_value("audio", "ambience", ambience))
	guide_done = bool(file.get_value("firstrun", "guide_done", guide_done))
	hints = bool(file.get_value("firstrun", "hints", hints))
	first_round_done = bool(file.get_value("firstrun", "first_round_done", first_round_done))
	player_name = LobbyState.clean_player(str(file.get_value("player", "name", player_name)))
	crouch_rule = crouch_rule_named(str(file.get_value("match", "crouch_rule",
		CROUCH_RULE_NAMES[crouch_rule])))
	bot_difficulty = bot_difficulty_named(str(file.get_value("match", "bot_difficulty",
		MatchLevel.BOT_DIFFICULTIES[bot_difficulty])))
	map_index = MatchLevel.map_named(str(file.get_value("match", "map", MatchLevel.MAPS[map_index]["id"])))
	colour_palette = palette_named(str(file.get_value("video", "colours", colour_palette)))
	colour_patterns = bool(file.get_value("video", "colour_patterns", colour_patterns))
	var q: String = str(file.get_value("video", "quality", quality))
	quality = q if QUALITY.has(q) else "high"
	lighting = lighting_named(str(file.get_value("video", "lighting", lighting)))
	fullscreen = bool(file.get_value("video", "fullscreen", fullscreen))
	vsync = bool(file.get_value("video", "vsync", vsync))
	max_fps = int(file.get_value("video", "max_fps", max_fps))
	render_resolution = clean_render_resolution(float(file.get_value("video", "render_resolution",
		render_resolution)))
	show_fps = bool(file.get_value("video", "show_fps", show_fps))
	var driver: String = str(file.get_value("video", "mac_renderer", mac_renderer))
	mac_renderer = driver if MAC_RENDERERS.has(driver) else MAC_RENDERERS[0]
	for action: StringName in ACTIONS:
		keys[action] = int(file.get_value("keys", String(action), keys[action]))
	return true

func save() -> void:
	if _transient():
		return
	save_to(PATH)
	write_renderer_override(RENDERER_OVERRIDE)

## PT16-6: the Mac driver for the next start, in the file project.godot points
## `application/config/project_settings_override` at. Only the `.macos` key, so no
## other platform's driver changes; nothing is written while it is the default and
## no file exists yet.
func write_renderer_override(path: String) -> void:
	if mac_renderer == MAC_RENDERERS[0] and not FileAccess.file_exists(path):
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("rendering", "gl_compatibility/driver.macos", mac_renderer)
	file.save(path)

## The driver running now, as the Settings row names it ("OpenGL" / "ANGLE").
static func renderer_label(driver: String) -> String:
	return "ANGLE" if driver == "opengl3_angle" else "OpenGL"

## Writes every value to `path`, keeping the file's other sections (TeamTell's).
func save_to(path: String) -> void:
	var file: ConfigFile = ConfigFile.new()
	file.load(path)  # keep other sections; a missing file is fine
	file.set_value("controls", "sensitivity", sensitivity)
	file.set_value("controls", "stick_sensitivity", stick_sensitivity)
	file.set_value("audio", "master", master_volume)
	file.set_value("audio", "effects", effects_volume)
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "footsteps", footsteps_volume)
	file.set_value("audio", "ambience", ambience)
	file.set_value("firstrun", "guide_done", guide_done)
	file.set_value("firstrun", "hints", hints)
	file.set_value("firstrun", "first_round_done", first_round_done)
	file.set_value("player", "name", player_name)
	file.set_value("match", "crouch_rule", CROUCH_RULE_NAMES[crouch_rule])
	file.set_value("match", "bot_difficulty", MatchLevel.BOT_DIFFICULTIES[bot_difficulty])
	file.set_value("match", "map", MatchLevel.MAPS[map_index]["id"])
	file.set_value("video", "colours", colour_palette)
	file.set_value("video", "colour_patterns", colour_patterns)
	file.set_value("video", "quality", quality)
	file.set_value("video", "lighting", lighting)
	file.set_value("video", "fullscreen", fullscreen)
	file.set_value("video", "vsync", vsync)
	file.set_value("video", "max_fps", max_fps)
	file.set_value("video", "render_resolution", render_resolution)
	file.set_value("video", "show_fps", show_fps)
	file.set_value("video", "mac_renderer", mac_renderer)
	for action: StringName in ACTIONS:
		file.set_value("keys", String(action), keys[action])
	for retired: String in RETIRED_ACTIONS:
		if file.has_section_key("keys", retired):
			file.erase_section_key("keys", retired)
	file.save(path)
