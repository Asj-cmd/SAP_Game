class_name LobbyPanel
extends CanvasLayer
## Shown before the match starts. A team-select lobby (PT8-4, REVIEW): the join
## code at the top on a charcoal plate with a Copy button, the two families side
## by side (each its name box, a family-colour stripe and one card per member:
## head icon, role, who holds it), a "Fill empty seats with bots" switch and a big
## "Start feud" for the host. A seated guest (PT3-3) sees the same panel without
## the code, Copy, switch and Start, and "Waiting for the host to start".
## Presentation only; the game starts the match and owns what the names and seats
## mean (FamilyNames, MatchLink.publish_names, Lobby.choose).
##
## Seats: click a card to take that member. In your own family any member nobody
## PICKED (an empty seat, a bot's, or a Random player's, who swaps with you); in
## the other family only an empty or bot-held member (Lobby.choose). "Random"
## gives your pick back. Cards you cannot take are greyed and say who holds them.
##
## Names (PT3-3): a player may type their OWN family's name; the host may also
## type and clear the other one (PT7-1).

signal start_pressed(bots: bool)
signal cancelled
signal name_edited(team_id: StringName, text: String)
signal name_cleared(team_id: StringName)
## The player clicked member `slot` of `team_id` (PT8-4), or Random (slot
## Lobby.RANDOM, team &"").
signal member_chosen(team_id: StringName, slot: int)
## The host flipped "Fill empty seats with bots".
signal bots_toggled(on: bool)
## PT11-7, host only: the player on one seat to an empty or bot seat...
signal seat_moved(from_team: StringName, from_slot: int, to_team: StringName, to_slot: int)
## ... two players exchange seats ...
signal seats_swapped(team_a: StringName, slot_a: int, team_b: StringName, slot_b: int)
## ... the player on that seat is removed from the lobby ...
signal kick_pressed(team_id: StringName, slot: int)
## ... and "Lock teams" flipped.
signal lock_toggled(on: bool)
## PT14-8, host only: the bot difficulty picked (MatchLevel.BOT_DIFFICULTIES).
signal difficulty_chosen(index: int)
## PT26-1, host only: the map picked (MatchLevel.MAPS).
signal map_chosen(index: int)

## The largest family (4v4).
const MAX_MEMBERS: int = 4
const CARD_SIZE: Vector2 = Vector2(116.0, 140.0)
const CARD_HEAD: float = 25.0
const COLUMN_GAP: float = 44.0
const STRIPE_HEIGHT: float = 6.0

var _root: Control = null
var _code: Label = null
var _copy: Button = null
var _bots: CheckBox = null
var _size: Label = null
var _invite: Button = null
var _steam_token: String = ""
var _hint: Label = null
var _code_row: HBoxContainer = null
var _start: Button = null
var _random: Button = null
var _waiting: Label = null
var _start_note: Label = null
var _name_boxes: Dictionary[StringName, FamilyNameBox] = {}
## Seat cards per family, slot order; those past the team size are hidden.
var _cards: Dictionary[StringName, Array] = {}
var _member_note: Label = null
## What the cards were last built from, so they are redrawn only on a change.
var _members_shown: String = ""
var _guest: bool = false
var _own_team: StringName = &""
## PT11-7 (host): the other player's card the host clicked, to move or swap
## with the next card clicked; &"" / -1 = none.
var _sel_team: StringName = &""
var _sel_slot: int = -1
## The lobby state, family and slot the cards were last drawn from.
var _view: LobbyState = null
var _my_slot: int = -1
var _own_name: String = ""
## PT15-5: this guest's own ping to the host, shown on its seat (-1 = none).
var _own_ping: int = -1
var _kick: Button = null
var _lock: CheckBox = null
var _locked_note: Label = null
var _arrange_note: Label = null
var _difficulty: OptionButton = null
var _difficulty_note: Label = null
var _map: OptionButton = null
var _map_note: Label = null

