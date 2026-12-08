class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. PT7-3: a simpler one. PT8-3: a plain bill. PT11-6: in a
## real bill's order. PT12-3: a printing bill, split in two.
##   Right, the receipt (`receipt_rows`): a narrow strip of cream paper with torn
##   edges, charcoal ink: CASH GRAB and this machine's date line, a dashed rule,
##   one line per raid ("Raid 1 · Patel Family", the winner's banked bundles at
##   that raid's end; a drawn raid both families' "3–3"), a dashed rule, a bold
##   TOTAL line per family (bundles banked across the feud), the red WINNER stamp
##   at an angle ("DRAWN" for a level feud), then a barcode. The Another raid /
##   Back to the street buttons sit below the paper.
##   Left, one stats card per family (`stat_cards`): its name in its colour, busts
##   made, times busted, rescues and its MVP.
## It prints (`print_steps`, `state_at`): the paper slides up, each raid line prints
## in turn with its number counting up and a till bell, the TOTALs count up, the
## stamp thumps down, the cards fade in. Space skips to the finished state; the
## buttons take no focus until then, so that Space can never press one.
## No awards, no player lines, no closing joke: `title_for`, the PT7-3 closing-line
## functions and `content/receipt_lines.cfg` stay, unused by the card. No confetti (D2).

signal play_again
signal main_menu
## A placeless sound to play (GameAudio.play_flat): &"till" or &"stamp".
signal sound(event: StringName)

const CARD_WIDTH: float = 520.0
## Where the receipt's and the cards' centres sit, as a share of the screen width.
const RECEIPT_CENTRE: float = 0.62
const STATS_WIDTH: float = 360.0
const STATS_CENTRE: float = 0.26
## Receipt paper: a warmer, flatter cream than the UI cards.
const PAPER: Color = Color(0.96, 0.94, 0.87)
const INK: Color = Color(0.16, 0.15, 0.14)
const INK_SOFT: Color = Color(0.16, 0.15, 0.14, 0.66)
const ROW_SIZE: int = 18
const HEAD_SIZE: int = 24
const TOOTH: float = 9.0
const SHOP_SIZE: int = 30
const STAMP_SIZE: int = 30
const STAMP_WIDTH: float = 380.0
const STAMP_TILT_DEG: float = -10.0

## The timeline (PT12-3, presentation constants). Seconds.
const PAPER_SECONDS: float = 0.5
const RAID_GAP_SECONDS: float = 0.6
const RAID_COUNT_SECONDS: float = 0.4
const TOTAL_SECONDS: float = 0.8
const STAMP_PAUSE_SECONDS: float = 0.3
const STAMP_SECONDS: float = 0.2
const CARDS_PAUSE_SECONDS: float = 0.3
const CARDS_SECONDS: float = 0.4
## The stamp lands from this scale to 1.
const STAMP_FROM_SCALE: float = 1.6

## Step kinds `print_steps` returns, in this order.
const STEP_PAPER: StringName = &"paper"
const STEP_RAID: StringName = &"raid"
const STEP_TOTAL: StringName = &"total"
const STEP_STAMP: StringName = &"stamp"
const STEP_CARDS: StringName = &"cards"
const STEP_DONE: StringName = &"done"

## Row kinds `receipt_rows` returns.
const ROW_SHOP: StringName = &"shop"
const ROW_RULE: StringName = &"rule"
const ROW_RAID: StringName = &"raid"
const ROW_TOTAL: StringName = &"total"
const ROW_STAMP: StringName = &"stamp"

## A stats card's rows (PT12-3, from PT9-3's bill items), in order: the row id,
## the words.cfg key and its fallback. Then the MVP row.
const CARD_ITEMS: Array[Array] = [
	[&"busts_made", &"bill_busts_made", "Busts made"],
	[&"busted", &"bill_busted", "Times busted"],
	[&"rescues", &"bill_rescues", "Rescues"],
]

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

## Debug only (`--capture-screen=results`): raids to print when the tally has none,
## so a capture over a mid-match world still shows raid lines.
var capture_raids: Array[Dictionary] = []

