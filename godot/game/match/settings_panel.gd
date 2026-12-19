class_name SettingsPanel
extends VBoxContainer
## Mouse sensitivity, the four volumes (master, music, effects, footsteps), picture,
## the team tell options (PT4-7, from the menu), the error log's two buttons (PA-2),
## and the keyboard keys. Shared by the
## main menu and the pause panel. Every change is saved at once (PlayerSettings).
##
## A key is rebound by clicking it and pressing the new key or clicking a mouse
## button (PA-5; not the wheel); Esc cancels. A key another action holds, or a
## reserved one (Esc, Enter, F1-F12), is refused: the old binding stays and the
## row says why for 2 s. The gamepad is fixed and shown read-only in a "Pad" column.
##
## Look (PT2-6): the shared UiTheme; sound and picture on the left, keys on the
## right, so the whole panel fits a 900-high window on one cream card.

signal closed

const COLUMN_WIDTH: float = 400.0
const PAD_COLUMN_WIDTH: float = 64.0
## How long a refused rebind's reason stays on its row.
const REFUSED_SECONDS: float = 2.0

var _rebinding: StringName = &""
var _key_buttons: Dictionary[StringName, Button] = {}
var _key_names: Dictionary[StringName, Label] = {}
var _row_titles: Dictionary[StringName, String] = {}
## The key rows, in order: the four moves share one row (as W A S D sit).
const KEY_ROWS: Array[Array] = [[&"forward", &"left", &"back", &"right"], [&"jump"], [&"crouch"],
	[&"seize"], [&"grab"], [&"throw"], [&"throw_alt"], [&"map"]]
const MOVE_TITLE: String = "Move"
## Which refusal each row shows (counts up, so an older timer cannot clear a newer one).
var _refusals: Dictionary[StringName, int] = {}
var _tell_boxes: Dictionary[StringName, CheckBox] = {}

