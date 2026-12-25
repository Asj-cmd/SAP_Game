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
## Look (PT6-14, flow PT8-4, REVIEW): a title screen. The logo and three big
## buttons on the left (Single player, Multiplayer, Settings) with three small
## links under them (How to play, Credits, Quit), over the two families standing
## on their lawns (GameMain's MenuBackdrop) and a soft vignette. Every other
## screen is one cream card on the right: Single player (your name, both family
## names, four member cards, team size, a big Start feud), Multiplayer (your name,
## team size, the host address behind Advanced, Host and Join), Join (one code
## box and Join), Settings, How to play, Credits. Host goes straight to the lobby
## (LobbyPanel). The words are in content/words.cfg.

## `member`: the "Play as" choice, a slot of the family or Lobby.RANDOM (PT4-3).
signal solo_chosen(team_size: int, member: int)
## PA-7: the Practice button; `member` is the setup's last pick (a slot, or Random).
signal practice_chosen(member: int)
## PT26-1: the Single player card's Map picker (an index in MatchLevel.MAPS).
signal map_chosen(index: int)
signal host_chosen(address: String, team_size: int)
signal join_chosen(code: String)
signal host_steam_chosen(team_size: int)
## PT16-4: Cancel on the connecting card (MenuFlow also cancels on Esc, B, F10).
signal connect_cancelled

const PANEL_WIDTH: float = 480.0
const LEFT_WIDTH: float = 540.0
const TITLE_BUTTON_WIDTH: float = 430.0
const CREDITS_PATH: String = "res://content/credits.md"
const TITLE_SIZE: int = 92
const TITLE_TILT_DEG: float = -3.0
const TITLE_SHADOW: int = 7
## The banknote wordmark (PT7-6, REVIEW).
const LOGO_PLATE: Vector2 = Vector2(528.0, 200.0)
const LOGO_CREAM: Color = Color(0.95, 0.92, 0.82)
const LOGO_PAPER: Color = Color(0.93, 0.91, 0.80)
const LOGO_GREEN: Color = Color(0.16, 0.38, 0.25)
const LOGO_OUTLINE: Color = Color(0.08, 0.22, 0.14)
## Engraving on the letters' fill only: the fill is the one light colour the label
## draws (outline and shadow are dark), so a light fragment gets the green lines.
const LOGO_SHADER: String = """
shader_type canvas_item;
uniform vec3 line_colour = vec3(0.16, 0.38, 0.25);
uniform float spacing = 3.0;
void fragment() {
	if (COLOR.r > 0.6) {
		float d = mod(FRAGCOORD.x + FRAGCOORD.y, spacing);
		COLOR.rgb = d < 1.0 ? line_colour : COLOR.rgb;
	}
}
"""
## The vignette: clear in the middle, this dark at the corners.
const VIGNETTE_ALPHA: float = 0.6
## A member card on the Single player card: four fit its width.
const MEMBER_CARD: Vector2 = Vector2(108.0, 124.0)

var _address: LineEdit = null
## Bodies a side for a solo match (Single player card) and a hosted one
## (Multiplayer card). A guest does not choose: it plays at the host's size.
var _team_size: OptionButton = null
var _multi_size: OptionButton = null
## The map of a solo match (PT26-1); a hosted one's is picked in the lobby.
var _map: OptionButton = null
## "Play as" for a solo game (PT4-3; cards since PT8-4): a slot of the player's
## family, or Lobby.RANDOM.
var _solo_member: int = Lobby.RANDOM
var _member_cards: Array[Button] = []
var _member_random: Button = null
var _code: LineEdit = null
var _note: Label = null
var _error: Label = null
var _join_error: Label = null
var _root: Control = null
## The buttons and links under the logo; shown only while no card is open.
var _title_box: VBoxContainer = null
var _setup: PanelContainer = null
var _multi: PanelContainer = null
var _join: PanelContainer = null
var _settings: SettingsPanel = null
var _settings_card: PanelContainer = null
var _howto: PanelContainer = null
var _credits: PanelContainer = null
## PT16-4: "Connecting to the host...", the code, busy dots and Cancel, while a
## guest waits for its seat (REVIEW).
var _connecting: PanelContainer = null
var _connecting_code: Label = null
var _connecting_dots: Label = null
var _dots_clock: float = 0.0
## The busy dots step this often (s): ".", "..", "...", then empty again.
const DOTS_STEP: float = 0.4

func _ready() -> void:
	layer = 10
	_build()