var _root: Control = null
var _receipt: VBoxContainer = null
var _blocks: VBoxContainer = null
var _cards: VBoxContainer = null
## The buttons' row, hidden until the stamp has landed (PT12-0 REDO).
var _buttons: HBoxContainer = null
var _again: Button = null
var _menu: Button = null
var _wait: Label = null
## What the screen was last built from (show_for runs every frame).
var _shown_key: String = ""
## The built rows, for the timeline: raid / total row nodes and their values.
var _raid_nodes: Array[Control] = []
var _raid_values: Array[Label] = []
var _raid_rows: Array[Dictionary] = []
var _total_nodes: Array[Control] = []
var _total_values: Array[Label] = []
var _total_rows: Array[Dictionary] = []
var _stamp_holder: Control = null
## Every receipt row as built and its node (null for the shop header), for `row_alphas`.
var _rows: Array[Dictionary] = []
var _row_nodes: Array[Control] = []
var _card_nodes: Array[Control] = []
## The timeline: its steps, the time into it, and a frozen time (capture only, -1 none).
var _steps: Array[Dictionary] = []
var _elapsed: float = 0.0
var _frozen: float = -1.0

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

	_receipt = _column(RECEIPT_CENTRE, CARD_WIDTH, 0)
	_receipt.add_child(_torn_edge(true))
	var paper: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.content_margin_left = 30.0
	style.content_margin_right = 30.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 6.0
	paper.add_theme_stylebox_override("panel", style)
	_receipt.add_child(paper)
	_receipt.add_child(_torn_edge(false))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	paper.add_child(column)
	_blocks = VBoxContainer.new()
	_blocks.add_theme_constant_override("separation", 4)
	column.add_child(_blocks)
	column.add_child(_barcode())

	# Buttons below the paper, the main one first, equal widths.
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_buttons = buttons
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 12.0)
	_receipt.add_child(gap)
	_receipt.add_child(buttons)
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
	_menu = Button.new()
	_menu.text = Words.say(&"main_menu", "Main menu")
	_menu.custom_minimum_size = Vector2(0.0, 46.0)
	_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu.pressed.connect(func() -> void: main_menu.emit())
	buttons.add_child(_menu)
	UiTheme.animate_buttons(_root)

	_cards = _column(STATS_CENTRE, STATS_WIDTH, 18)

## A full-height column `width` wide whose centre sits at `centre` of the screen
## width, its children centred top to bottom.
func _column(centre: float, width: float, separation: int) -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.anchor_left = centre
	made.anchor_right = centre
	made.anchor_top = 0.0
	made.anchor_bottom = 1.0
	made.offset_left = -width * 0.5
	made.offset_right = width * 0.5
	made.alignment = BoxContainer.ALIGNMENT_CENTER
	made.add_theme_constant_override("separation", separation)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(made)
	return made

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

