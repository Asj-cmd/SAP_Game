class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. PT7-3: a simpler one. PT8-3: a plain bill. PT11-6: in a
## real bill's order, the total at the bottom. A narrow strip of cream paper with
## torn edges, charcoal ink, top to bottom (`bill_lines`):
##   the shop header: CASH GRAB in the display font, a small line with this
##   machine's date and time and the raid count, a dashed rule;
##   one block per family: its name (PT10-8: capitalised), in its colour; four line
##   items with plain numbers (PT9-3: raids won, busts made, times busted,
##   rescues) and its MVP line (PT10-8);
##   a dashed rule, one line per raid (who won it and by how many bundles);
##   a dashed rule, a bold TOTAL line per family (bundles banked across the feud);
##   "WINNER: <family>" in the winner's colour, the last line; then a barcode.
## The Another raid / Back to the street buttons sit below the paper. No stamp
## (PT11-6 replaces PT10-8's stamp: the winner shows once, at the bottom), no
## awards, no player lines, no closing joke: `title_for`, the PT7-3 closing-line
## functions and `content/receipt_lines.cfg` stay, unused by the card. No confetti (D2).

signal play_again
signal main_menu

const CARD_WIDTH: float = 560.0
## Receipt paper: a warmer, flatter cream than the UI cards.
const PAPER: Color = Color(0.96, 0.94, 0.87)
const INK: Color = Color(0.16, 0.15, 0.14)
const INK_SOFT: Color = Color(0.16, 0.15, 0.14, 0.66)
const ROW_SIZE: int = 18
const HEAD_SIZE: int = 24
const TOOTH: float = 9.0

## The bill's line items (PT9-3), in order: the row id, the words.cfg key and its
## fallback. How each is counted is in `bill_lines`.
const BILL_ITEMS: Array[Array] = [
	[&"raids", &"bill_raids", "Raids won"],
	[&"busts_made", &"bill_busts_made", "Busts made"],
	[&"busted", &"bill_busted", "Times busted"],
	[&"rescues", &"bill_rescues", "Rescues"],
]
## Row kinds `bill_lines` returns.
const ROW_HEADER: StringName = &"header"
const ROW_ITEM: StringName = &"item"
## PT10-8: a family's MVP, a dashed rule, one line per raid.
const ROW_MVP: StringName = &"mvp"
const ROW_RULE: StringName = &"rule"
const ROW_RAID: StringName = &"raid"
## PT11-6: the shop header (label the shop name, note the date/time and raid
## count), a family's TOTAL (value its bundles) and the WINNER line, the last row.
const ROW_SHOP: StringName = &"shop"
const ROW_TOTAL: StringName = &"total"
const ROW_WINNER: StringName = &"winner"
const SHOP_SIZE: int = 30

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
var _blocks: VBoxContainer = null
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
	# PT11-6: no stamp and no band; the shop header is the first of the bill's rows.
	_blocks = VBoxContainer.new()
	_blocks.add_theme_constant_override("separation", 4)
	column.add_child(_blocks)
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