func _process(delta: float) -> void:
	if _connecting == null or not _connecting.visible or not visible:
		return
	_dots_clock += delta
	var shown: int = int(_dots_clock / DOTS_STEP) % 4
	_connecting_dots.text = "• ".repeat(shown).strip_edges()

## PT16-4: the connecting card over the menu backdrop, for `code`.
func show_connecting(code: String) -> void:
	var was_open: bool = visible
	visible = true
	_error.visible = false
	# PT23-1: a typed address travels as "enet:<ip>:<port>"; show the address,
	# smaller when it is longer than a code.
	var shown: String = code.trim_prefix("enet:")
	_connecting_code.text = shown
	_connecting_code.add_theme_font_size_override("font_size",
		CODE_SIZE if shown.length() <= 14 else maxi(20, int(CODE_SIZE * 14.0 / shown.length())))
	_dots_clock = 0.0
	_connecting_dots.text = ""
	_show(_connecting)
	if not was_open:
		UiTheme.open_layer(self, _root)

## Is the connecting card up (PT16-4)?
func is_connecting() -> bool:
	return visible and _connecting != null and _connecting.visible

## Shows the title screen, optionally with the reason the last attempt failed.
func open(problem: String = "") -> void:
	var was_open: bool = visible
	visible = true
	_show(null)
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

## The Single player card, as its title button opens it.
func show_setup() -> void:
	_refresh_members()
	select_map(_map, PlayerSettings.current().map_index) # the lobby may have changed it
	_show(_setup)

## The Multiplayer card: Host or Join.
func show_multi() -> void:
	_show(_multi)

## PT11-7: an empty code box is filled from the clipboard when it holds a valid
## code (never over typing).
func show_join() -> void:
	_join_error.visible = false
	if _code.text.strip_edges() == "":
		var pasted: String = DisplayServer.clipboard_get().strip_edges()
		if LobbyCode.looks_valid(pasted):
			_code.text = pasted.to_upper()
	_show(_join)

## The Join card after a join failed (PT11-7): `problem` in red, `code` kept.
func show_join_problem(problem: String, code: String) -> void:
	if code != "":
		_code.text = code.trim_prefix("enet:")
	show_join()
	_join_error.text = problem
	_join_error.visible = problem != ""

## The words for why a join failed (MatchLink.failure), for the Join card.
static func join_problem(failure: String) -> String:
	if failure == MatchLink.NOT_A_CODE:
		return Words.say(&"join_bad_code", "That code doesn't look right. Check it with the host and try again.")
	if failure == MatchLink.UNREACHABLE:
		# PT16-4 / PT16-5: what to check, two lines (Tailscale machine sharing is one-way).
		# PT23-1: and a line for playit.gg and ZeroTier.
		return "%s\n%s\n%s\n%s" % [Words.say(&"join_unreachable", "Couldn't reach the host."),
			Words.say(&"join_unreachable_check", "Check the code, and that the host is still in the lobby."),
			Words.say(&"join_unreachable_tailscale", "On Tailscale, the host's computer must be shared "
				+ "with you, or you must be on the same tailnet."),
			Words.say(&"join_unreachable_other", "On playit.gg or ZeroTier, check the address with the host, "
				+ "and that their playit agent or ZeroTier is running.")]
	if failure == MatchLink.KICKED:
		return Words.say(&"join_kicked", "The host removed you from the lobby.")
	# PT26-1
	if failure == MatchLink.NO_MAP:
		return Words.say(&"join_no_map",
			"The host is playing a map your game doesn't have. Both players need the same version.")
	# PA-3
	if failure == MatchLink.HOST_LEFT:
		return Words.say(&"net_host_left", "The host left.")
	if failure.begins_with(MatchLink.WRONG_VERSION + "|"):
		var host_version: String = failure.trim_prefix(MatchLink.WRONG_VERSION + "|")
		if host_version == "":
			return Words.fill(&"join_version_unknown",
				"Different version: you have %s, the host has another. Both players need the same version.",
				[MatchChannel.game_version()])
		return Words.fill(&"join_version",
			"Different version: you have %s, the host has %s. Both players need the same version.",
			[MatchChannel.game_version(), host_version])
	return failure

func show_howto() -> void:
	_show(_howto)

func show_credits() -> void:
	_show(_credits)