## The receipt's rows (PT12-3), a pure function so the test needs no UI:
##   the shop row (label the shop name, note `meta`: the date line, `meta_text`);
##   if any raid ended (`raid_list`, MatchTally.raids()), a rule and one row per
##   raid: "Raid 1 · <family>" with `values` [the winner's banked bundles at its
##   end], or "Raid 2 · Drawn" with `values` [each family's banked, in `order`];
##   a rule and one TOTAL row per family in `order` ("TOTAL · <family>", `values`
##   [its banked bundles summed over every raid, MatchTally.total_banked]);
##   the stamp row ("WINNER · <FAMILY>" naming `winner`, "DRAWN" for "").
## Each row is {kind, label, values: Array[int], note, team}. No stats, no awards.
static func receipt_rows(order: Array[StringName], raid_list: Array = [], meta: String = "",
		winner: StringName = &"") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(_row(ROW_SHOP, Words.say(&"receipt_shop", "CASH GRAB"), [], meta, &""))
	if not raid_list.is_empty():
		rows.append(_row(ROW_RULE, "", [], "", &""))
		for entry: Dictionary in raid_list:
			var number: int = int(entry.get(&"raid", 0))
			var won: StringName = entry.get(&"winner", &"")
			var banked: Dictionary = entry.get(&"banked", {})
			if won == &"":
				var each: Array[int] = []
				for team: StringName in order:
					each.append(int(banked.get(team, 0)))
				rows.append(_row(ROW_RAID, Words.fill(&"bill_raid_draw", "Raid %d · Drawn", [number]),
					each, "", &""))
			else:
				rows.append(_row(ROW_RAID, Words.fill(&"bill_raid", "Raid %d · %s",
					[number, FamilyNames.name_of(won)]), [int(banked.get(won, 0))], "", won))
	rows.append(_row(ROW_RULE, "", [], "", &""))
	for team: StringName in order:
		rows.append(_row(ROW_TOTAL, "%s · %s" % [Words.say(&"bill_total", "TOTAL"), FamilyNames.name_of(team)],
			[MatchTally.total_banked(raid_list, team)], "", team))
	var last: String = Words.say(&"bill_drawn", "DRAWN") if winner == &"" \
		else Words.fill(&"stamp_winner", "WINNER · %s", [FamilyNames.name_of(winner).to_upper()])
	rows.append(_row(ROW_STAMP, last, [], "", winner))
	return rows

## One stats card per family in `order` (PT12-3): {team, title (its display
## name), rows: [[label, value text, note]]}: busts made (the `caught` count summed
## over every OTHER family's members: with two families exactly the seizures this
## family made), times busted (`caught` over its own members), rescues (its own),
## then the MVP (MatchTally.pick_mvp by `weights`, empty = MatchTally.mvp_weights()):
## its name from `names` ("Mom - Ana"; missing "Member n") with the counts that
## score as the note, or "—" when nobody scored. `members[team]` lists entity
## ids; `stats` maps an entity id to its MatchTally counts (missing = 0).
static func stat_cards(order: Array[StringName], members: Dictionary, stats: Dictionary,
		names: Dictionary = {}, weights: Dictionary[StringName, int] = {}) -> Array[Dictionary]:
	var scoring: Dictionary[StringName, int] = weights if not weights.is_empty() else MatchTally.mvp_weights()
	var caught: Dictionary = {}
	for team: StringName in order:
		caught[team] = _sum_stat(members.get(team, []), stats, &"caught")
	var cards: Array[Dictionary] = []
	for team: StringName in order:
		var busts_made: int = 0
		for other: StringName in order:
			if other != team:
				busts_made += int(caught[other])
		var values: Dictionary = {&"busts_made": busts_made, &"busted": int(caught[team]),
			&"rescues": _sum_stat(members.get(team, []), stats, &"rescues")}
		var rows: Array = []
		for item: Array in CARD_ITEMS:
			rows.append([Words.say(item[1], item[2]), str(values[item[0]]), ""])
		var family: Array = members.get(team, [])
		var mvp: int = MatchTally.pick_mvp(scoring, family, stats)
		if mvp != SimEntity.NO_ENTITY:
			rows.append([Words.say(&"card_mvp", "MVP"), str(names.get(mvp, "Member %d" % (family.find(mvp) + 1))),
				mvp_note(stats.get(mvp, {}), scoring)])
		else:
			rows.append([Words.say(&"card_mvp", "MVP"), "—", ""])
		cards.append({&"team": team, &"title": FamilyNames.name_of(team), &"rows": rows})
	return cards