## The bill's rows (PT9-3), a pure function so the test needs no UI. Per family in
## `order`: a header (its display name as typed, `team`), then the four BILL_ITEMS:
## raids won (`raids[team]`, the world's round wins; missing is 0), busts made (the
## `caught` count summed over every OTHER family's members: with two families that
## is exactly the seizures this family made), times busted (`caught` over its own
## members) and rescues (`rescues` over its own members). `members[team]` lists
## entity ids; `stats` maps an entity id to its MatchTally counts (a missing player
## or count is 0). PT10-8: after the four, the family's MVP (MatchTally.pick_mvp by
## `weights`, empty = MatchTally.mvp_weights()): "MVP · <name>" with the counts
## that score as its note; `names` maps an entity id to how the player is named
## ("Mom - Ana"; missing: "Member n"); no row when nobody scored. Then, if any raid
## ended (`raid_list`, MatchTally.raids()), a rule row and one row per raid
## (`raid_text`). Each row is {kind, label, value, note, team}; value is -1 where
## the row has no number, note "" where it has no right-hand text.
## PT11-6: first a shop-header row (the shop name, `meta` as its note: the date,
## time and raid count, `meta_text`); last a rule, one TOTAL row per family in
## `order` ("TOTAL · <family>", value and note its bundles: `banked[team]` summed
## over every ended raid in `raid_list`, drawn ones included, an entry without
## `banked` counting 0) and the WINNER row naming `winner` ("" a drawn match).
static func bill_lines(order: Array[StringName], members: Dictionary, stats: Dictionary,
		raids: Dictionary, raid_list: Array = [], names: Dictionary = {},
		weights: Dictionary[StringName, int] = {}, meta: String = "",
		winner: StringName = &"") -> Array[Dictionary]:
	var scoring: Dictionary[StringName, int] = weights if not weights.is_empty() else MatchTally.mvp_weights()
	var caught: Dictionary = {}
	var rescues: Dictionary = {}
	for team: StringName in order:
		caught[team] = _sum_stat(members.get(team, []), stats, &"caught")
		rescues[team] = _sum_stat(members.get(team, []), stats, &"rescues")
	var rows: Array[Dictionary] = []
	rows.append(_row(ROW_SHOP, Words.say(&"receipt_shop", "CASH GRAB"), -1, meta, &""))
	for team: StringName in order:
		rows.append(_row(ROW_HEADER, FamilyNames.name_of(team), -1, "", team))
		var busts_made: int = 0
		for other: StringName in order:
			if other != team:
				busts_made += int(caught[other])
		var values: Dictionary = {&"raids": int(raids.get(team, 0)), &"busts_made": busts_made,
			&"busted": int(caught[team]), &"rescues": int(rescues[team])}
		for item: Array in BILL_ITEMS:
			rows.append(_row(ROW_ITEM, Words.say(item[1], item[2]), values[item[0]], "", team))
		var family: Array = members.get(team, [])
		var mvp: int = MatchTally.pick_mvp(scoring, family, stats)
		if mvp != SimEntity.NO_ENTITY:
			var who: String = str(names.get(mvp, "Member %d" % (family.find(mvp) + 1)))
			rows.append(_row(ROW_MVP, Words.fill(&"bill_mvp", "MVP · %s", [who]), -1,
				mvp_note(stats.get(mvp, {}), scoring), team))
	if not raid_list.is_empty():
		rows.append(_row(ROW_RULE, "", -1, "", &""))
		for entry: Dictionary in raid_list:
			var text: PackedStringArray = raid_text(entry)
			rows.append(_row(ROW_RAID, text[0], int(entry.get(&"margin", 0)), text[1],
				entry.get(&"winner", &"")))
	rows.append(_row(ROW_RULE, "", -1, "", &""))
	for team: StringName in order:
		var bundles: int = 0
		for entry: Dictionary in raid_list:
			bundles += int((entry.get(&"banked", {}) as Dictionary).get(team, 0))
		var value: String = Words.say(&"bill_total_value_one", "1 bundle") if bundles == 1 \
			else Words.fill(&"bill_total_value", "%d bundles", [bundles])
		rows.append(_row(ROW_TOTAL, "%s · %s" % [Words.say(&"bill_total", "TOTAL"), FamilyNames.name_of(team)],
			bundles, value, team))
	var last: String = Words.say(&"bill_drawn", "DRAWN") if winner == &"" \
		else Words.fill(&"bill_winner", "WINNER: %s", [FamilyNames.name_of(winner)])
	rows.append(_row(ROW_WINNER, last, -1, "", winner))
	return rows

## The shop header's small line: "06 Dec 2026 · 18:42 · 3 raids" from a
## Time datetime dict (this machine's clock, to the minute) and the raids played.
static func meta_text(when: Dictionary, raid_count: int) -> String:
	const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep",
		"Oct", "Nov", "Dec"]
	var month: int = clampi(int(when.get("month", 1)), 1, 12)
	var stamp: String = "%02d %s %d · %02d:%02d" % [int(when.get("day", 1)), MONTHS[month - 1],
		int(when.get("year", 2026)), int(when.get("hour", 0)), int(when.get("minute", 0))]
	if raid_count == 1:
		return Words.fill(&"receipt_meta_one", "%s · 1 raid", [stamp])
	return Words.fill(&"receipt_meta", "%s · %d raids", [stamp, raid_count])

