class_name MainMenu
extends CanvasLayer
## The first screen: play alone, host a game, or join one.
##
## Before this existed the networking was complete and unusable. Hosting meant
## starting the game from a command prompt with `-- --host --advertise=<ip>`,
## and joining meant typing a code into a command line - fine for a developer,
## a wall for anybody being invited to play. Everything behind these buttons
## already worked; this is the door to it.
##
## Presentation only. It decides nothing about a match and holds no state the
## game needs: it reports what was chosen and the game starts it, exactly as the
## command-line flags still do for the tools and the frame capture.
##
## Look (PT2-6): the shared UiTheme; a tilted sign-like title on the left over the
## two houses (GreyBoxMain orbits a camera round the lot behind this layer), the
## choices on one cream card on the right.

## `member`: the "Play as" choice, a slot of the family or Lobby.RANDOM (PT4-3).
signal solo_chosen(team_size: int, member: int)
signal host_chosen(address: String, team_size: int)
signal join_chosen(code: String)
signal host_steam_chosen(team_size: int)

const PANEL_WIDTH: float = 480.0
const CREDITS_PATH: String = "res://content/credits.md"
const TITLE_SIZE: int = 132
const TITLE_TILT_DEG: float = -3.0
const TITLE_SHADOW: int = 9

var _address: LineEdit = null
## Bodies a side for a solo or hosted match. A guest does not choose: it plays
## at the host's size.
var _team_size: OptionButton = null
## "Play as" for a solo game (PT4-3).
var _member: OptionButton = null
var _code: LineEdit = null
var _note: Label = null
var _error: Label = null
var _root: Control = null
var _column: PanelContainer = null
var _settings: SettingsPanel = null
var _settings_card: PanelContainer = null
var _howto: PanelContainer = null
var _credits: PanelContainer = null

func _ready() -> void:
	layer = 10
	_build()

## Shows the menu, optionally with the reason the last attempt failed.
func open(problem: String = "") -> void:
	var was_open: bool = visible
	visible = true
	_show(_column)
	_error.text = problem
	_error.visible = problem != ""
	if not was_open:
		UiTheme.open_layer(self, _root)

func close() -> void:
	visible = false

## For a capture (`--capture-screen=settings`): the settings card, as the button opens it.
func show_settings() -> void:
	_settings.refresh()
	_show(_settings_card)