## One card on the right at a time; `card` null = the title screen's buttons.
func _show(card: Control) -> void:
	for each: Control in [_setup, _multi, _join, _settings_card, _howto, _credits, _connecting]:
		if each != null:
			each.visible = each == card
	if _title_box != null:
		_title_box.visible = card == null
		if card == null and visible:
			UiTheme.fade_in(_title_box)
	if card != null and visible:
		UiTheme.fade_in(card)
	# PA-5: a pad player lands on the card's (or the title's) first button.
	if visible:
		UiTheme.focus_for_pad(card if card != null else _root)

## PT15-6: which card is up, for the screen fade (a change of card fades in).
func card_name() -> StringName:
	var cards: Dictionary[StringName, Control] = {&"setup": _setup, &"multi": _multi, &"join": _join,
		&"settings": _settings_card, &"howto": _howto, &"credits": _credits, &"connecting": _connecting}
	for key: StringName in cards:
		if cards[key] != null and cards[key].visible:
			return key
	return &"title"

## The menu's top control (PA-5: a pad focuses its first button).
func root() -> Control:
	return _root

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.current()
	add_child(_root)
	_root.add_child(_vignette())

	var margins: MarginContainer = MarginContainer.new()
	margins.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 48)
	for side: String in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 24)
	_root.add_child(margins)
	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 40)
	margins.add_child(split)

	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(LEFT_WIDTH, 0.0)
	left.add_theme_constant_override("separation", 14)
	split.add_child(left)
	left.add_child(_build_title())
	_title_box = _build_title_buttons()
	left.add_child(_title_box)

	var right: CenterContainer = CenterContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var stack: VBoxContainer = VBoxContainer.new()
	right.add_child(stack)

	_setup = UiTheme.card(_build_setup())
	stack.add_child(_setup)
	_multi = UiTheme.card(_build_multi())
	stack.add_child(_multi)
	_join = UiTheme.card(_build_join())
	stack.add_child(_join)
	_settings = SettingsPanel.new()
	_settings.closed.connect(func() -> void: _show(null))
	_settings_card = UiTheme.card(_settings)
	# The settings list is the tallest card: tighter rows so it fits 900 high.
	var tight: Theme = UiTheme.current().duplicate() as Theme
	tight.set_constant("separation", "VBoxContainer", 4)
	_settings_card.theme = tight
	stack.add_child(_settings_card)
	_howto = UiTheme.card(_build_howto())
	stack.add_child(_howto)
	_credits = UiTheme.card(_build_credits())
	stack.add_child(_credits)
	_connecting = UiTheme.card(_build_connecting())
	stack.add_child(_connecting)
	_show(null)

	UiTheme.animate_buttons(_root)

## A soft darkening toward the screen's edges and corners (a radial gradient
## made in code, no shader), under everything else on the menu layer.
static func _vignette() -> TextureRect:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	ramp.colors = PackedColorArray([Color(UiTheme.CHARCOAL, 0.0), Color(UiTheme.CHARCOAL, 0.0),
		Color(UiTheme.CHARCOAL, VIGNETTE_ALPHA)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.15, 0.5)
	texture.width = 256
	texture.height = 256
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## The three big buttons, top to bottom, and the row of small links (REVIEW).
func _build_title_buttons() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_error = Label.new()
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.custom_minimum_size = Vector2(TITLE_BUTTON_WIDTH, 0.0)
	_error.theme_type_variation = UiTheme.HUD
	_error.add_theme_color_override("font_color", Color(1.0, 0.72, 0.62))
	_error.visible = false
	box.add_child(_error)

	var single: Button = _title_button("SinglePlayer", Words.say(&"menu_single", "Single player"),
		Words.say(&"menu_single_note", "you and bots against the other family"), true)
	single.pressed.connect(show_setup)
	box.add_child(single)
	# PA-7: a 2-minute solo raid against Easy bots with the step line on.
	var practice: Button = _title_button("Practice", Words.say(&"menu_practice", "Practice"),
		Words.say(&"menu_practice_note", "two minutes against easy bots, with the steps on screen"), false)
	practice.pressed.connect(func() -> void:
		practice_chosen.emit(_solo_member if _solo_member < 2 else Lobby.RANDOM))
	box.add_child(practice)
	var multi: Button = _title_button("Multiplayer", Words.say(&"menu_multi", "Multiplayer"),
		Words.say(&"menu_multi_note", "host a feud for friends, or join one"), false)
	multi.pressed.connect(show_multi)
	box.add_child(multi)
	var settings: Button = _title_button("Settings", Words.say(&"menu_settings", "Settings"), "", false)
	settings.pressed.connect(show_settings)
	box.add_child(settings)

	var links: HBoxContainer = HBoxContainer.new()
	links.add_theme_constant_override("separation", 22)
	box.add_child(links)
	var howto: Button = _link(Words.say(&"menu_howto", "How to play"), links)
	howto.pressed.connect(show_howto)
	var credits: Button = _link(Words.say(&"menu_credits", "Credits"), links)
	credits.pressed.connect(show_credits)
	var quit: Button = _link(Words.say(&"menu_quit", "Quit"), links)
	quit.pressed.connect(func() -> void: get_tree().quit())
	# PT13-6: the build's version, the same string in the Windows and Mac builds
	# (project.godot application/config/version), so friends can compare builds.
	var version: Label = Label.new()
	version.name = "Version"
	version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "?"))
	version.theme_type_variation = UiTheme.HUD
	version.modulate = Color(1.0, 1.0, 1.0, 0.6)
	box.add_child(version)
	return box

