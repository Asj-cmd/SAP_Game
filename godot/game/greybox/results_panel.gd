class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. A narrow strip of cream paper with torn edges, charcoal
## ink: the store line, "<NAME> WINS THE FEUD" (words.cfg; PT3-3: singular, one
## family) over a band in the winners' colour, then one block per family (name in
## its colour, raids won), one line per player ("Dad - Sam (you)") with what they
## stole, stashed, got busted, freed and walked (MatchTally), the award under it,
## the family total and a dashed rule. A footer line and a barcode, then the
## Another raid / Back to the street buttons below the paper. No confetti (D2).

signal play_again
signal main_menu

const CARD_WIDTH: float = 540.0
const NUMBER_WIDTH: float = 56.0
const METRES_WIDTH: float = 62.0
## Receipt paper: a warmer, flatter cream than the UI cards.
const PAPER: Color = Color(0.96, 0.94, 0.87)
const INK: Color = Color(0.16, 0.15, 0.14)
const INK_SOFT: Color = Color(0.16, 0.15, 0.14, 0.66)
const ROW_SIZE: int = 15
const AWARD_SIZE: int = 12
const TOOTH: float = 9.0

var _root: Control = null
var _title: Label = null
var _band: ColorRect = null
var _blocks: VBoxContainer = null
var _again: Button = null
var _wait: Label = null
var _digits: Font = null
var _digits_bold: Font = null
## What the receipt was last built from (show_for runs every frame).
var _shown_key: String = ""

func _ready() -> void:
	layer = 8
	visible = false
	_digits = _tabular(UiTheme.body_font())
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
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 4.0
	paper.add_theme_stylebox_override("panel", style)
	outer.add_child(paper)
	outer.add_child(_torn_edge(false))

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	paper.add_child(column)
	var store: Label = _text(Words.say(&"receipt_store", "CASH GRAB"), 22, true, INK)
	store.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(store)
	var sub: Label = _text(Words.say(&"receipt_sub", "Itemised feud. Keep for your records."),
		AWARD_SIZE, false, INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(sub)
	column.add_child(_dashed())
	_title = _text("", 30, true, INK)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_band = ColorRect.new()
	_band.custom_minimum_size = Vector2(0.0, 6.0)
	column.add_child(_band)
	_blocks = VBoxContainer.new()
	_blocks.add_theme_constant_override("separation", 1)
	column.add_child(_blocks)
	var thanks: Label = _text(Words.say(&"receipt_thanks", "THANK YOU FOR RAIDING"), ROW_SIZE, false, INK)
	thanks.add_theme_font_override("font", UiTheme.body_bold())
	thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(thanks)
	var small_print: Label = _text(Words.say(&"receipt_small_print",
		"No refunds. No returns. No hard feelings."), AWARD_SIZE, false, INK_SOFT)
	small_print.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(small_print)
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

## The body font with tabular (equal-width) digits, so the number columns line up.
static func _tabular(base: Font) -> Font:
	var made: FontVariation = FontVariation.new()
	made.base_font = base
	var server: TextServer = TextServerManager.get_primary_interface()
	made.opentype_features = {server.name_to_tag("tnum"): 1}
	return made

func _text(content: String, size: int, display: bool, colour: Color) -> Label:
	var made: Label = Label.new()
	made.text = content
	made.add_theme_font_override("font", UiTheme.display_font() if display else _digits)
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
	rule.custom_minimum_size = Vector2(0.0, 9.0)
	rule.draw.connect(func() -> void:
		var y: float = rule.size.y * 0.5
		rule.draw_dashed_line(Vector2(0.0, y), Vector2(rule.size.x, y), INK_SOFT, 1.5, 6.0))
	return rule

## A made-up barcode under the small print (a fixed pattern, decoration only).
func _barcode() -> Control:
	var code: Control = Control.new()
	code.custom_minimum_size = Vector2(0.0, 26.0)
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
				code.draw_rect(Rect2(x, 4.0, w, code.size.y - 6.0), INK)
			x += w)
	return code

## The match result line for a winner's team id: "<NAME> WINS THE FEUD" (words.cfg,
## PT6-7; PT3-3: the name is "<Name> Family", singular). An empty id is a drawn match.
static func title_for(winner: StringName) -> String:
	if winner == &"":
		return Words.say(&"results_drawn", "THE MATCH IS DRAWN")
	return Words.fill(&"results_won", "%s WINS THE MATCH", [FamilyNames.name_of(winner).to_upper()])

