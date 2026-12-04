class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. PT7-3: a simpler one. A narrow strip of cream paper
## with torn edges, charcoal ink: "<NAME> WIN THE FEUD" (words.cfg; PT7-1: a family
## name is plural) over a band in the winners' colour, then one block per family:
## its name in its colour and "<n> BUNDLES" (what its players stashed over the
## feud), one line per player ("Dad - Sam (you)") with their award's name on the
## right, a dashed rule. One closing line from `content/receipt_lines.cfg` (the
## host's seed, so every machine prints the same), a barcode, then the
## Another raid / Back to the street buttons below the paper. No confetti (D2).

signal play_again
signal main_menu

const CARD_WIDTH: float = 560.0
## Receipt paper: a warmer, flatter cream than the UI cards.
const PAPER: Color = Color(0.96, 0.94, 0.87)
const INK: Color = Color(0.16, 0.15, 0.14)
const INK_SOFT: Color = Color(0.16, 0.15, 0.14, 0.66)
const ROW_SIZE: int = 18
const HEAD_SIZE: int = 24
const CLOSING_SIZE: int = 16
const TOOTH: float = 9.0

## The closing lines (PT7-3): `[lines]`, one per line, `{winner}` / `{loser}`
## the families' display names. A missing or empty file uses BUILT_IN_LINES.
const LINES_PATH: String = "res://content/receipt_lines.cfg"
## Mixed into the host's title seed so the receipt's pick is not tied to the end
## sequence's (EndSequence.SEED_MIX) or the lineup's.
const RECEIPT_MIX: int = 0x2EC317
const BUILT_IN_LINES: Array[String] = [
	"The {loser} have asked for an itemised breakdown. This is it.",
	"The {winner} have put this receipt on the fridge.",
	"The {loser} have filed a complaint with the HOA. It was laminated.",
	"The {winner} will be expensing the ladder.",
	"Paid in full by the {loser}. Reluctantly.",
	"The {loser} have changed the locks. Too late.",
	"The {winner} would like it known they always believed in themselves.",
	"The {loser} started a group chat about it. The {winner} are in it.",
	"The {winner} have already spent it on lawn ornaments.",
	"The {loser} are telling the neighbours it was a fire drill.",
	"Customer copy. The {loser} kept theirs as evidence.",
	"The {loser} have been invited to the {winner}'s barbecue. They will not be going.",
	"Returns are not accepted. The {loser} asked twice.",
	"The {winner} have started saying \"old money\".",
]

static var _lines: PackedStringArray = PackedStringArray()
static var _lines_loaded: bool = false

var _root: Control = null
var _title: Label = null
var _band: ColorRect = null
var _blocks: VBoxContainer = null
var _closing: Label = null
var _again: Button = null
var _wait: Label = null
## What the receipt was last built from (show_for runs every frame).
var _shown_key: String = ""

func _ready() -> void:
	layer = 8
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.current()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var shade: ColorRect = UiTheme.shade()
	shade.color.a = 0.62  # PT6-11 REDO: the world behind the paper a little darker (was 0.45)
	_root.add_child(shade)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	outer.add_theme_constant_override("separation", 0)
	centre.add_child(outer)

	outer.add_child(_torn_edge(true))
	var paper: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.content_margin_left = 30.0
	style.content_margin_right = 30.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 6.0
	paper.add_theme_stylebox_override("panel", style)
	outer.add_child(paper)
	outer.add_child(_torn_edge(false))

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	paper.add_child(column)
	_title = _text("", 30, true, INK)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_band = ColorRect.new()
	_band.custom_minimum_size = Vector2(0.0, 6.0)
	column.add_child(_band)
	_blocks = VBoxContainer.new()
	_blocks.add_theme_constant_override("separation", 4)
	column.add_child(_blocks)
	_closing = _text("", CLOSING_SIZE, false, INK)
	_closing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_closing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_closing.custom_minimum_size = Vector2(CARD_WIDTH - 60.0, 0.0)
	column.add_child(_closing)
	column.add_child(_barcode())

	# Buttons below the paper, the main one first, equal widths.
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 12.0)
	outer.add_child(gap)
	outer.add_child(buttons)
	_again = Button.new()
	_again.text = Words.say(&"play_again", "Play again")
	_again.custom_minimum_size = Vector2(0.0, 46.0)
	_again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_again.pressed.connect(func() -> void: play_again.emit())
	buttons.add_child(_again)
	_wait = Label.new()
	_wait.text = Words.say(&"waiting_host", "Waiting for the host")
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wait.theme_type_variation = UiTheme.HUD
	buttons.add_child(_wait)
	var menu: Button = Button.new()
	menu.text = Words.say(&"main_menu", "Main menu")
	menu.custom_minimum_size = Vector2(0.0, 46.0)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.pressed.connect(func() -> void: main_menu.emit())
	buttons.add_child(menu)
	UiTheme.animate_buttons(_root)