## The printing timeline for `raid_count` raid rows and `family_count` TOTALs:
## [{at, kind, index, length}] in order, times strictly rising. The paper slides
## up; each raid row prints RAID_GAP_SECONDS after the last, counting up over
## RAID_COUNT_SECONDS; each TOTAL counts up over TOTAL_SECONDS, one after another;
## a pause, the stamp lands over STAMP_SECONDS; a pause, the cards fade in; done.
static func print_steps(raid_count: int, family_count: int) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var t: float = 0.0
	steps.append(_step(t, STEP_PAPER, 0, PAPER_SECONDS))
	t += PAPER_SECONDS
	for i: int in raid_count:
		steps.append(_step(t, STEP_RAID, i, RAID_COUNT_SECONDS))
		t += RAID_GAP_SECONDS
	for j: int in family_count:
		steps.append(_step(t, STEP_TOTAL, j, TOTAL_SECONDS))
		t += TOTAL_SECONDS
	t += STAMP_PAUSE_SECONDS
	steps.append(_step(t, STEP_STAMP, 0, STAMP_SECONDS))
	t += STAMP_SECONDS + CARDS_PAUSE_SECONDS
	steps.append(_step(t, STEP_CARDS, 0, CARDS_SECONDS))
	t += CARDS_SECONDS
	steps.append(_step(t, STEP_DONE, 0, 0.0))
	return steps

static func _step(at: float, kind: StringName, index: int, length: float) -> Dictionary:
	return {&"at": at, &"kind": kind, &"index": index, &"length": length}

## When the timeline is finished: the done step's time.
static func finish_time(steps: Array[Dictionary]) -> float:
	return float(steps.back()[&"at"]) if not steps.is_empty() else 0.0

## Where Space leaves the timeline: at its end, or later if already past it.
static func after_skip(elapsed: float, steps: Array[Dictionary]) -> float:
	return maxf(elapsed, finish_time(steps))

## What the screen shows `t` seconds in: {paper: 0..1 (slid up), raids: [per raid
## row, -1 not printed yet, else 0..1 how far its number has counted], totals: [the
## same per TOTAL], stamp: -1 not yet, else 0..1 how far it has landed, cards: 0..1
## their alpha, done: bool}.
static func state_at(t: float, steps: Array[Dictionary]) -> Dictionary:
	var state: Dictionary = {&"paper": 0.0, &"raids": [], &"totals": [], &"stamp": -1.0, &"cards": 0.0,
		&"done": false}
	for step: Dictionary in steps:
		var at: float = float(step[&"at"])
		var length: float = float(step[&"length"])
		var p: float = -1.0
		if t >= at:
			p = 1.0 if length <= 0.0 else clampf((t - at) / length, 0.0, 1.0)
		match step[&"kind"]:
			STEP_PAPER:
				state[&"paper"] = maxf(p, 0.0)
			STEP_RAID:
				(state[&"raids"] as Array).append(p)
			STEP_TOTAL:
				(state[&"totals"] as Array).append(p)
			STEP_STAMP:
				state[&"stamp"] = p
			STEP_CARDS:
				state[&"cards"] = maxf(p, 0.0)
			STEP_DONE:
				state[&"done"] = p >= 0.0
	return state

## Each receipt row's alpha in `state` (PT12-0 REDO), `rows` as `receipt_rows`
## gives them: the shop 1; a raid / TOTAL row its print fill × 4 (0 before it
## prints); the stamp its landing × 3; a rule the alpha of the first printing row
## after it, so a rule appears with the line under it (1 if none follows).
static func row_alphas(rows: Array[Dictionary], state: Dictionary) -> Array[float]:
	var own: Array[float] = []
	var raid_i: int = 0
	var total_i: int = 0
	for row: Dictionary in rows:
		match row[&"kind"]:
			ROW_RAID:
				own.append(_fill_alpha(state[&"raids"], raid_i, 4.0))
				raid_i += 1
			ROW_TOTAL:
				own.append(_fill_alpha(state[&"totals"], total_i, 4.0))
				total_i += 1
			ROW_STAMP:
				own.append(_fill_alpha([state[&"stamp"]], 0, 3.0))
			ROW_RULE:
				own.append(-1.0)
			_:
				own.append(1.0)
	for i: int in range(own.size() - 1, -1, -1):
		if own[i] < 0.0:
			own[i] = own[i + 1] if i + 1 < own.size() else 1.0
	return own

static func _fill_alpha(fills: Array, index: int, speed: float) -> float:
	var fill: float = float(fills[index]) if index < fills.size() else 1.0
	return clampf(fill * speed, 0.0, 1.0) if fill >= 0.0 else 0.0