## Fills and shows the receipt from the confirmed world. `winner` overrides the
## world's winner (only the screen capture uses it, to show a result mid-match).
## `rosters` maps team id -> that family's "Dad - Sam (you)" lines in slot order
## (PT5-1); `tally` the per-player counts (PT6-10; none prints zeros).
func show_for(world: SimWorld, level: GreyBoxLevel, can_rematch: bool, winner: StringName = &"",
		rosters: Dictionary = {}, tally: MatchTally = null) -> void:
	var won: StringName = winner if winner != &"" else world.match_winner
	var colours: Dictionary[StringName, Color] = ArtTheme.current().family_colours
	_title.text = title_for(won)
	_band.color = colours.get(won, INK)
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
	var key: String = str([won, stats, rosters, world.round_wins])
	if visible and key == _shown_key:
		return
	_shown_key = key
	var awards: Dictionary = MatchTally.pick_awards(MatchTally.awards(), seats, stats)
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	for team: TeamDef in level.teams:
		var members: Array[int] = []
		for entity_id: int in seats:
			if world.get_entity(entity_id).team == team.id:
				members.append(entity_id)
		_add_family(world, team.id, members, rosters.get(team.id, []), stats, awards,
			colours.get(team.id, INK))
	if not visible:
		visible = true
		UiTheme.open_layer(self, _root)

## One family's block: name and raids won, the column heads, a line and an award
## per player, the total, a dashed rule.
func _add_family(world: SimWorld, team_id: StringName, members: Array[int], lines: Array,
		stats: Dictionary, awards: Dictionary, colour: Color) -> void:
	var head: HBoxContainer = HBoxContainer.new()
	var name_label: Label = _text(FamilyNames.name_of(team_id).to_upper(), 22, true, _ink(colour))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	head.add_child(name_label)
	head.add_child(_text(Words.fill(&"receipt_raids", "RAIDS %d", [world.round_wins_for(team_id)]),
		22, true, INK))
	_blocks.add_child(head)
	var heads: Array[String] = [
		Words.say(&"receipt_stolen", "TOOK"), Words.say(&"receipt_stashed", "STASH"),
		Words.say(&"receipt_caught", "BUSTED"), Words.say(&"receipt_rescues", "FREED"),
		Words.say(&"receipt_metres", "METRES")]
	_blocks.add_child(_row("", heads, AWARD_SIZE, INK_SOFT, false))
	var totals: Array[int] = [0, 0, 0, 0, 0]
	for i: int in members.size():
		var entity: SimEntity = world.get_entity(members[i])
		var who: String = str(lines[i]) if i < lines.size() else "Member %d" % (entity.slot + 1)
		var row: Dictionary = stats.get(members[i], {})
		var numbers: Array[String] = []
		for s: int in MatchTally.STATS.size():
			var value: int = int(row.get(MatchTally.STATS[s], 0))
			totals[s] += value
			numbers.append(str(value))
		_blocks.add_child(_row(who, numbers, ROW_SIZE, INK, false))
		var award: Dictionary = awards.get(members[i], {})
		if not award.is_empty():
			_blocks.add_child(_award_line(award))
	var total_words: Array[String] = []
	for value: int in totals:
		total_words.append(str(value))
	_blocks.add_child(_row(Words.say(&"receipt_total", "FAMILY TOTAL"), total_words, ROW_SIZE, INK, true))
	_blocks.add_child(_dashed())

## A receipt line: a label taking the spare width, then the five number columns.
func _row(label: String, cells: Array[String], size: int, colour: Color, bold: bool) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	# PT6-11 REDO: a gap between the number columns so no two heads touch.
	row.add_theme_constant_override("separation", 6)
	var who: Label = _text(label, size, false, colour)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if bold:
		who.add_theme_font_override("font", UiTheme.body_bold())
	row.add_child(who)
	for i: int in cells.size():
		var cell: Label = _text(cells[i], size, false, colour)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.custom_minimum_size = Vector2(METRES_WIDTH if i == cells.size() - 1 else NUMBER_WIDTH, 0.0)
		if bold:
			if _digits_bold == null:
				_digits_bold = _tabular(UiTheme.body_bold())
			cell.add_theme_font_override("font", _digits_bold)
		row.add_child(cell)
	return row

## "  STICKY FINGERS  Took what wasn't nailed down." under a player's line.
func _award_line(award: Dictionary) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var indent: Control = Control.new()
	indent.custom_minimum_size = Vector2(10.0, 0.0)
	line.add_child(indent)
	var named: Label = _text(str(award.get(&"name", "")).to_upper(), AWARD_SIZE, false, INK)
	named.add_theme_font_override("font", UiTheme.body_bold())
	line.add_child(named)
	var dry: Label = _text(str(award.get(&"line", "")), AWARD_SIZE, false, INK_SOFT)
	dry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dry.clip_text = true
	dry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(dry)
	return line

## A family colour darkened enough to read as text on the paper.
static func _ink(colour: Color) -> Color:
	return colour.darkened(0.25)

func hide_panel() -> void:
	visible = false