func _title_button(id: String, text: String, tip: String, primary: bool) -> Button:
	var made: Button = Button.new()
	made.name = id
	made.text = text
	made.tooltip_text = tip
	made.theme_type_variation = UiTheme.PRIMARY_BUTTON if primary else UiTheme.BIG_BUTTON
	made.custom_minimum_size = Vector2(TITLE_BUTTON_WIDTH, 84.0 if primary else 64.0)
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return made

func _link(text: String, row: HBoxContainer) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.theme_type_variation = UiTheme.LINK_BUTTON
	made.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(made)
	return made

## Single player (PT8-4, REVIEW): your name, both family names (empty = the
## default from content/family_names.cfg; typed here because a solo game has no
## lobby, not saved), the member you play as four clickable cards (Random by
## default, the small link under them), team size, and a big Start feud.
func _build_setup() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title_label(Words.say(&"menu_single", "Single player")))
	column.add_child(_name_row())

	column.add_child(_note_label(Words.say(&"setup_families", "Family names (empty = the default)")))
	for team_id: StringName in LobbyState.TEAMS:
		var name_box: FamilyNameBox = FamilyNameBox.make(team_id)
		name_box.edited.connect(func(team: StringName, text: String) -> void:
			FamilyNames.set_typed(team, text))
		name_box.cleared.connect(func(team: StringName) -> void: FamilyNames.set_typed(team, ""))
		column.add_child(name_box)

	# PT4-3: which family member a solo player plays; PT8-4: one card per member
	# at the chosen size (the lobby's seat card), the picked one in mustard.
	column.add_child(_note_label(Words.say(&"setup_play_as", "Play as")))
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(cards)
	for slot: int in LobbyPanel.MAX_MEMBERS:
		var card: Button = LobbyPanel.seat_card("Member_%d" % slot, MEMBER_CARD)
		card.pressed.connect(func() -> void:
			_solo_member = slot
			_refresh_members())
		cards.add_child(card)
		_member_cards.append(card)
	_member_random = Button.new()
	_member_random.name = "MemberRandom"
	_member_random.text = Words.say(&"setup_random", "Random")
	_member_random.toggle_mode = true
	_member_random.theme_type_variation = UiTheme.SMALL_BUTTON
	_member_random.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_member_random.custom_minimum_size = Vector2(120.0, 0.0)
	_member_random.pressed.connect(func() -> void:
		_solo_member = Lobby.RANDOM
		_refresh_members())
	column.add_child(_member_random)

	# The size is the match, not the way you reach it. Empty seats are bots.
	_team_size = _size_picker()
	_team_size.item_selected.connect(func(_index: int) -> void: _refresh_members())
	column.add_child(_row(Words.say(&"setup_team_size", "Team size"), _team_size))
	# PT26-1: the map; no row while the build has only one.
	_map = map_picker(false)
	_map.custom_minimum_size = Vector2(150.0, 0.0)
	select_map(_map, PlayerSettings.current().map_index)
	_map.item_selected.connect(func(at: int) -> void: map_chosen.emit(_map.get_item_id(at)))
	var map_row: HBoxContainer = _row(Words.say(&"setup_map", "Map"), _map)
	map_row.visible = _map.item_count > 1
	column.add_child(map_row)
	_refresh_members()

	var start: Button = _button(Words.say(&"setup_start", "Start feud"))
	start.name = "StartFeud"
	start.theme_type_variation = UiTheme.PRIMARY_BUTTON
	start.custom_minimum_size = Vector2(0.0, 70.0)
	start.pressed.connect(func() -> void: solo_chosen.emit(_team_size.get_selected_id(), _chosen_member()))
	column.add_child(start)
	column.add_child(_back_button())
	return column