## One card on the right at a time: the main choices, settings, how to play, credits.
func _show(card: Control) -> void:
	for each: Control in [_column, _settings_card, _howto, _credits]:
		if each != null:
			each.visible = each == card
	if card != null and visible:
		UiTheme.fade_in(card)

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.current()
	add_child(_root)

	# PT4-7: no wash; the houses behind the menu are the picture, and the card
	# carries its own readable panel.

	var margins: MarginContainer = MarginContainer.new()
	margins.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 56)
	_root.add_child(margins)
	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 40)
	margins.add_child(split)

	split.add_child(_build_title())

	var right: CenterContainer = CenterContainer.new()
	split.add_child(right)
	var stack: VBoxContainer = VBoxContainer.new()
	right.add_child(stack)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_column = UiTheme.card(column)
	stack.add_child(_column)

	_settings = SettingsPanel.new()
	_settings.closed.connect(func() -> void: _show(_column))
	_settings_card = UiTheme.card(_settings)
	_settings_card.visible = false
	stack.add_child(_settings_card)
	_howto = UiTheme.card(_build_howto())
	_howto.visible = false
	stack.add_child(_howto)
	_credits = UiTheme.card(_build_credits())
	_credits.visible = false
	stack.add_child(_credits)

	_error = Label.new()
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.add_theme_color_override("font_color", UiTheme.ERROR)
	_error.visible = false
	column.add_child(_error)

	# PT5-1: the player's own name, typed once and saved with the settings; used
	# for Play solo, Host and Join. Empty = "Player".
	var name_row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = "Your name"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	var name_field: LineEdit = LineEdit.new()
	name_field.max_length = LobbyState.MAX_TYPED_PLAYER
	name_field.placeholder_text = LobbyState.DEFAULT_PLAYER
	name_field.custom_minimum_size = Vector2(220.0, 0.0)
	name_field.text = PlayerSettings.current().player_name
	name_field.text_changed.connect(func(text: String) -> void:
		var typing: String = player_typing_filter(text)
		if typing != text:
			var caret: int = name_field.caret_column - (text.length() - typing.length())
			name_field.text = typing
			name_field.caret_column = clampi(caret, 0, typing.length())
		PlayerSettings.current().set_player_name(typing))
	name_field.focus_exited.connect(func() -> void:
		name_field.text = PlayerSettings.current().player_name)
	name_field.text_submitted.connect(func(_text: String) -> void: name_field.release_focus())
	name_row.add_child(name_field)
	column.add_child(name_row)

	column.add_child(_heading("Play"))
	# One choice for both solo and hosting, above both: the size is the match,
	# not the way you reach it. Empty seats are filled with bots.
	var size_row: HBoxContainer = HBoxContainer.new()
	var size_label: Label = Label.new()
	size_label.text = "Team size"
	size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(size_label)
	_team_size = OptionButton.new()
	_team_size.custom_minimum_size = Vector2(150.0, 0.0)
	for size: int in GreyBoxLevel.TEAM_SIZES:
		_team_size.add_item(_size_name(size), size)
	_team_size.select(GreyBoxLevel.TEAM_SIZES.find(GreyBoxLevel.DEFAULT_TEAM_SIZE))
	size_row.add_child(_team_size)
	column.add_child(size_row)

	# PT4-3: which family member a solo player plays. Random by default; only
	# the members that exist at the chosen size, so rebuilt when it changes.
	var member_row: HBoxContainer = HBoxContainer.new()
	var member_label: Label = Label.new()
	member_label.text = "Play as"
	member_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_row.add_child(member_label)
	_member = OptionButton.new()
	_member.custom_minimum_size = Vector2(150.0, 0.0)
	member_row.add_child(_member)
	column.add_child(member_row)
	_fill_members()
	_team_size.item_selected.connect(func(_index: int) -> void: _fill_members())

	# Solo (PT3-3): both families' names, typed here because a solo game has no
	# lobby. Empty = the default from content/family_names.cfg. Not saved.
	column.add_child(_note_label("Family names for a solo game (empty = the default)"))
	for team_id: StringName in LobbyState.TEAMS:
		var name_box: FamilyNameBox = FamilyNameBox.make(team_id)
		name_box.edited.connect(func(team: StringName, text: String) -> void:
			FamilyNames.set_typed(team, text))
		name_box.cleared.connect(func(team: StringName) -> void: FamilyNames.set_typed(team, ""))
		column.add_child(name_box)

	# PT4-7: the D3 team tell checkboxes moved to Settings.

	var solo: Button = _button("Play solo  (against bots)")
	solo.pressed.connect(func() -> void: solo_chosen.emit(_chosen_size(), _chosen_member()))
	column.add_child(solo)

	column.add_child(HSeparator.new())

	# Hosting: the address is pre-filled with the best guess, because the join
	# code CONTAINS it and a wrong one produces a code nobody can reach - the
	# most common way a first networked session fails.
	# PT4-7: Host alone by default; the address and its note sit behind a small
	# "Advanced" toggle, collapsed on every launch (not saved). Host with it
	# closed uses the same pre-filled address as before.
	var found: Dictionary = NetworkAddress.best()
	column.add_child(_heading("Host a game"))
	var host_row: HBoxContainer = HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	var host: Button = _button("Host")
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.pressed.connect(func() -> void:
		host_chosen.emit(_address.text.strip_edges(), _chosen_size()))
	host_row.add_child(host)
	var advanced: Button = Button.new()
	advanced.text = "Advanced"
	advanced.toggle_mode = true
	advanced.theme_type_variation = UiTheme.SMALL_BUTTON
	advanced.custom_minimum_size = Vector2(120.0, 0.0)
	host_row.add_child(advanced)
	column.add_child(host_row)
	var advanced_box: VBoxContainer = VBoxContainer.new()
	advanced_box.visible = false
	_address = LineEdit.new()
	_address.text = found["address"]
	_address.placeholder_text = "this computer's address"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advanced_box.add_child(_address)
	_note = _note_label(found["note"])
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advanced_box.add_child(_note)
	column.add_child(advanced_box)
	advanced.toggled.connect(func(on: bool) -> void: advanced_box.visible = on)
	# Only when the Steam add-on is present; otherwise the menu is unchanged.
	if SteamTransport.available():
		var host_steam: Button = _button("Host on Steam  (invite friends)")
		host_steam.pressed.connect(func() -> void: host_steam_chosen.emit(_chosen_size()))
		column.add_child(host_steam)

	column.add_child(HSeparator.new())

	column.add_child(_heading("Join a game"))
	var join_row: HBoxContainer = HBoxContainer.new()
	_code = LineEdit.new()
	_code.placeholder_text = "code from the host, e.g. 05ZG-0001-W5FG"
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.text_submitted.connect(func(_text: String) -> void: _join())
	join_row.add_child(_code)
	var join: Button = _button("Join")
	join.custom_minimum_size = Vector2(120.0, 0.0)
	join.pressed.connect(_join)
	join_row.add_child(join)
	column.add_child(join_row)

	column.add_child(HSeparator.new())

	var small_row: HBoxContainer = HBoxContainer.new()
	small_row.add_theme_constant_override("separation", 8)
	column.add_child(small_row)
	var settings_button: Button = _small_button("Settings", small_row)
	settings_button.pressed.connect(show_settings)
	var howto_button: Button = _small_button("How to play", small_row)
	howto_button.pressed.connect(func() -> void: _show(_howto))
	var credits_button: Button = _small_button("Credits", small_row)
	credits_button.pressed.connect(func() -> void: _show(_credits))
	var quit_button: Button = _small_button("Quit", small_row)
	quit_button.pressed.connect(func() -> void: get_tree().quit())

	UiTheme.animate_buttons(_root)