## The Another raid / Back to the street buttons' alpha (PT12-0 REDO): hidden while
## the bill prints, they fade in with the stats cards after the stamp has landed.
static func button_alpha(state: Dictionary) -> float:
	return float(state[&"cards"])

## A raid / TOTAL label split around the family's display name (PT12-0 REDO: the
## row prints in charcoal ink, only the name in the family colour): [before, name,
## after]. A label without the name gives [label, "", ""].
static func label_parts(label: String, family: String) -> PackedStringArray:
	var at: int = label.rfind(family) if family != "" else -1
	if at < 0:
		return PackedStringArray([label, "", ""])
	return PackedStringArray([label.substr(0, at), family, label.substr(at + family.length())])

## A number `fill` of the way through counting up to `value` (not printed: 0).
static func shown(value: int, fill: float) -> int:
	return roundi(value * clampf(fill, 0.0, 1.0))

## A raid or TOTAL row's right-hand text with its numbers `fill` of the way up:
## a raid won "5 bundles", a drawn raid "3–3", a TOTAL "12 bundles".
static func value_text(row: Dictionary, fill: float) -> String:
	var values: Array = row[&"values"]
	if values.size() != 1:
		var parts: PackedStringArray = PackedStringArray()
		for value: int in values:
			parts.append(str(shown(value, fill)))
		return "–".join(parts)
	var n: int = shown(int(values[0]), fill)
	return Words.say(&"bill_total_value_one", "1 bundle") if n == 1 \
		else Words.fill(&"bill_total_value", "%d bundles", [n])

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

static func _row(kind: StringName, label: String, values: Array, note: String, team: StringName) -> Dictionary:
	return {&"kind": kind, &"label": label, &"values": values, &"note": note, &"team": team}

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

## One MatchTally count summed over `entity_ids` (a missing player or count is 0).
static func _sum_stat(entity_ids: Array, stats: Dictionary, stat: StringName) -> int:
	var total: int = 0
	for entity_id: int in entity_ids:
		total += int((stats.get(entity_id, {}) as Dictionary).get(stat, 0))
	return total

## Fills and shows the screen from the confirmed world. `winner` overrides the
## world's winner (only the screen capture uses it, to show a result mid-match).
## `tally` the per-player counts (PT6-10; none prints zeros) and the raids.
## `rosters` (team id -> the lineup's player lines in slot order) name the MVPs
## (PT10-8). `_seed_value` fed the PT7-3 closing line; the screen does not use it.
## Called every frame while the feud is over: rebuilds only when something shown
## changed, and the timeline restarts only when the panel opens.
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
	var names: Dictionary = {}
	for team_id: StringName in members:
		var lines: Array = rosters.get(team_id, [])
		var words: Array[String] = FamilyLineup.slot_words(team_id, (members[team_id] as Array).size())
		for i: int in (members[team_id] as Array).size():
			names[members[team_id][i]] = str(lines[i]) if i < lines.size() else words[i]
	var raid_list: Array[Dictionary] = counted.raids()
	if raid_list.is_empty() and not capture_raids.is_empty():
		raid_list = capture_raids
	var meta: String = meta_text(Time.get_datetime_dict_from_system(), raid_list.size())
	var rows: Array[Dictionary] = receipt_rows(order, raid_list, meta, won)
	var cards: Array[Dictionary] = stat_cards(order, members, stats, names)
	var key: String = str(rows) + str(cards)
	if visible and key == _shown_key:
		return
	_shown_key = key
	_build(rows, cards, colours)
	_steps = print_steps(_raid_rows.size(), _total_rows.size())
	if not visible:
		visible = true
		_elapsed = 0.0
		UiTheme.open_layer(self, _root)
	_apply(state_at(_elapsed, _steps))