func _init() -> void:
	var settings: PlayerSettings = PlayerSettings.current()

	var title: Label = Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = UiTheme.TITLE
	add_child(title)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	add_child(columns)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	columns.add_child(left)
	var right: VBoxContainer = VBoxContainer.new()
	right.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	columns.add_child(right)

	left.add_child(_heading("Sound and mouse"))
	_slider(left, "Mouse sensitivity", settings.sensitivity, PlayerSettings.SENSITIVITY_MIN,
		PlayerSettings.SENSITIVITY_MAX, func(v: float) -> void: PlayerSettings.current().set_sensitivity(v))
	_slider(left, Words.say(&"stick_sensitivity", "Stick sensitivity"), settings.stick_sensitivity,
		PlayerSettings.STICK_SENSITIVITY_MIN, PlayerSettings.STICK_SENSITIVITY_MAX,
		func(v: float) -> void: PlayerSettings.current().set_stick_sensitivity(v))
	_slider(left, "Master", settings.master_volume, 0.0, 1.0,
		func(v: float) -> void: PlayerSettings.current().set_volume(&"Master", v))
	_slider(left, "Music", settings.music_volume, 0.0, 1.0,
		func(v: float) -> void: PlayerSettings.current().set_volume(&"Music", v))
	_slider(left, "Effects", settings.effects_volume, 0.0, 1.0,
		func(v: float) -> void: PlayerSettings.current().set_volume(&"SFX", v))
	_slider(left, "Footsteps (0 = off)", settings.footsteps_volume, 0.0, 1.0,
		func(v: float) -> void: PlayerSettings.current().set_volume(&"Footsteps", v))
	# PT15-11: the match background (on the Effects volume).
	var ambience_box: CheckBox = CheckBox.new()
	ambience_box.button_pressed = settings.ambience
	ambience_box.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_ambience(on))
	_row(left, Words.say(&"settings_ambience", "Background ambience"), ambience_box)

	left.add_child(_heading("Picture"))
	var quality_box: OptionButton = OptionButton.new()
	for q: String in PlayerSettings.QUALITY_NAMES:
		quality_box.add_item(q.capitalize())
	quality_box.select(PlayerSettings.QUALITY_NAMES.find(settings.quality))
	quality_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_quality(PlayerSettings.QUALITY_NAMES[i]))
	_row(left, "Graphics quality", quality_box)
	# PT16-6: a multiplier on the 3D render scale (the 2D stays sharp), for slow
	# graphics chips such as a Mac's integrated graphics.
	var resolution_title: String = Words.say(&"settings_resolution", "3D resolution")
	var resolution_row: HBoxContainer = HBoxContainer.new()
	var resolution_label: Label = Label.new()
	resolution_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resolution_label.text = "%s %d %%" % [resolution_title, roundi(settings.render_resolution * 100.0)]
	resolution_row.add_child(resolution_label)
	var resolution: HSlider = HSlider.new()
	resolution.min_value = PlayerSettings.RENDER_RESOLUTION_MIN
	resolution.max_value = PlayerSettings.RENDER_RESOLUTION_MAX
	resolution.step = PlayerSettings.RENDER_RESOLUTION_STEP
	resolution.value = settings.render_resolution
	resolution.custom_minimum_size = Vector2(200.0, 30.0)
	resolution.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resolution.value_changed.connect(func(v: float) -> void:
		PlayerSettings.current().set_render_resolution(v)
		resolution_label.text = "%s %d %%" % [resolution_title, roundi(v * 100.0)])
	resolution_row.add_child(resolution)
	left.add_child(resolution_row)
	var fps_box: OptionButton = OptionButton.new()
	for f: int in PlayerSettings.MAX_FPS_CHOICES:
		fps_box.add_item("Off" if f == 0 else str(f))
	fps_box.select(maxi(PlayerSettings.MAX_FPS_CHOICES.find(settings.max_fps), 0))
	fps_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_max_fps(PlayerSettings.MAX_FPS_CHOICES[i]))
	_row(left, "Max FPS", fps_box)
	# PT16-6: the frames-per-second counter in the top-right corner (FpsCounter).
	var fps_check: CheckBox = CheckBox.new()
	fps_check.button_pressed = settings.show_fps
	fps_check.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_show_fps(on))
	_row(left, Words.say(&"settings_show_fps", "Show FPS"), fps_check)
	var full: CheckBox = CheckBox.new()
	full.button_pressed = settings.fullscreen
	full.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_fullscreen(on))
	var sync: CheckBox = CheckBox.new()
	sync.button_pressed = settings.vsync
	sync.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_vsync(on))
	# PT15-11: two to a row, so the column keeps room for Background ambience at 900 px.
	_pair_row(left, "Fullscreen", full, "VSync", sync)
	# PA-1: this machine's family colours (never sent to other players).
	var palette_box: OptionButton = OptionButton.new()
	palette_box.add_item("Standard")
	palette_box.add_item("Colour-blind safe")
	palette_box.select(maxi(PlayerSettings.PALETTE_NAMES.find(settings.colour_palette), 0))
	palette_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_colour_palette(PlayerSettings.PALETTE_NAMES[i]))
	_row(left, "Colours", palette_box)
	var palette_note: Label = Label.new()
	palette_note.text = "Blue and orange. Screens change now, outfits and houses next match."
	palette_note.theme_type_variation = UiTheme.NOTE
	palette_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	palette_note.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	left.add_child(palette_note)
	# PT19-7: stripes on one family's 2D marks and dots on the other's (cash bar,
	# receipt, lobby, map); off by default, both plain. This machine only. Under
	# the palette's note, which belongs to the palette choice.
	var patterns_check: CheckBox = CheckBox.new()
	patterns_check.button_pressed = settings.colour_patterns
	patterns_check.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_colour_patterns(on))
	_row(left, Words.say(&"settings_colour_patterns", "Colour-blind patterns"), patterns_check)

	# PT4-7: the D3 team tell (an experiment; TeamTell, P2-4), moved here from the
	# main menu. Any combination; saved on this machine, and F5-F8 flip the same
	# four in a match (refresh() re-reads them).
	left.add_child(_heading("Team tell (experiment)"))
	var tell_note: Label = Label.new()
	tell_note.text = "All off = each family in its own colours."
	tell_note.theme_type_variation = UiTheme.NOTE
	left.add_child(tell_note)
	# PT15-2: Kid Swap changes who each seat is, so a match uses the host's; the
	# box here only changes this machine's saved choice.
	var swap_note: Label = Label.new()
	swap_note.text = Words.say(&"kid_swap_note", "Kid swap: the host's choice in multiplayer.")
	swap_note.theme_type_variation = UiTheme.NOTE
	left.add_child(swap_note)
	var tell_grid: GridContainer = GridContainer.new()
	tell_grid.columns = 2
	tell_grid.add_theme_constant_override("h_separation", 12)
	left.add_child(tell_grid)
	var tell: TeamTell = TeamTell.current()
	for option: StringName in TeamTell.OPTIONS:
		var box: CheckBox = CheckBox.new()
		box.text = TeamTell.label(option).capitalize()
		box.button_pressed = tell.is_on(option)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.toggled.connect(func(on: bool) -> void: TeamTell.current().set_option(option, on))
		tell_grid.add_child(box)
		_tell_boxes[option] = box

	right.add_child(_heading("Keys"))
	var keys_label: Label = Label.new()
	keys_label.text = Words.say(&"key_note", "Click, then press a key or mouse button. Esc cancels.")
	keys_label.theme_type_variation = UiTheme.NOTE
	keys_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys_label.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	right.add_child(keys_label)
	# PA-5: one row per action, the four moves on one "Move" row (forward, left,
	# back, right, as the keys sit), each with the pad's fixed button, read-only.
	for group: Array in KEY_ROWS:
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = Label.new()
		var row_title: String = MOVE_TITLE if group.size() > 1 else PlayerSettings.ACTION_LABELS[group[0]]
		name_label.text = row_title
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.custom_minimum_size = Vector2(60.0, 0.0)
		row.add_child(name_label)
		for action: StringName in group:
			var button: Button = Button.new()
			button.theme_type_variation = UiTheme.SMALL_BUTTON
			button.custom_minimum_size = Vector2(150.0 if group.size() == 1 else 34.0, 0.0)
			button.pressed.connect(func() -> void: _begin_rebind(action))
			row.add_child(button)
			_key_buttons[action] = button
			_key_names[action] = name_label
			_row_titles[action] = row_title
		var pad: Label = Label.new()
		pad.text = PlayerSettings.pad_label(group[0])
		pad.theme_type_variation = UiTheme.NOTE
		pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pad.custom_minimum_size = Vector2(PAD_COLUMN_WIDTH, 0.0)
		row.add_child(pad)
		right.add_child(row)
	_refresh_keys()

	var reset: Button = Button.new()
	reset.text = "Reset keys to defaults"
	reset.theme_type_variation = UiTheme.SMALL_BUTTON
	reset.pressed.connect(func() -> void:
		_rebinding = &""
		PlayerSettings.current().reset_keys()
		_refresh_keys())
	right.add_child(reset)

	# PT6-4: the step line and the controls strip in every match (off by default;
	# the strip still shows in a player's first round ever).
	right.add_child(_heading("Help"))
	var hints_box: CheckBox = CheckBox.new()
	hints_box.button_pressed = settings.hints
	hints_box.toggled.connect(func(on: bool) -> void: PlayerSettings.current().set_hints(on))
	_row(right, "Hints", hints_box)
	# PA-2: the error log (Godot's own file log), for a player to send when
	# something goes wrong. Under Help since PT19-7 (the left column gained the
	# Colour-blind patterns row and pushed Back off at 900 px).
	right.add_child(_log_row())

	# PT6-5: what crouching does, for solo and hosted games (a guest plays the
	# host's). Applies from the next match.
	right.add_child(_heading("Match"))
	var crouch_box: OptionButton = OptionButton.new()
	crouch_box.add_item("Sneak")
	crouch_box.add_item("Low catch")
	crouch_box.select(int(settings.crouch_rule))
	crouch_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_crouch_rule(i as GameModeDef.CrouchRule))
	_row(right, "Crouch rule", crouch_box)
	var crouch_note: Label = Label.new()
	# PT7-2: the same lines as the pause Rules page and the HUD's rule (words.cfg).
	crouch_note.text = Words.crouch_rule_line(GameModeDef.CrouchRule.SNEAK) + "\n" \
		+ Words.crouch_rule_line(GameModeDef.CrouchRule.LOW_CATCH)
	crouch_note.theme_type_variation = UiTheme.NOTE
	crouch_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	crouch_note.custom_minimum_size = Vector2(320.0, 0.0)
	right.add_child(crouch_note)
	# PT14-8: how the bots think in solo and hosted games (a guest plays the
	# host's); also on the lobby. Applies from the next match.
	var bots_box: OptionButton = OptionButton.new()
	for label: String in Words.bot_difficulty_names():
		bots_box.add_item(label)
	bots_box.select(settings.bot_difficulty)
	bots_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_bot_difficulty(i))
	_row(right, "Bots", bots_box)

	# PT15-14: Standard or Rich lighting (darker corners, patches under furniture,
	# window light), applied at once. In this column and with no heading of its own:
	# the Picture block is full at 900 px, and a heading here pushed Back off with the
	# Mac renderer row shown.
	var lighting_box: OptionButton = OptionButton.new()
	for choice: String in PlayerSettings.LIGHTING_NAMES:
		lighting_box.add_item(Words.say(StringName("settings_lighting_" + choice), choice.capitalize()))
	lighting_box.select(maxi(PlayerSettings.LIGHTING_NAMES.find(settings.lighting), 0))
	lighting_box.item_selected.connect(func(i: int) -> void:
		PlayerSettings.current().set_lighting(PlayerSettings.LIGHTING_NAMES[i]))
	_row(right, Words.say(&"settings_lighting", "Lighting"), lighting_box)

	# PT16-6: on a Mac, the OpenGL driver for the next start; the one running now
	# is marked "(running)".
	if OS.get_name() == "macOS" or OS.get_cmdline_user_args().has("--show-mac-settings"):
		var running_now: String = RenderingServer.get_current_rendering_driver_name()
		var driver_box: OptionButton = OptionButton.new()
		for driver: String in PlayerSettings.MAC_RENDERERS:
			var item: String = PlayerSettings.renderer_label(driver)
			if driver == running_now:
				item += " " + Words.say(&"settings_renderer_running", "(running)")
			driver_box.add_item(item)
		driver_box.select(maxi(PlayerSettings.MAC_RENDERERS.find(settings.mac_renderer), 0))
		driver_box.item_selected.connect(func(i: int) -> void:
			PlayerSettings.current().set_mac_renderer(PlayerSettings.MAC_RENDERERS[i]))
		driver_box.custom_minimum_size = Vector2(190.0, 0.0)
		_row(right, Words.say(&"settings_renderer", "Renderer (next start)"), driver_box)

	add_child(HSeparator.new())
	var back: Button = Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0.0, 46.0)
	back.pressed.connect(func() -> void:
		_rebinding = &""
		_refresh_keys()
		closed.emit())
	add_child(back)
	UiTheme.animate_buttons(self)