## Multiplayer (PT8-4, REVIEW): your name and the team size a hosted feud plays
## at, the host address behind "Advanced" (and Host on Steam when the add-on is
## there), then Host (straight to the lobby) and Join (the code card).
func _build_multi() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title_label(Words.say(&"menu_multi", "Multiplayer")))
	column.add_child(_name_row())
	_multi_size = _size_picker()
	column.add_child(_row(Words.say(&"setup_team_size", "Team size"), _multi_size))

	# Hosting: the address is pre-filled with the best guess, because the join
	# code CONTAINS it and a wrong one produces a code nobody can reach - the
	# most common way a first networked session fails. PT4-7: it and its note
	# sit behind a small "Advanced" toggle, collapsed on every launch.
	var found: Dictionary = NetworkAddress.best()
	var advanced: Button = Button.new()
	advanced.text = "Advanced"
	advanced.toggle_mode = true
	advanced.theme_type_variation = UiTheme.SMALL_BUTTON
	advanced.size_flags_horizontal = Control.SIZE_SHRINK_END
	advanced.custom_minimum_size = Vector2(120.0, 0.0)
	column.add_child(advanced)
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
	# PT23-1: every reachable address found, with what it is, then playit.gg.
	for entry: Dictionary in found.get("all", []):
		advanced_box.add_child(_note_label("%s (%s)" % [entry["address"], entry["label"]]))
	var playit: Label = _note_label(Words.say(&"host_playit",
		"Using playit.gg? Give friends your playit address instead."))
	playit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advanced_box.add_child(playit)
	column.add_child(advanced_box)
	advanced.toggled.connect(func(on: bool) -> void: advanced_box.visible = on)
	# Only when the Steam add-on is present; otherwise the card is unchanged.
	if SteamTransport.available():
		var host_steam: Button = _button("Host on Steam  (invite friends)")
		host_steam.pressed.connect(func() -> void: host_steam_chosen.emit(_multi_size.get_selected_id()))
		column.add_child(host_steam)

	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	column.add_child(pair)
	var host: Button = _button(Words.say(&"multi_host", "Host"))
	host.name = "Host"
	host.theme_type_variation = UiTheme.PRIMARY_BUTTON
	host.custom_minimum_size = Vector2(0.0, 70.0)
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.pressed.connect(func() -> void:
		host_chosen.emit(_address.text.strip_edges(), _multi_size.get_selected_id()))
	pair.add_child(host)
	var join: Button = _button(Words.say(&"multi_join", "Join"))
	join.name = "Join"
	join.theme_type_variation = UiTheme.BIG_BUTTON
	join.custom_minimum_size = Vector2(0.0, 70.0)
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join.pressed.connect(show_join)
	pair.add_child(join)
	column.add_child(_back_button())
	return column

## Join: one code box and Join (the name was typed on the Multiplayer card).
func _build_join() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title_label(Words.say(&"join_title", "Join a feud")))
	# PT23-1: a code, or an address with or without its port (playit.gg).
	column.add_child(_note_label(Words.say(&"join_code_or_address", "Code or address from the host")))
	_code = LineEdit.new()
	_code.placeholder_text = Words.say(&"join_placeholder",
		"e.g. 05ZG-0001-W5FG or abc-def.gl.at.ply.gg:41234")
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.text_submitted.connect(func(_text: String) -> void: _join_pressed())
	column.add_child(_code)
	_join_error = Label.new()
	_join_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_join_error.add_theme_color_override("font_color", UiTheme.ERROR)
	_join_error.visible = false
	column.add_child(_join_error)
	var join: Button = _button(Words.say(&"join_go", "Join"))
	join.name = "JoinGo"
	join.theme_type_variation = UiTheme.PRIMARY_BUTTON
	join.custom_minimum_size = Vector2(0.0, 70.0)
	join.pressed.connect(_join_pressed)
	column.add_child(join)
	column.add_child(_back_button(show_multi))
	return column