func _ready() -> void:
	layer = 9
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.current()
	add_child(_root)
	_root.add_child(UiTheme.shade())
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	centre.add_child(UiTheme.card(column))

	var head: HBoxContainer = HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 18)
	column.add_child(head)
	var title: Label = Label.new()
	title.text = Words.say(&"lobby_title", "Lobby").to_upper()
	title.theme_type_variation = UiTheme.TITLE
	head.add_child(title)
	_size = Label.new()
	_size.theme_type_variation = UiTheme.HEADING
	head.add_child(_size)

	_hint = Label.new()
	_hint.text = Words.say(&"lobby_code_note", "Give this code to the people joining:")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.theme_type_variation = UiTheme.NOTE
	column.add_child(_hint)
	_code_row = HBoxContainer.new()
	_code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_code_row.add_theme_constant_override("separation", 12)
	column.add_child(_code_row)
	var plate: PanelContainer = PanelContainer.new()
	plate.theme_type_variation = UiTheme.PLATE
	plate.custom_minimum_size = Vector2(420.0, 0.0)
	_code_row.add_child(plate)
	_code = Label.new()
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.add_theme_font_override("font", UiTheme.display_font())
	_code.add_theme_font_size_override("font_size", 40)
	_code.add_theme_color_override("font_color", UiTheme.CREAM)
	plate.add_child(_code)
	_copy = Button.new()
	_copy.name = "Copy"
	_copy.text = Words.say(&"lobby_copy", "Copy")
	_copy.custom_minimum_size = Vector2(120.0, 0.0)
	_copy.pressed.connect(_copy_code)
	_code_row.add_child(_copy)
	_invite = Button.new()
	_invite.text = "Invite friends (Steam)"
	_invite.custom_minimum_size = Vector2(0.0, 46.0)
	_invite.visible = false
	_invite.pressed.connect(func() -> void: SteamTransport.invite_dialog(_steam_token))
	column.add_child(_invite)

	var names_note: Label = Label.new()
	names_note.text = Words.say(&"lobby_names_note",
		"Type your family's name (the host can name both). Click a member to play it.")
	names_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names_note.theme_type_variation = UiTheme.NOTE
	column.add_child(names_note)
	var families: HBoxContainer = HBoxContainer.new()
	families.add_theme_constant_override("separation", int(COLUMN_GAP))
	column.add_child(families)
	for team_id: StringName in LobbyState.TEAMS:
		families.add_child(_family_column(team_id))

	_member_note = Label.new()
	_member_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_member_note.add_theme_color_override("font_color", UiTheme.ERROR)
	_member_note.visible = false
	column.add_child(_member_note)

	# PT11-7: the host arranges the teams; a guest is told when they are locked.
	_arrange_note = Label.new()
	_arrange_note.text = Words.say(&"lobby_arrange_note",
		"Click a player, then an empty seat to move them or another player to swap.")
	_arrange_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrange_note.theme_type_variation = UiTheme.NOTE
	column.add_child(_arrange_note)
	_locked_note = Label.new()
	_locked_note.text = Words.say(&"lobby_locked", "Teams locked by the host")
	_locked_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_locked_note.theme_type_variation = UiTheme.HEADING
	_locked_note.visible = false
	column.add_child(_locked_note)
	var host_row: HBoxContainer = HBoxContainer.new()
	host_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host_row.add_theme_constant_override("separation", 40)
	column.add_child(host_row)
	_lock = CheckBox.new()
	_lock.name = "LockTeams"
	_lock.text = Words.say(&"lobby_lock", "Lock teams")
	_lock.toggled.connect(func(on: bool) -> void:
		_deselect()
		lock_toggled.emit(on))
	host_row.add_child(_lock)
	_kick = Button.new()
	_kick.name = "Kick"
	_kick.theme_type_variation = UiTheme.SMALL_BUTTON
	_kick.visible = false
	_kick.pressed.connect(func() -> void:
		if _sel_slot >= 0:
			kick_pressed.emit(_sel_team, _sel_slot)
		_deselect())
	host_row.add_child(_kick)

	var options: HBoxContainer = HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.add_theme_constant_override("separation", 40)
	column.add_child(options)
	_random = Button.new()
	_random.name = "Random"
	_random.text = Words.say(&"setup_random", "Random")
	_random.toggle_mode = true
	_random.theme_type_variation = UiTheme.SMALL_BUTTON
	_random.custom_minimum_size = Vector2(120.0, 0.0)
	_random.pressed.connect(func() -> void:
		_random.set_pressed_no_signal(true)
		member_chosen.emit(&"", Lobby.RANDOM))
	options.add_child(_random)
	_bots = CheckBox.new()
	_bots.name = "FillBots"
	_bots.text = Words.say(&"lobby_fill_bots", "Fill empty seats with bots")
	_bots.button_pressed = true
	_bots.toggled.connect(func(on: bool) -> void: bots_toggled.emit(on))
	options.add_child(_bots)
	# PT14-8: the bots' difficulty, the host's choice (a guest reads it).
	_difficulty = OptionButton.new()
	_difficulty.name = "BotDifficulty"
	for label: String in Words.bot_difficulty_names():
		_difficulty.add_item(Words.fill(&"bots_line", "Bots: %s", [label]))
	_difficulty.select(PlayerSettings.current().bot_difficulty)
	_difficulty.item_selected.connect(func(i: int) -> void: difficulty_chosen.emit(i))
	options.add_child(_difficulty)
	_difficulty_note = Label.new()
	_difficulty_note.theme_type_variation = UiTheme.NOTE
	_difficulty_note.visible = false
	options.add_child(_difficulty_note)
	# PT26-1: the map, likewise; neither shows while the build has only one.
	_map = MainMenu.map_picker(true)
	MainMenu.select_map(_map, PlayerSettings.current().map_index)
	_map.item_selected.connect(func(at: int) -> void:
		_members_shown = "" # a refused pick goes back to the map being played
		map_chosen.emit(_map.get_item_id(at)))
	options.add_child(_map)
	_map_note = Label.new()
	_map_note.theme_type_variation = UiTheme.NOTE
	_map_note.visible = false
	options.add_child(_map_note)

	_start = Button.new()
	_start.name = "StartFeud"
	_start.text = Words.say(&"lobby_start", "Start feud")
	_start.theme_type_variation = UiTheme.PRIMARY_BUTTON
	_start.custom_minimum_size = Vector2(0.0, 70.0)
	_start.pressed.connect(func() -> void: start_pressed.emit(_bots.button_pressed))
	column.add_child(_start)
	# PT16-2: why Start is refused (a family has nobody, bots off), host and guest.
	_start_note = Label.new()
	_start_note.name = "StartNote"
	_start_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start_note.add_theme_color_override("font_color", UiTheme.ERROR)
	_start_note.text = Words.say(Lobby.START_EMPTY_FAMILY, Lobby.START_EMPTY_FAMILY_TEXT)
	_start_note.visible = false
	column.add_child(_start_note)
	_waiting = Label.new()
	_waiting.text = Words.say(&"lobby_wait", "Waiting for the host to start")
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting.theme_type_variation = UiTheme.HEADING
	_waiting.visible = false
	column.add_child(_waiting)
	var cancel: Button = Button.new()
	cancel.text = Words.say(&"lobby_cancel", "Leave")
	cancel.theme_type_variation = UiTheme.SMALL_BUTTON
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.custom_minimum_size = Vector2(140.0, 0.0)
	cancel.pressed.connect(func() -> void: cancelled.emit())
	column.add_child(cancel)
	UiTheme.animate_buttons(_root)