static func _heading(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text.to_upper()
	label.theme_type_variation = UiTheme.HEADING
	return label

func _row(parent: Container, text: String, control: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 40.0 if control is CheckBox else 150.0)
	row.add_child(control)
	parent.add_child(row)

## Two checkboxes on one row, each half like a `_row`: "Fullscreen [x]   VSync [x]".
func _pair_row(parent: Container, text_a: String, box_a: CheckBox, text_b: String,
		box_b: CheckBox) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for pair: Array in [[text_a, box_a], [text_b, box_b]]:
		var label: Label = Label.new()
		label.text = String(pair[0])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var box: CheckBox = pair[1]
		box.custom_minimum_size.x = maxf(box.custom_minimum_size.x, 40.0)
		row.add_child(box)
	parent.add_child(row)

## "Error log  [Open log folder] [Copy log]"; the copy button says "Copied" (or
## "No log yet") for 2 s.
func _log_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = Words.say(&"log_row", "Error log")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var open: Button = Button.new()
	open.text = Words.say(&"log_open", "Open log folder")
	open.theme_type_variation = UiTheme.SMALL_BUTTON
	open.pressed.connect(func() -> void: ErrorLog.open_folder())
	row.add_child(open)
	var copy: Button = Button.new()
	var copy_text: String = Words.say(&"log_copy", "Copy log")
	copy.text = copy_text
	copy.theme_type_variation = UiTheme.SMALL_BUTTON
	copy.pressed.connect(func() -> void:
		var copied: int = ErrorLog.copy_to_clipboard()
		copy.text = Words.say(&"log_copied", "Copied") if copied > 0 else Words.say(&"log_none", "No log yet")
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(copy):
				copy.text = copy_text))
	row.add_child(copy)
	return row