## PT16-4 (REVIEW): the connecting card, styled like the Join card: the title, the
## code in large letters, busy dots, and Cancel.
func _build_connecting() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_child(_title_label(Words.say(&"join_connecting", "Connecting to the host...")))
	column.add_child(_note_label(Words.say(&"join_code", "Code from the host")))
	_connecting_code = Label.new()
	_connecting_code.theme_type_variation = UiTheme.TITLE
	_connecting_code.add_theme_font_size_override("font_size", CODE_SIZE)
	_connecting_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_connecting_code)
	_connecting_dots = Label.new()
	_connecting_dots.theme_type_variation = UiTheme.TITLE
	_connecting_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Fixed height, so the card does not jump as the dots come and go.
	_connecting_dots.custom_minimum_size = Vector2(0.0, 48.0)
	column.add_child(_connecting_dots)
	var cancel: Button = _button(Words.say(&"join_cancel", "Cancel"))
	cancel.name = "ConnectCancel"
	cancel.pressed.connect(func() -> void: connect_cancelled.emit())
	column.add_child(cancel)
	return column

## The code on the connecting card: a 14-character code fits PANEL_WIDTH.
const CODE_SIZE: int = 34

## A team size picker: every size, the default selected.
static func _size_picker() -> OptionButton:
	var picker: OptionButton = OptionButton.new()
	picker.custom_minimum_size = Vector2(150.0, 0.0)
	for size: int in MatchLevel.TEAM_SIZES:
		picker.add_item(_size_name(size), size)
	picker.select(MatchLevel.TEAM_SIZES.find(MatchLevel.DEFAULT_TEAM_SIZE))
	return picker

## A map picker (PT26-1; the lobby's too): the maps this build has, each item's id
## its index in MatchLevel.MAPS. `labelled` = "Map: House", for a picker with no
## label of its own.
static func map_picker(labelled: bool) -> OptionButton:
	var picker: OptionButton = OptionButton.new()
	picker.name = "Map"
	var names: Array[String] = Words.map_names()
	for index: int in MatchLevel.maps_available():
		picker.add_item(Words.fill(&"map_line", "Map: %s", [names[index]]) if labelled else names[index], index)
	return picker

## Shows map `index` as picked, House when the picker does not offer it.
static func select_map(picker: OptionButton, index: int) -> void:
	picker.select(picker.get_item_index(MatchLevel.playable_map(index)))

## The member cards at the chosen size: one per member of the player's family
## (team_a), the picked one in mustard and "(you)"; Random pressed when none is.
## A pick the new size does not have goes back to Random.
func _refresh_members() -> void:
	if _team_size == null:
		return
	var size: int = _team_size.get_selected_id()
	if _solo_member >= size:
		_solo_member = Lobby.RANDOM
	var words: Array[String] = FamilyLineup.slot_words(&"team_a", size)
	var colour: Color = ArtTheme.current().family_colours.get(&"team_a", UiTheme.GREY)
	for slot: int in _member_cards.size():
		var card: Button = _member_cards[slot]
		card.visible = slot < size
		if not card.visible:
			continue
		var member: FamilyMember = ArtTheme.current().member_of(&"team_a", slot)
		var picked: bool = slot == _solo_member
		LobbyPanel.set_card(card, member.id if member != null else &"", colour,
			words[slot] if slot < words.size() else "Member %d" % (slot + 1),
			Words.say(&"seat_you", "(you)") if picked else "", picked, false, true, false)
	if _member_random != null:
		_member_random.set_pressed_no_signal(_solo_member == Lobby.RANDOM)

## PT5-1: the player's own name, typed once and saved with the settings; used
## for a raid, a feud and a join. Empty = "Player". On Setup and on Join, each
## showing the saved name when it opens.
func _name_row() -> HBoxContainer:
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
	name_field.visibility_changed.connect(func() -> void:
		if name_field.is_visible_in_tree() and not name_field.has_focus():
			name_field.text = PlayerSettings.current().player_name)
	return _row(Words.say(&"setup_your_name", "Your name"), name_field)