## One family: its name box, a stripe in its colour (REVIEW), its seat cards.
func _family_column(team_id: StringName) -> VBoxContainer:
	var family: VBoxContainer = VBoxContainer.new()
	family.add_theme_constant_override("separation", 8)
	var box: FamilyNameBox = FamilyNameBox.make(team_id)
	box.edited.connect(func(team: StringName, text: String) -> void: name_edited.emit(team, text))
	box.cleared.connect(func(team: StringName) -> void: name_cleared.emit(team))
	family.add_child(box)
	_name_boxes[team_id] = box
	# PA-1: the stripe follows the palette live (PT19-7: patterned when the Colour-blind patterns are on).
	family.add_child(UiTheme.Swatch.make(team_id, Vector2(0.0, STRIPE_HEIGHT)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	family.add_child(row)
	var cards: Array[Button] = []
	for slot: int in MAX_MEMBERS:
		var card: Button = seat_card("Seat_%s_%d" % [team_id, slot])
		card.pressed.connect(func() -> void: _card_pressed(team_id, slot))
		row.add_child(card)
		cards.append(card)
	_cards[team_id] = cards
	# Room for four cards even at a smaller size, so the panel does not jump.
	family.custom_minimum_size = Vector2(MAX_MEMBERS * CARD_SIZE.x + (MAX_MEMBERS - 1) * 10.0, 0.0)
	return family

## The host's lobby. `own_team` is the host's family; the host may type and
## clear both boxes (PT7-1). `steam_token` is the Steam lobby id when this is a Steam
## host, else "".
func open(code: String, team_size: int, steam_token: String = "", own_team: StringName = &"") -> void:
	_steam_token = steam_token
	_invite.visible = steam_token != ""
	_code.text = code
	_copy.text = Words.say(&"lobby_copy", "Copy")
	_set_guest(false)
	_set_rights(own_team)
	_show(team_size)

## A seated guest's lobby: its own family's box editable, no Clear, no Start.
func open_guest(team_size: int, own_team: StringName) -> void:
	_invite.visible = false
	_set_guest(true)
	_set_rights(own_team)
	_show(team_size)

## Is this the guest's version (closed by the game when the match starts)?
func is_guest() -> bool:
	return _guest

## The bots switch as the game starts the lobby (the host's current choice).
func set_bots(on: bool) -> void:
	_bots.set_pressed_no_signal(on)

func _set_guest(guest: bool) -> void:
	_guest = guest
	_hint.visible = not guest
	_code_row.visible = not guest
	_bots.visible = not guest
	_start.visible = not guest
	_waiting.visible = guest
	_lock.visible = not guest
	_difficulty.visible = not guest
	_difficulty_note.visible = guest
	_map.visible = not guest and _map.item_count > 1
	_map_note.visible = guest and _map.item_count > 1
	_arrange_note.visible = not guest
	_locked_note.visible = false
	_deselect()

## A seat card clicked (PT11-7). A guest, or the host with nothing selected on
## its own/empty/bot card: the player's own pick, as before. The host clicking
## ANOTHER player's card selects it; with a card selected, an empty or bot card
## moves that player there, a person's card (the host's own too) swaps the two,
## and the same card deselects.
func _card_pressed(team_id: StringName, slot: int) -> void:
	if _guest or _view == null:
		member_chosen.emit(team_id, slot)
		return
	var seat: LobbyState.Seat = _view.seat_at(team_id, slot)
	if seat == null:
		return
	if _sel_slot >= 0:
		var from_team: StringName = _sel_team
		var from_slot: int = _sel_slot
		_deselect()
		if team_id == from_team and slot == from_slot:
			return
		if seat.occupant == LobbyState.Occupant.HUMAN:
			seats_swapped.emit(from_team, from_slot, team_id, slot)
		else:
			seat_moved.emit(from_team, from_slot, team_id, slot)
		return
	if seat.occupant == LobbyState.Occupant.HUMAN and not _is_mine(team_id, slot):
		_sel_team = team_id
		_sel_slot = slot
		_members_shown = ""
		show_members(_view, _own_team, _my_slot, _member_note.text, _own_name, _own_ping)
		return
	member_chosen.emit(team_id, slot)

func _is_mine(team_id: StringName, slot: int) -> bool:
	return team_id == _own_team and slot == _my_slot

func _deselect() -> void:
	_sel_team = &""
	_sel_slot = -1
	_members_shown = ""
	if _kick != null:
		_kick.visible = false

## PT7-1: the host may type BOTH families' names (its copy is the truth anyway),
## so a family with no human seated on it (bots only) can still be named; before,
## it could only ever show the default ("Orange Family"). A guest types its own.
func _set_rights(own_team: StringName) -> void:
	_own_team = own_team
	for team_id: StringName in _name_boxes:
		_name_boxes[team_id].set_rights(not _guest or team_id == own_team, not _guest)

func _show(team_size: int) -> void:
	_size.text = "%d V %d" % [team_size, team_size]
	_members_shown = ""
	var was_open: bool = visible
	visible = true
	if not was_open:
		UiTheme.open_layer(self, _root)
		UiTheme.focus_for_pad(_root)

## The panel's top control (PA-5: a pad focuses its first button).
func root() -> Control:
	return _root

func _copy_code() -> void:
	DisplayServer.clipboard_set(_code.text)
	_copy.text = Words.say(&"lobby_copied", "Copied")

## The seat cards from the lobby state: every member of both families at this
## team size, who holds it, which the player may take. `my_slot` is the player's
## slot in `own_team`; `notice` why the last request was refused ("" = none).
func show_members(view: LobbyState, own_team: StringName, my_slot: int, notice: String,
		own_name: String = "", own_ping: int = -1) -> void:
	_view = view
	_my_slot = my_slot
	_own_name = own_name
	_own_ping = own_ping
	var locked: bool = view != null and view.locked
	# A selected player who left (or was moved by a refresh) is no longer selected.
	if _sel_slot >= 0:
		var held: LobbyState.Seat = view.seat_at(_sel_team, _sel_slot) if view != null else null
		if locked or held == null or held.occupant != LobbyState.Occupant.HUMAN \
				or (_sel_team == own_team and _sel_slot == my_slot):
			_deselect()
	var key: String = "%s|%d|%s|%s|%s|%s|%s:%d" % [own_team, my_slot, notice, own_name, _guest,
		locked, _sel_team, _sel_slot]
	key += "|palette%d" % ArtTheme.palette_revision
	if view != null:
		key += "|bots%d|map%d|blocked%d" % [view.bot_difficulty, view.map_index, int(view.start_blocked)]
		for seat: LobbyState.Seat in view.seats:
			key += "|%s:%d:%d:%d:%s:%d" % [seat.team, seat.slot, seat.occupant, int(seat.chosen), seat.name,
				seat.ping_ms]
	key += "|me%d" % own_ping
	if key == _members_shown:
		return
	_members_shown = key
	if own_team != _own_team:
		_set_rights(own_team)
	_member_note.text = notice
	_member_note.visible = notice != ""
	_start_note.visible = view != null and view.start_blocked
	_locked_note.visible = locked
	_lock.set_pressed_no_signal(locked)
	if view != null:
		var level: int = clampi(view.bot_difficulty, 0, MatchLevel.BOT_DIFFICULTIES.size() - 1)
		_difficulty.select(level)
		_difficulty_note.text = _difficulty.get_item_text(level)
		MainMenu.select_map(_map, view.map_index)
		_map_note.text = _map.get_item_text(_map.selected)
	_random.disabled = locked
	var selected: bool = _sel_slot >= 0
	_kick.visible = selected and not _guest
	if selected:
		var chosen_seat: LobbyState.Seat = view.seat_at(_sel_team, _sel_slot)
		_kick.text = Words.fill(&"lobby_kick", "Kick %s",
			[FamilyLineup.player_text("", chosen_seat.name, false, false)])
	var mine_picked: bool = false
	for team_id: StringName in _cards:
		var slots: Array[int] = []
		if view != null:
			for seat: LobbyState.Seat in view.seats:
				if seat.team == team_id:
					slots.append(seat.slot)
		slots.sort()
		var words: Array[String] = FamilyLineup.slot_words(team_id, slots.size())
		var colour: Color = ArtTheme.current().family_colours.get(team_id, UiTheme.GREY)
		var cards: Array = _cards[team_id]
		for i: int in cards.size():
			var card: Button = cards[i]
			card.visible = i < slots.size()
			if not card.visible:
				continue
			var seat: LobbyState.Seat = view.seat_at(team_id, slots[i])
			var member: FamilyMember = ArtTheme.current().member_of(team_id, seat.slot)
			var mine: bool = team_id == own_team and seat.slot == my_slot
			var role: String = words[i] if i < words.size() else "Member %d" % (i + 1)
			var state: Dictionary = seat_state(seat, team_id == own_team, mine, own_name, role)
			if mine and seat.chosen:
				mine_picked = true
			# PT11-7: the host may click another player's card (to select it) and,
			# with one selected, any card; nobody clicks anything while locked.
			var open: bool = state["open"]
			var is_selected: bool = selected and team_id == _sel_team and seat.slot == _sel_slot
			if not _guest and (selected or (seat.occupant == LobbyState.Occupant.HUMAN and not mine)):
				open = true
			if locked:
				open = false
			set_card(card, member.id if member != null else &"", colour,
				words[i] if i < words.size() else "Member %d" % (i + 1), state["who"],
				(mine and seat.chosen) or is_selected, mine, open,
				seat.occupant == LobbyState.Occupant.EMPTY, seat_ping(seat, mine, own_ping))
	_random.set_pressed_no_signal(not mine_picked)

## PT15-5: the ping tag in a seat card's corner: {text, colour}, text "" = none.
## A player's seat shows the host's round trip to them ("42 ms", coloured by
## `MatchLink.ping_band`); your own seat shows `own_ping` (a guest's to the host;
## the host passes -1, so the host's own seat shows nothing); a bot "BOT"; an
## empty seat, or a player nobody measured, nothing.
static func seat_ping(seat: LobbyState.Seat, mine: bool, own_ping: int) -> Dictionary:
	if seat.occupant == LobbyState.Occupant.BOT:
		return {"text": Words.say(&"ping_bot", "BOT"), "colour": UiTheme.GREY}
	if seat.occupant != LobbyState.Occupant.HUMAN:
		return {"text": "", "colour": UiTheme.GREY}
	var ms: int = own_ping if mine else seat.ping_ms
	if ms < 0:
		return {"text": "", "colour": UiTheme.GREY}
	return {"text": MatchLink.ping_text(ms), "colour": MatchLink.ping_colour(MatchLink.ping_band(ms))}

## What one seat card says and whether the player may click it (PT8-4): `who` is
## the holder by the one naming rule (PT18-1, `FamilyLineup.player_text`: "Sam",
## "Sam (you)", "<role> (bot)") or "Empty"; `open` is false on your own seat, on a
## member another player picked, and on any person's seat of the other family
## (players never swap across families).
static func seat_state(seat: LobbyState.Seat, own_family: bool, mine: bool, own_name: String,
		role: String = "") -> Dictionary:
	var who: String = Words.say(&"seat_empty", "Empty")
	var open: bool = true
	if mine:
		var shown: String = seat.name if seat.name != "" else own_name
		who = FamilyLineup.player_text(role, shown, true, false)
		open = not seat.chosen
	elif seat.occupant == LobbyState.Occupant.HUMAN:
		who = FamilyLineup.player_text(role, seat.name, false, false)
		open = own_family and not seat.chosen
	elif seat.occupant == LobbyState.Occupant.BOT:
		who = FamilyLineup.player_text(role, "", false, true)
	return {"who": who, "open": open}

# ---- the member card (PT8-4; also the menu's single player card) ----

## A clickable member card: a paper slab with the member's head icon
## (MatchHud.draw_head) in the family colour, the role word in the display font and
## who holds it in small text. Drawn over the button's own box; `set_card` says
## what it shows.
static func seat_card(node_name: String, size: Vector2 = CARD_SIZE) -> Button:
	var card: Button = Button.new()
	card.name = node_name
	card.custom_minimum_size = size
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_card_styles(card, false)
	card.draw.connect(func() -> void: _draw_card(card))
	return card

## What a card shows: `member_id` picks the head, `colour` is the family's,
## `picked` gives it the mustard edge (this player's chosen member), `mine` the
## cream edge on the head, `open` whether it can be clicked, `faded` an empty seat.
static func set_card(card: Button, member_id: StringName, colour: Color, role: String, who: String,
		picked: bool, mine: bool, open: bool, faded: bool, ping: Dictionary = {}) -> void:
	card.set_meta(&"seat", {"member": member_id, "colour": colour, "role": role, "who": who,
		"mine": mine, "faded": faded, "ping": ping})
	card.disabled = not open
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
	_card_styles(card, picked)
	card.queue_redraw()

static func _card_styles(card: Button, picked: bool) -> void:
	var edge: Color = UiTheme.MUSTARD if picked else UiTheme.CHARCOAL
	var fill: Color = Color(1.0, 0.93, 0.74) if picked else UiTheme.PAPER
	var width: int = 4 if picked else 2
	card.add_theme_stylebox_override("normal", _card_box(fill, edge, width))
	card.add_theme_stylebox_override("hover", _card_box(fill, UiTheme.MUSTARD, 4))
	card.add_theme_stylebox_override("pressed", _card_box(UiTheme.CREAM_DARK, UiTheme.MUSTARD_DARK, 4))
	card.add_theme_stylebox_override("hover_pressed", _card_box(UiTheme.CREAM_DARK, UiTheme.MUSTARD_DARK, 4))
	card.add_theme_stylebox_override("disabled", _card_box(fill if picked else UiTheme.CREAM_DARK,
		edge if picked else UiTheme.GREY, width))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func _card_box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(UiTheme.CORNER)
	box.anti_aliasing = true
	box.shadow_color = UiTheme.SHADOW_COLOUR
	box.shadow_size = 2
	box.shadow_offset = Vector2(0.0, 2.0)
	return box

static func _draw_card(card: Button) -> void:
	if not card.has_meta(&"seat"):
		return
	var shown: Dictionary = card.get_meta(&"seat")
	var size: Vector2 = card.size
	# Your own seat cannot be clicked either, but it is never drawn greyed.
	var locked: bool = card.disabled and not shown["mine"]
	var dim: bool = shown["faded"] or locked
	var alpha: float = 0.45 if shown["faded"] else (0.75 if locked else 1.0)
	var colour: Color = shown["colour"]
	var head: float = CARD_HEAD * size.y / CARD_SIZE.y
	MatchHud.draw_head(card, Vector2(size.x * 0.5, size.y * 0.36), head, shown["member"],
		Color(colour, alpha), alpha, shown["mine"])
	var display: Font = UiTheme.display_font()
	var body: Font = UiTheme.body_bold()
	var ink: Color = Color(UiTheme.CHARCOAL, 0.6 if dim else 1.0)
	card.draw_string(display, Vector2(4.0, size.y * 0.76), String(shown["role"]),
		HORIZONTAL_ALIGNMENT_CENTER, size.x - 8.0, 20, ink)
	var who: String = _fit(String(shown["who"]), body, 13, size.x - 10.0)
	card.draw_string(body, Vector2(5.0, size.y * 0.91), who, HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 10.0, 13, Color(UiTheme.CHARCOAL, 0.55 if dim else 0.8))
	# PT15-5: the ping tag, top right: a dot in the band's colour and the ms
	# beside it (the text is always there, so colour is never the only cue).
	var ping: Dictionary = shown.get("ping", {})
	var tag: String = String(ping.get("text", ""))
	if tag != "":
		var tag_colour: Color = ping.get("colour", UiTheme.GREY)
		var tag_w: float = body.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
		var right: float = size.x - 6.0
		card.draw_string(body, Vector2(right - tag_w, 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12,
			Color(UiTheme.CHARCOAL, 0.55 if dim else 0.85))
		card.draw_circle(Vector2(right - tag_w - 7.0, 11.5), 4.0, Color(tag_colour, alpha))

## `text` cut with "..." to fit `width` at `font_size`.
static func _fit(text: String, font: Font, font_size: int, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and font.get_string_size(cut + "...", HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			font_size).x > width:
		cut = cut.left(cut.length() - 1)
	return cut.strip_edges() + "..."

func close() -> void:
	visible = false

func is_open() -> bool:
	return visible