func _build(rows: Array[Dictionary], cards: Array[Dictionary], colours: Dictionary[StringName, Color]) -> void:
	for holder: Node in [_blocks, _cards]:
		for child: Node in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	_raid_nodes.clear()
	_raid_values.clear()
	_raid_rows.clear()
	_total_nodes.clear()
	_total_values.clear()
	_total_rows.clear()
	_card_nodes.clear()
	_rows.clear()
	_row_nodes.clear()
	_stamp_holder = null
	for row: Dictionary in rows:
		_add_row(row, colours)
	for card: Dictionary in cards:
		_add_card(card, colours)

## One receipt row on the paper. The shop header: the name centred in the display
## font, the date line small under it, a dashed rule. A raid line: label left in
## charcoal ink with only the winner's name in its colour (PT12-0 REDO; a drawn raid
## all ink), its number right. A TOTAL the same, in bold. A rule: a dashed line. The stamp: UiTheme.stamp, tilted.
func _add_row(row: Dictionary, colours: Dictionary[StringName, Color]) -> void:
	var kind: StringName = row[&"kind"]
	var label: String = str(row[&"label"])
	_rows.append(row)
	_row_nodes.append(null)
	if kind == ROW_SHOP:
		var shop: Label = _text(label, SHOP_SIZE, true, INK)
		shop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(shop)
		var meta: Label = _text(str(row[&"note"]), ROW_SIZE - 3, false, INK_SOFT)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(meta)
	elif kind == ROW_RAID or kind == ROW_TOTAL:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		# PT12-0 REDO: the row in charcoal ink, only the family name in its colour.
		var team: StringName = row[&"team"]
		var family: String = FamilyNames.name_of(team) if team != &"" else ""
		var parts: PackedStringArray = label_parts(label, family)
		var pieces: Array[Label] = []
		for k: int in parts.size():
			if parts[k] == "":
				continue
			var tint: Color = _ink(colours.get(team, INK)) if k == 1 else INK
			var piece: Label = _text(parts[k], ROW_SIZE, false, tint)
			if k == 1 or (parts[1] == "" and k == 0):
				piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				piece.clip_text = true
				piece.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.add_child(piece)
			pieces.append(piece)
		var value: Label = _text(value_text(row, 1.0), ROW_SIZE, false, INK)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size = Vector2(124.0, 0.0)
		line.add_child(value)
		pieces.append(value)
		_row_nodes[_row_nodes.size() - 1] = line
		if kind == ROW_TOTAL:
			for piece: Label in pieces:
				piece.add_theme_font_override("font", UiTheme.body_bold())
			_total_nodes.append(line)
			_total_values.append(value)
			_total_rows.append(row)
		else:
			_raid_nodes.append(line)
			_raid_values.append(value)
			_raid_rows.append(row)
		_blocks.add_child(line)
	elif kind == ROW_STAMP:
		var words: Label = _text(label, STAMP_SIZE, true, UiTheme.STAMP_INK)
		_stamp_holder = UiTheme.stamp(words, STAMP_WIDTH, STAMP_TILT_DEG)
		_blocks.add_child(_stamp_holder)
		_row_nodes[_row_nodes.size() - 1] = _stamp_holder
	else:
		var rule: Control = _dashed()
		_blocks.add_child(rule)
		_row_nodes[_row_nodes.size() - 1] = rule

## One family's stats card: a cream card, its name in its colour in the display
## font, then label / number lines, the MVP's counts small under its name.
func _add_card(card: Dictionary, colours: Dictionary[StringName, Color]) -> void:
	var ink: Color = _ink(colours.get(card[&"team"], INK))
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	var title: Label = _text(str(card[&"title"]), HEAD_SIZE, true, ink)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(title)
	for row: Array in card[&"rows"]:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var named: Label = _text(str(row[0]), ROW_SIZE, false, INK)
		line.add_child(named)
		var value: Label = _text(str(row[1]), ROW_SIZE, false, INK)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		value.add_theme_font_override("font", UiTheme.body_bold())
		line.add_child(value)
		body.add_child(line)
		if str(row[2]) != "":
			var note: Label = _text(str(row[2]), ROW_SIZE - 3, false, INK_SOFT)
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			body.add_child(note)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = ink
	style.border_width_left = 6
	style.set_corner_radius_all(4)
	style.content_margin_left = 22.0
	style.content_margin_right = 20.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(body)
	_cards.add_child(panel)
	_card_nodes.append(panel)