static func _row(text: String, field: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(field)
	return row

## Back to the title screen, or `to` (the Join card goes back to Multiplayer).
func _back_button(to: Callable = Callable()) -> Button:
	var back: Button = Button.new()
	back.text = Words.say(&"menu_back", "Back")
	back.theme_type_variation = UiTheme.SMALL_BUTTON
	back.pressed.connect(func() -> void:
		if to.is_valid():
			to.call()
		else:
			_show(null))
	return back

## The game's name as a banknote wordmark (PT7-6, REVIEW; was PT6-14's painted
## sign): "CASH GRAB" in the display font, cream letters engraved with fine
## diagonal banknote-green lines (LOGO_SHADER, keyed on the fill colour, so the
## outline and shadow stay solid), a thick dark-green outline and a hard charcoal
## shadow, on a cream bill-shaped plate with a double green border and faint
## guilloche rosettes, all tilted TITLE_TILT_DEG, over a charcoal strap.
## Original lettering and pattern: no currency art, no "$".
func _build_title() -> Control:
	var title: Label = Label.new()
	title.text = "CASH GRAB"
	var look: LabelSettings = LabelSettings.new()
	look.font = UiTheme.display_font()
	look.font_size = TITLE_SIZE
	look.font_color = LOGO_CREAM
	look.outline_size = 14
	look.outline_color = LOGO_OUTLINE
	look.shadow_color = UiTheme.CHARCOAL
	look.shadow_size = 14
	look.shadow_offset = Vector2(TITLE_SHADOW, TITLE_SHADOW)
	title.label_settings = look
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var engraving: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = LOGO_SHADER
	engraving.shader = shader
	title.material = engraving
	var plate: Control = Control.new()
	plate.draw.connect(func() -> void: _draw_bill(plate))
	var strap: PanelContainer = PanelContainer.new()
	strap.theme_type_variation = UiTheme.PLATE
	var strap_text: Label = Label.new()
	strap_text.text = Words.say(&"menu_strap", "Steal their cash. Keep yours.")
	strap_text.add_theme_font_override("font", UiTheme.body_bold())
	strap_text.add_theme_font_size_override("font_size", 22)
	strap_text.add_theme_color_override("font_color", UiTheme.CREAM)
	strap.add_child(strap_text)
	# A container resets its children's rotation when it lays them out, so the
	# tilted sign sits in a plain Control: title and strap placed by hand.
	var sign: Control = Control.new()
	sign.custom_minimum_size = Vector2(LEFT_WIDTH, 330.0)
	sign.add_child(plate)
	sign.add_child(title)
	sign.add_child(strap)
	plate.position = Vector2(6.0, 40.0)
	plate.size = LOGO_PLATE
	title.position = plate.position
	title.size = LOGO_PLATE
	strap.position = Vector2(40.0, 262.0)
	for part: Control in [plate, title, strap]:
		part.pivot_offset = LOGO_PLATE * 0.5 if part != strap else Vector2.ZERO
		part.rotation = deg_to_rad(TITLE_TILT_DEG)
	return sign

## The bill under the logo: a cream rounded plate, a green border and a thin inner
## one, two faint guilloche rosettes and a wavy band along the top and bottom.
func _draw_bill(plate: Control) -> void:
	var size: Vector2 = plate.size
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = LOGO_PAPER
	paper.border_color = LOGO_GREEN
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(14)
	paper.anti_aliasing = true
	paper.shadow_color = Color(UiTheme.CHARCOAL, 0.55)
	paper.shadow_size = 6
	paper.shadow_offset = Vector2(5.0, 6.0)
	plate.draw_style_box(paper, Rect2(Vector2.ZERO, size))
	var inner: StyleBoxFlat = StyleBoxFlat.new()
	inner.draw_center = false
	inner.border_color = Color(LOGO_GREEN, 0.8)
	inner.set_border_width_all(1)
	inner.set_corner_radius_all(9)
	inner.anti_aliasing = true
	plate.draw_style_box(inner, Rect2(Vector2(10.0, 10.0), size - Vector2(20.0, 20.0)))
	var faint: Color = Color(LOGO_GREEN, 0.22)
	for centre: Vector2 in [Vector2(size.y * 0.5 + 4.0, size.y * 0.5), Vector2(size.x - size.y * 0.5 - 4.0, size.y * 0.5)]:
		for k: int in 8:
			var ring: PackedVector2Array = PackedVector2Array()
			for i: int in 121:
				var t: float = TAU * i / 120.0
				var r: float = size.y * 0.36 * (0.72 + 0.28 * sin(9.0 * t + k * TAU / 16.0))
				ring.append(centre + Vector2(cos(t), sin(t)) * r)
			plate.draw_polyline(ring, faint, 1.0, true)
	for y: float in [18.0, size.y - 18.0]:
		for phase: float in [0.0, PI]:
			var wave: PackedVector2Array = PackedVector2Array()
			var x: float = 22.0
			while x <= size.x - 22.0:
				wave.append(Vector2(x, y + sin(x * 0.12 + phase) * 3.0))
				x += 3.0
			plate.draw_polyline(wave, Color(LOGO_GREEN, 0.35), 1.0, true)

func _build_howto() -> VBoxContainer:
	var panel: VBoxContainer = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.add_child(_title_label(Words.say(&"menu_howto", "How to play")))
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
	panel.add_child(_back_button())
	panel.visibility_changed.connect(func() -> void:
		if panel.is_visible_in_tree():
			var s: PlayerSettings = PlayerSettings.current()
			var k: Callable = func(a: StringName) -> String: return s.label_for(a)
			var p: Callable = func(a: StringName) -> String: return PlayerSettings.pad_label(a)
			# PT6-5: what crouching does depends on Settings "Crouch rule" (PT7-2: one source, words.cfg).
			var crouching: String = Words.crouch_rule_line(s.crouch_rule)
			# PA-5: the bindings by name (mouse buttons too), and the pad's fixed layout.
			controls.text = "%s%s%s%s move · Mouse look · %s jump · %s crouch (hold)\n%s grab or drop · %s or %s throw · %s seize or free · Esc menu\nPad: left stick move · right stick look · %s jump · %s crouch · %s grab · %s throw · %s seize or free · Back map · Start menu\nKeys follow their position, so other keyboard layouts work the same.\nCrouch rule (Settings) - %s" % [
				k.call(&"forward"), k.call(&"left"), k.call(&"back"), k.call(&"right"),
				k.call(&"jump"), k.call(&"crouch"), k.call(&"grab"), k.call(&"throw_alt"), k.call(&"throw"),
				k.call(&"seize"), p.call(&"jump"), p.call(&"crouch"), p.call(&"grab"), p.call(&"throw"),
				p.call(&"seize"), crouching])
	return panel

## The credits text is a build-time copy of the root CREDITS.md. `#` heading
## markers become bold lines; nothing else is parsed.
func _build_credits() -> VBoxContainer:
	var panel: VBoxContainer = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH + 120.0, 0.0)
	panel.add_child(_title_label(Words.say(&"menu_credits", "Credits")))
	var text: RichTextLabel = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = false
	text.custom_minimum_size = Vector2(0.0, 480.0)
	text.text = credits_bbcode(FileAccess.get_file_as_string(CREDITS_PATH))
	panel.add_child(text)
	panel.add_child(_back_button())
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