static func _row(kind: StringName, label: String, value: int, note: String, team: StringName) -> Dictionary:
	return {&"kind": kind, &"label": label, &"value": value, &"note": note, &"team": team}

## The MVP's counts that score under `weights`, in its order, those above 0:
## "2 busts · 1 rescue · 3 bundles moved" (words.cfg `mvp_<stat>` / `_one`).
static func mvp_note(counts: Dictionary, weights: Dictionary[StringName, int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for stat: StringName in weights:
		var n: int = int(counts.get(stat, 0))
		if n == 1:
			parts.append(Words.say(StringName("mvp_%s_one" % stat), "1 %s" % stat))
		elif n > 1:
			parts.append(Words.fill(StringName("mvp_%s" % stat), "%d " + String(stat), [n]))
	return " · ".join(parts)

## One raid line, [left, right]: "Raid 1 · Patel Family", "by 3 bundles"; a
## drawn raid "Raid 2 · Drawn", "replayed" (a draw is played again at its number).
static func raid_text(entry: Dictionary) -> PackedStringArray:
	var number: int = int(entry.get(&"raid", 0))
	var winner: StringName = entry.get(&"winner", &"")
	if winner == &"":
		return PackedStringArray([Words.fill(&"bill_raid_draw", "Raid %d · Drawn", [number]),
			Words.say(&"bill_replayed", "replayed")])
	var margin: int = int(entry.get(&"margin", 0))
	var by: String = Words.say(&"bill_margin_one", "by 1 bundle") if margin == 1 \
		else Words.fill(&"bill_margin", "by %d bundles", [margin])
	return PackedStringArray([Words.fill(&"bill_raid", "Raid %d · %s", [number, FamilyNames.name_of(winner)]), by])

## One MatchTally count summed over `entity_ids` (a missing player or count is 0).
static func _sum_stat(entity_ids: Array, stats: Dictionary, stat: StringName) -> int:
	var total: int = 0
	for entity_id: int in entity_ids:
		total += int((stats.get(entity_id, {}) as Dictionary).get(stat, 0))
	return total

## Fills and shows the bill from the confirmed world. `winner` overrides the
## world's winner (only the screen capture uses it, to show a result mid-match).
## `tally` the per-player counts (PT6-10; none prints zeros) and the raids.
## `rosters` (team id -> the lineup's player lines in slot order) name the MVPs
## (PT10-8). `_seed_value` fed the PT7-3 closing line; the bill does not use it.
func show_for(world: SimWorld, level: GreyBoxLevel, can_rematch: bool, winner: StringName = &"",
		rosters: Dictionary = {}, tally: MatchTally = null, _seed_value: int = 0) -> void:
	var won: StringName = winner if winner != &"" else world.match_winner
	var colours: Dictionary[StringName, Color] = ArtTheme.current().family_colours
	var order: Array[StringName] = []
	for team: TeamDef in level.teams:
		order.append(team.id)
	var seats: Array[int] = MatchTally.seat_order(world, order)
	var counted: MatchTally = tally if tally != null else MatchTally.new()
	var stats: Dictionary = {}
	var members: Dictionary = {}
	for entity_id: int in seats:
		stats[entity_id] = counted.stats_of(entity_id)
		var team_id: StringName = world.get_entity(entity_id).team
		if not members.has(team_id):
			members[team_id] = []
		(members[team_id] as Array).append(entity_id)
	_again.visible = can_rematch
	_wait.visible = not can_rematch
	# Called every frame while the feud is over: rebuild only when something shown changed.
	var raids: Dictionary = {}
	for team_id: StringName in order:
		raids[team_id] = world.round_wins_for(team_id)
	var names: Dictionary = {}
	for team_id: StringName in members:
		var lines: Array = rosters.get(team_id, [])
		var words: Array[String] = FamilyLineup.slot_words(team_id, (members[team_id] as Array).size())
		for i: int in (members[team_id] as Array).size():
			names[members[team_id][i]] = str(lines[i]) if i < lines.size() else words[i]
	var raid_list: Array[Dictionary] = counted.raids()
	var meta: String = meta_text(Time.get_datetime_dict_from_system(), raid_list.size())
	var rows: Array[Dictionary] = bill_lines(order, members, stats, raids, raid_list, names, {}, meta, won)
	var key: String = str(rows)
	if visible and key == _shown_key:
		return
	_shown_key = key
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	for row: Dictionary in rows:
		_add_row(row, colours)
	if not visible:
		visible = true
		UiTheme.open_layer(self, _root)

## One bill row on the paper. A header: the family name, in its colour, in the
## display font. An item: label left, plain number right-aligned. An MVP or raid
## line: label left (cut short with "…" if it must be), its note right-aligned,
## the MVP in soft ink. A rule: a dashed line. PT11-6: the shop header (the name
## centred in the display font, the date line small under it, a dashed rule); a
## TOTAL in bold, in the family's colour; the WINNER line in the display font, in
## the winner's colour.
func _add_row(row: Dictionary, colours: Dictionary[StringName, Color]) -> void:
	var kind: StringName = row[&"kind"]
	var label: String = str(row[&"label"])
	if kind == ROW_SHOP:
		var shop: Label = _text(label, SHOP_SIZE, true, INK)
		shop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(shop)
		var meta: Label = _text(str(row[&"note"]), ROW_SIZE - 3, false, INK_SOFT)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(meta)
		_blocks.add_child(_dashed())
	elif kind == ROW_TOTAL:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var ink: Color = _ink(colours.get(row[&"team"], INK))
		var named: Label = _text(label, ROW_SIZE, false, ink)
		named.add_theme_font_override("font", UiTheme.body_bold())
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.clip_text = true
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(named)
		var value: Label = _text(str(row[&"note"]), ROW_SIZE, false, ink)
		value.add_theme_font_override("font", UiTheme.body_bold())
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		_blocks.add_child(line)
	elif kind == ROW_WINNER:
		var top: Control = Control.new()
		top.custom_minimum_size = Vector2(0.0, 4.0)
		_blocks.add_child(top)
		var last: Label = _text(label, HEAD_SIZE, true, _ink(colours.get(row[&"team"], INK)))
		last.clip_text = true
		last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_blocks.add_child(last)
	elif kind == ROW_HEADER:
		var top: Control = Control.new()
		top.custom_minimum_size = Vector2(0.0, 6.0)
		_blocks.add_child(top)
		var name_label: Label = _text(label, HEAD_SIZE, true, _ink(colours.get(row[&"team"], INK)))
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_blocks.add_child(name_label)
	elif kind == ROW_ITEM:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var named: Label = _text(label, ROW_SIZE, false, INK)
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(named)
		var number: Label = _text(str(row[&"value"]), ROW_SIZE, false, INK)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		number.custom_minimum_size = Vector2(60.0, 0.0)
		line.add_child(number)
		_blocks.add_child(line)
	elif kind == ROW_MVP or kind == ROW_RAID:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var ink: Color = INK
		if kind == ROW_RAID and row[&"team"] != &"":
			ink = _ink(colours.get(row[&"team"], INK))
		var named: Label = _text(label, ROW_SIZE, false, ink)
		if kind == ROW_MVP:
			named.add_theme_font_override("font", UiTheme.body_bold())
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.clip_text = true
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(named)
		var note: Label = _text(str(row[&"note"]), ROW_SIZE - 2 if kind == ROW_MVP else ROW_SIZE, false,
			INK_SOFT if kind == ROW_MVP else INK)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(note)
		_blocks.add_child(line)
	else:
		_blocks.add_child(_dashed())

## A family colour darkened enough to read as text on the paper.
static func _ink(colour: Color) -> Color:
	return colour.darkened(0.25)

func hide_panel() -> void:
	visible = false