func _process(delta: float) -> void:
	if not visible or _steps.is_empty():
		return
	var before: float = _elapsed
	_elapsed = _frozen if _frozen >= 0.0 else _elapsed + delta
	if _elapsed > before and _frozen < 0.0:
		for step: Dictionary in _steps:
			var at: float = float(step[&"at"])
			if at > before and at <= _elapsed:
				if step[&"kind"] == STEP_RAID:
					sound.emit(&"till")
				elif step[&"kind"] == STEP_STAMP:
					sound.emit(&"stamp")
	_apply(state_at(_elapsed, _steps))

## Space (a fresh press) jumps to the finished screen while it is printing.
func _input(event: InputEvent) -> void:
	if not visible or is_finished():
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_SPACE:
		skip()
		get_viewport().set_input_as_handled()

## Jumps to the finished screen (Space).
func skip() -> void:
	_elapsed = after_skip(_elapsed, _steps)
	_apply(state_at(_elapsed, _steps))

## Capture only: holds the timeline `seconds` in (a negative time lets it run).
func freeze_at(seconds: float) -> void:
	_frozen = seconds
	if seconds >= 0.0:
		_elapsed = seconds
		_apply(state_at(_elapsed, _steps))

func is_finished() -> bool:
	return not _steps.is_empty() and _elapsed >= finish_time(_steps)

## Puts the screen in `state`: the receipt column's slide, each printed row and
## its counted number, the stamp's landing, the cards' alpha, and the buttons'
## focus (none until done, so Space never presses one).
func _apply(state: Dictionary) -> void:
	var paper: float = float(state[&"paper"])
	var eased: float = 1.0 - pow(1.0 - paper, 3.0)
	var drop: float = (1.0 - eased) * get_viewport().get_visible_rect().size.y if is_inside_tree() else 0.0
	_receipt.offset_top = drop
	_receipt.offset_bottom = drop
	var alphas: Array[float] = row_alphas(_rows, state)
	for r: int in _row_nodes.size():
		if _row_nodes[r] != null:
			_row_nodes[r].modulate.a = alphas[r]
	var raids: Array = state[&"raids"]
	for i: int in _raid_nodes.size():
		var fill: float = float(raids[i]) if i < raids.size() else 1.0
		_raid_values[i].text = value_text(_raid_rows[i], fill)
	var totals: Array = state[&"totals"]
	for j: int in _total_nodes.size():
		var fill: float = float(totals[j]) if j < totals.size() else 1.0
		_total_values[j].text = value_text(_total_rows[j], fill)
	if _stamp_holder != null:
		var land: float = float(state[&"stamp"])
		var inner: Control = _stamp_holder.get_child(0) as Control
		if inner != null:
			var s: float = lerpf(STAMP_FROM_SCALE, 1.0, maxf(land, 0.0) * maxf(land, 0.0))
			inner.scale = Vector2(s, s)
	var cards: float = float(state[&"cards"])
	for node: Control in _card_nodes:
		node.modulate.a = cards
	_buttons.modulate.a = button_alpha(state)
	var focus: Control.FocusMode = Control.FOCUS_ALL if bool(state[&"done"]) else Control.FOCUS_NONE
	_again.focus_mode = focus
	_menu.focus_mode = focus
	# Not clickable while hidden.
	var clicks: Control.MouseFilter = Control.MOUSE_FILTER_STOP if _buttons.modulate.a > 0.0 \
		else Control.MOUSE_FILTER_IGNORE
	_again.mouse_filter = clicks
	_menu.mouse_filter = clicks

## A family colour darkened enough to read as text on the paper (PT12-3 REDO:
## 0.25 left the green family's lines a pale sage on the cream).
static func _ink(colour: Color) -> Color:
	return colour.darkened(0.42)

func hide_panel() -> void:
	visible = false
	_frozen = -1.0