func _slider(parent: Container, text: String, value: float, low: float, high: float, on_change: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(200.0, 30.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v: float) -> void: on_change.call(v))
	row.add_child(slider)
	parent.add_child(row)

func _begin_rebind(action: StringName) -> void:
	_rebinding = action
	_refresh_keys()

func _refresh_keys() -> void:
	var settings: PlayerSettings = PlayerSettings.current()
	for action: StringName in _key_buttons:
		var waiting: String = "press a key..." if _key_buttons[action].custom_minimum_size.x > 100.0 else "?"
		_key_buttons[action].text = waiting if action == _rebinding else settings.label_for(action)

## The words on a row whose rebind was refused (`refused`: what `set_key` said).
static func refusal_text(refused: StringName) -> String:
	if refused == PlayerSettings.RESERVED:
		return Words.say(&"key_reserved", "That key is reserved")
	return Words.fill(&"key_taken", "Already used by %s",
		[PlayerSettings.ACTION_LABELS.get(refused, String(refused))])

## Shows why `action`'s rebind was refused on its row for REFUSED_SECONDS.
func _show_refusal(action: StringName, refused: StringName) -> void:
	var label: Label = _key_names.get(action)
	if label == null:
		return
	var serial: int = int(_refusals.get(action, 0)) + 1
	_refusals[action] = serial
	label.text = refusal_text(refused)
	label.theme_type_variation = UiTheme.NOTE
	if not is_inside_tree():
		return
	get_tree().create_timer(REFUSED_SECONDS).timeout.connect(func() -> void:
		if is_instance_valid(label) and int(_refusals.get(action, 0)) == serial:
			label.text = _row_titles.get(action, PlayerSettings.ACTION_LABELS[action])
			label.theme_type_variation = &"")