func _text(content: String, size: int, display: bool, colour: Color) -> Label:
	var made: Label = Label.new()
	made.text = content
	made.add_theme_font_override("font", UiTheme.display_font() if display else UiTheme.body_font())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", colour)
	return made

## A strip of paper teeth: the torn top (`top`) or bottom of the receipt.
func _torn_edge(top: bool) -> Control:
	var edge: Control = Control.new()
	edge.custom_minimum_size = Vector2(CARD_WIDTH, TOOTH)
	edge.draw.connect(func() -> void:
		var width: float = edge.size.x
		var points: PackedVector2Array = PackedVector2Array()
		var flat: float = TOOTH if top else 0.0
		var tip: float = 0.0 if top else TOOTH
		points.append(Vector2(0.0, flat))
		var x: float = 0.0
		while x < width:
			points.append(Vector2(minf(x + TOOTH * 0.5, width), tip))
			points.append(Vector2(minf(x + TOOTH, width), flat))
			x += TOOTH
		edge.draw_colored_polygon(points, PAPER))
	return edge

## A dashed rule across the paper.
func _dashed() -> Control:
	var rule: Control = Control.new()
	rule.custom_minimum_size = Vector2(0.0, 12.0)
	rule.draw.connect(func() -> void:
		var y: float = rule.size.y * 0.5
		rule.draw_dashed_line(Vector2(0.0, y), Vector2(rule.size.x, y), INK_SOFT, 1.5, 6.0))
	return rule

## A made-up barcode at the foot of the paper (a fixed pattern, decoration only).
func _barcode() -> Control:
	var code: Control = Control.new()
	code.custom_minimum_size = Vector2(0.0, 30.0)
	code.draw.connect(func() -> void:
		var widths: Array[int] = [2, 1, 1, 3, 1, 2, 1, 1, 2, 3, 1, 1, 2, 1, 3, 2, 1, 1, 1, 2,
			3, 1, 2, 1, 1, 3, 1, 2, 2, 1, 1, 1, 3, 2, 1, 2, 1, 1, 2, 1]
		var total: float = 0.0
		for w: int in widths:
			total += w * 2.0
		var x: float = (code.size.x - total) * 0.5
		for i: int in widths.size():
			var w: float = widths[i] * 2.0
			if i % 2 == 0:
				code.draw_rect(Rect2(x, 8.0, w, code.size.y - 10.0), INK)
			x += w)
	return code

## The match result line for a winner's team id: "<NAME> WIN THE FEUD" (words.cfg,
## PT6-7; PT7-1: a family name is plural). An empty id is a drawn match.
static func title_for(winner: StringName) -> String:
	if winner == &"":
		return Words.say(&"results_drawn", "THE MATCH IS DRAWN")
	return Words.fill(&"results_won", "%s WIN THE MATCH", [FamilyNames.name_of(winner).to_upper()])

## The closing lines read once from LINES_PATH (BUILT_IN_LINES if missing or empty).
static func closing_lines() -> PackedStringArray:
	if not _lines_loaded:
		_lines_loaded = true
		var text: String = ""
		if FileAccess.file_exists(LINES_PATH):
			text = FileAccess.get_file_as_string(LINES_PATH)
		_lines = parse_lines(text)
	return _lines