func _join_pressed() -> void:
	var code: String = _code.text.strip_edges()
	if code == "":
		_join_error.text = Words.say(&"join_empty", "Type the code or address from the host, then press Join.")
		_join_error.visible = true
		return
	var handle_text: String = join_handle_text(code)
	if handle_text == "":
		# PT11-7: a mistyped code is refused here, before anything launches.
		_join_error.text = join_problem(MatchLink.NOT_A_CODE)
		_join_error.visible = true
		return
	if handle_text == _NO_SUCH_ADDRESS:
		_join_error.text = Words.say(&"join_no_such_address", "Couldn't find that address. Check it with the host.")
		_join_error.visible = true
		return
	join_chosen.emit(handle_text)

const _NO_SUCH_ADDRESS: String = "?"

## PT23-1: what the Join card hands MatchLink for `typed`. A handle ("steam:",
## "enet:", "loopback:") and a valid code pass through unchanged. Anything else
## is read as an address ("abc-def.gl.at.ply.gg:41234", "1.2.3.4", "localhost"),
## looked up, and handed on as "enet:<ip>:<port>" - SessionHandle.parse splits at
## the FIRST ":", so a bare "1.2.3.4:41234" would read as backend "1.2.3.4".
## "" when it is not a code or an address; _NO_SUCH_ADDRESS when the lookup failed.
static func join_handle_text(typed: String) -> String:
	for backend: String in ["steam:", "enet:", "loopback:"]:
		if typed.begins_with(backend):
			return typed
	if LobbyCode.looks_valid(typed):
		return typed
	# A mistyped code ("05ZG-0001-W5FX") is told it is a bad code, not looked up.
	var code_shape: RegEx = RegEx.create_from_string("^[0-9A-Za-z]{4}(-[0-9A-Za-z]{1,4}){2,}$")
	if code_shape.search(typed) != null:
		return ""
	var parsed: Dictionary = NetworkAddress.parse_typed(typed)
	if String(parsed["error"]) != "":
		return ""
	var ip: String = NetworkAddress.resolve(String(parsed["host"]))
	if ip == "":
		return _NO_SUCH_ADDRESS
	return "enet:%s:%d" % [ip, int(parsed["port"])]

## The "Play as" choice: a slot that exists at the chosen size, or Lobby.RANDOM.
func _chosen_member() -> int:
	if _team_size == null or _solo_member >= _team_size.get_selected_id():
		return Lobby.RANDOM
	return _solo_member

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