## The game's name as a painted sign: Anton, cream with a charcoal outline and a
## hard drop shadow, tilted a few degrees. Original lettering, no logo art.
func _build_title() -> Control:
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 6)
	var title: Label = Label.new()
	title.text = "CASH\nGRAB"
	title.add_theme_font_override("font", UiTheme.display_font())
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	title.add_theme_color_override("font_color", UiTheme.CREAM)
	title.add_theme_color_override("font_outline_color", UiTheme.CHARCOAL)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", UiTheme.CHARCOAL)
	title.add_theme_constant_override("shadow_offset_x", TITLE_SHADOW)
	title.add_theme_constant_override("shadow_offset_y", TITLE_SHADOW)
	title.add_theme_constant_override("shadow_outline_size", 14)
	title.add_theme_constant_override("line_spacing", -52)
	var strap: PanelContainer = PanelContainer.new()
	strap.theme_type_variation = UiTheme.PLATE
	var strap_text: Label = Label.new()
	strap_text.text = "Steal their cash. Keep yours."
	strap_text.add_theme_font_override("font", UiTheme.body_bold())
	strap_text.add_theme_font_size_override("font_size", 22)
	strap_text.add_theme_color_override("font_color", UiTheme.CREAM)
	strap.add_child(strap_text)
	# A container resets its children's rotation when it lays them out, so the
	# tilted sign sits in a plain Control: title and strap placed by hand.
	var sign: Control = Control.new()
	sign.custom_minimum_size = Vector2(560.0, 420.0)
	sign.add_child(title)
	sign.add_child(strap)
	title.position = Vector2(10.0, 0.0)
	strap.position = Vector2(40.0, 350.0)
	for part: Control in [title, strap]:
		part.rotation = deg_to_rad(TITLE_TILT_DEG)
	side.add_child(sign)
	return side