## Runs before the game's own key handling, so a key pressed (or a mouse button
## clicked) to rebind is not also read as a game key.
func _input(event: InputEvent) -> void:
	if _rebinding == &"" or not is_visible_in_tree():
		return
	var code: int = 0
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if (key != null and key.pressed and not key.is_echo()) or (pad != null and pad.pressed):
		# Esc, or any pad button (the pad is fixed), cancels.
		if pad != null or key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_rebinding = &""
			_refresh_keys()
			return
		# PT13-6: the key's POSITION is stored, so a layout change moves nothing.
		code = PlayerSettings.physical_of(key)
	elif click != null and click.pressed:
		# PA-5: a mouse button binds too; the wheel is skipped (still waiting).
		if PlayerSettings.RESERVED_MOUSE.has(int(click.button_index)):
			return
		code = PlayerSettings.mouse_code(click.button_index)
	else:
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _rebinding
	_rebinding = &""
	var refused: StringName = PlayerSettings.current().set_key(action, code)
	_refresh_keys()
	if refused != &"":
		_show_refusal(action, refused)

func is_rebinding() -> bool:
	return _rebinding != &""

## Re-reads the saved values (the panel is built once and shown many times).
func refresh() -> void:
	_rebinding = &""
	_refresh_keys()
	# F5-F8 in a match may have changed the team tell since the panel was built.
	for option: StringName in _tell_boxes:
		_tell_boxes[option].set_pressed_no_signal(TeamTell.current().is_on(option))