## Parses the closing-lines file: the lines under `[lines]`, trimmed; `#` comments,
## blank lines and other sections skipped. None found gives BUILT_IN_LINES.
static func parse_lines(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var section: String = ""
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = line.substr(1, line.length() - 2).strip_edges()
			continue
		if section == "lines":
			found.append(line)
	return PackedStringArray(BUILT_IN_LINES) if found.is_empty() else found

## The receipt's closing line: one of `lines` drawn by `seed_value` (the host's
## title seed, so every machine prints the same), the names filled in as given.
static func closing_line(lines: PackedStringArray, seed_value: int, winner_name: String,
		loser_name: String) -> String:
	var pool: PackedStringArray = lines if not lines.is_empty() else PackedStringArray(BUILT_IN_LINES)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value ^ RECEIPT_MIX
	var picked: String = pool[rng.randi_range(0, pool.size() - 1)]
	return picked.replace("{winner}", winner_name).replace("{loser}", loser_name)

## Fills and shows the receipt from the confirmed world. `winner` overrides the
## world's winner (only the screen capture uses it, to show a result mid-match).
## `rosters` maps team id -> that family's "Dad - Sam (you)" lines in slot order
## (PT5-1); `tally` the per-player counts (PT6-10; none prints zeros); `seed_value`
## the host's title seed for the closing line (PT7-3).
func show_for(world: SimWorld, level: GreyBoxLevel, can_rematch: bool, winner: StringName = &"",
		rosters: Dictionary = {}, tally: MatchTally = null, seed_value: int = 0) -> void:
	var won: StringName = winner if winner != &"" else world.match_winner
	var colours: Dictionary[StringName, Color] = ArtTheme.current().family_colours
	var order: Array[StringName] = []
	for team: TeamDef in level.teams:
		order.append(team.id)
	var seats: Array[int] = MatchTally.seat_order(world, order)
	var counted: MatchTally = tally if tally != null else MatchTally.new()
	var stats: Dictionary = {}
	for entity_id: int in seats:
		stats[entity_id] = counted.stats_of(entity_id)
	_again.visible = can_rematch
	_wait.visible = not can_rematch
	# Called every frame while the feud is over: rebuild only when something shown changed.
	var key: String = str([won, stats, rosters, seed_value])
	if visible and key == _shown_key:
		return
	_shown_key = key
	_title.text = title_for(won)
	_band.color = colours.get(won, INK)
	var awards: Dictionary = MatchTally.pick_awards(MatchTally.awards(), seats, stats)
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	var lost: StringName = &""
	for team: TeamDef in level.teams:
		if team.id != won:
			lost = team.id
		var members: Array[int] = []
		for entity_id: int in seats:
			if world.get_entity(entity_id).team == team.id:
				members.append(entity_id)
		_add_family(world, team.id, members, rosters.get(team.id, []), stats, awards,
			colours.get(team.id, INK))
	if won == &"" or lost == &"":
		_closing.text = Words.say(&"receipt_draw_line",
			"Nobody won. Both families have been asked to keep the noise down.")
	else:
		_closing.text = closing_line(closing_lines(), seed_value, FamilyNames.name_of(won),
			FamilyNames.name_of(lost))
	if not visible:
		visible = true
		UiTheme.open_layer(self, _root)

## One family's block: its name and the bundles its players stashed over the feud,
## one line per player (who on the left, the award's name on the right), a dashed rule.
func _add_family(world: SimWorld, team_id: StringName, members: Array[int], lines: Array,
		stats: Dictionary, awards: Dictionary, colour: Color) -> void:
	var stashed: int = 0
	for entity_id: int in members:
		stashed += int((stats.get(entity_id, {}) as Dictionary).get(&"stashed", 0))
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var name_label: Label = _text(FamilyNames.name_of(team_id).to_upper(), HEAD_SIZE, true, _ink(colour))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(name_label)
	head.add_child(_text(Words.fill(&"receipt_bundles", "%d BUNDLES", [stashed]), HEAD_SIZE, true, INK))
	_blocks.add_child(head)
	for i: int in members.size():
		var entity: SimEntity = world.get_entity(members[i])
		var who: String = str(lines[i]) if i < lines.size() else "Member %d" % (entity.slot + 1)
		var award: Dictionary = awards.get(members[i], {})
		_blocks.add_child(_player_line(who, str(award.get(&"name", "")).to_upper()))
	_blocks.add_child(_dashed())

## "Dad - Sam (you)" on the left, "STICKY FINGERS" right-aligned on the same line.
func _player_line(who: String, award: String) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var named: Label = _text(who, ROW_SIZE, false, INK)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(named)
	var prize: Label = _text(award, ROW_SIZE, false, INK)
	prize.add_theme_font_override("font", UiTheme.body_bold())
	prize.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(prize)
	return line

## A family colour darkened enough to read as text on the paper.
static func _ink(colour: Color) -> Color:
	return colour.darkened(0.25)

func hide_panel() -> void:
	visible = false