func _build_howto() -> VBoxContainer:
	var panel: VBoxContainer = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.add_child(_title_label("How to play"))
	var rules: Label = Label.new()
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = "Steal cash from the other family's house and bring it home.\n" \
		+ "Seize intruders on your own side; they go to jail.\n" \
		+ "Free jailed teammates by reaching them; otherwise they walk out when their time is up.\n" \
		+ "In a match, Esc → Rules says exactly where you can be caught."
	panel.add_child(rules)
	panel.add_child(HSeparator.new())
	var controls: Label = Label.new()
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(controls)
	var back: Button = _button("Back")
	back.pressed.connect(func() -> void: _show(_column))
	panel.add_child(back)
	panel.visibility_changed.connect(func() -> void:
		if panel.is_visible_in_tree():
			var s: PlayerSettings = PlayerSettings.current()
			var k: Callable = func(a: StringName) -> String: return OS.get_keycode_string(s.key_for(a))
			# PT6-5: what crouching does depends on Settings "Crouch rule".
			var crouching: String = "Crouched, you are noticed only up close and your steps are silent." \
				if s.crouch_rule == GameModeDef.CrouchRule.SNEAK \
				else "Only a crouched defender can catch a crouched player; you cannot crouch with cash."
			controls.text = "%s%s%s%s move · Mouse look · %s jump · %s crouch (hold)\nLeft mouse grab or drop · Right mouse throw · %s seize or free · Esc menu\nCrouch rule (Settings): %s" % [
				k.call(&"forward"), k.call(&"left"), k.call(&"back"), k.call(&"right"),
				k.call(&"jump"), k.call(&"crouch"), k.call(&"seize"), crouching])
	return panel

## The credits text is a build-time copy of the root CREDITS.md. `#` heading
## markers become bold lines; nothing else is parsed.
func _build_credits() -> VBoxContainer:
	var panel: VBoxContainer = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH + 120.0, 0.0)
	panel.add_child(_title_label("Credits"))
	var text: RichTextLabel = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = false
	text.custom_minimum_size = Vector2(0.0, 480.0)
	text.text = credits_bbcode(FileAccess.get_file_as_string(CREDITS_PATH))
	panel.add_child(text)
	var back: Button = _button("Back")
	back.pressed.connect(func() -> void: _show(_column))
	panel.add_child(back)
	return panel

static func credits_bbcode(raw: String) -> String:
	if raw.strip_edges() == "":
		return "Credits: see CREDITS.md"
	var lines: PackedStringArray = []
	for line: String in raw.replace("[", "[lb]").split("\n"):
		var trimmed: String = line.strip_edges(false, true)
		if trimmed.begins_with("#"):
			lines.append("[b]%s[/b]" % trimmed.lstrip("#").strip_edges())
		else:
			lines.append(trimmed.replace("**", ""))
	return "\n".join(lines)

func _join() -> void:
	var code: String = _code.text.strip_edges()
	if code == "":
		open("Type the code the host is showing, then press Join.")
		return
	join_chosen.emit(code)

func _chosen_size() -> int:
	return _team_size.get_selected_id()

## Random, then the solo player's family's members at the chosen size. Keeps the
## member picked before when it still exists.
func _fill_members() -> void:
	var kept: int = _chosen_member()
	_member.clear()
	_member.add_item("Random", 0)
	var words: Array[String] = FamilyLineup.slot_words(&"team_a", _chosen_size())
	for slot: int in words.size():
		_member.add_item(words[slot], slot + 1)
	var index: int = _member.get_item_index(kept + 1) if kept != Lobby.RANDOM else 0
	_member.select(maxi(0, index))

## The "Play as" choice: a slot, or Lobby.RANDOM.
func _chosen_member() -> int:
	if _member == null or _member.item_count == 0 or _member.selected <= 0:
		return Lobby.RANDOM
	return _member.get_selected_id() - 1

## `LobbyState.clean_player`'s character rule for a name still being typed: no
## leading or double space, but one trailing space is kept ("Sam Lee").
static func player_typing_filter(text: String) -> String:
	var kept: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if c == " ":
			if kept != "" and not kept.ends_with(" "):
				kept += c
		elif LobbyState.clean_player(c) == c:
			kept += c
	return kept.left(LobbyState.MAX_TYPED_PLAYER)

static func _size_name(size: int) -> String:
	var label: String = "%dv%d" % [size, size]
	return label + "  (test)" if size == 1 else label

func _button(text: String) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(0.0, 46.0)
	return made

func _small_button(text: String, row: HBoxContainer) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.theme_type_variation = UiTheme.SMALL_BUTTON
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(made)
	return made

static func _heading(text: String) -> Label:
	var made: Label = Label.new()
	made.text = text.to_upper()
	made.theme_type_variation = UiTheme.HEADING
	return made

static func _title_label(text: String) -> Label:
	var made: Label = Label.new()
	made.text = text.to_upper()
	made.theme_type_variation = UiTheme.TITLE
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return made

static func _note_label(text: String) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.theme_type_variation = UiTheme.NOTE
	return made
