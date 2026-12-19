class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. PT7-3: a simpler one. PT8-3: a plain bill. PT11-6: in a
## real bill's order. PT12-3: a printing bill, split in two. PT14-6: itemised.
## PT15-4: ONE bill, every number once, the totals adding up (`bill_rows`):
##   one centred strip of cream paper with torn edges, charcoal ink: CASH GRAB,
##   this machine's date and time and the receipt number; one line per raid played
##   ("Raid 1 · <winner>   5 – 3", the scores in the table's column order; "Draw");
##   a table with the two family names as column heads (in their colours) and three
##   rows: Busts made (the other family's times busted), Rescues, Time in jail (mm:ss,
##   the family's members summed); TOTAL BUNDLES per family (the sum of its raid
##   scores above); the red WINNER stamp ("DRAWN" for a level feud); two highlight
##   lines: the MVP (role, name, why) and one record (`pick_record`); a sign-off
##   line (`content/receipt_lines.cfg` [lines]); a barcode. The number, the record's
##   tie-break and the sign-off are drawn from the match seed, so every machine
##   prints the same. The Another feud / Back to the street buttons sit below.
## It prints (`print_steps`, `state_at`): the paper slides up, each raid and table
## line prints in turn with its numbers counting up, the TOTAL counts up (a till
## bell), the stamp thumps down, the highlight lines, sign-off and buttons fade in.
## Space skips to the finished state; the buttons take no focus until then, so
## that Space can never press one. No awards on it. No confetti (D2).

signal play_again
signal main_menu
## A placeless sound to play (GameAudio.play_flat): &"till" or &"stamp".
signal sound(event: StringName)

const CARD_WIDTH: float = 540.0
## The bill's column centre, as a share of the screen width.
const RECEIPT_CENTRE: float = 0.5
## Receipt paper: a warmer, flatter cream than the UI cards.
const PAPER: Color = Color(0.96, 0.94, 0.87)
const INK: Color = Color(0.16, 0.15, 0.14)
const INK_SOFT: Color = Color(0.16, 0.15, 0.14, 0.66)
const ROW_SIZE: int = 18
## The lines' print, and one step smaller when the bill would not fit the screen.
const ITEM_SIZE: int = 17
const ITEM_SIZE_SMALL: int = 15
const TOOTH: float = 9.0
const SHOP_SIZE: int = 30
const STAMP_SIZE: int = 30
const STAMP_WIDTH: float = 380.0
const STAMP_TILT_DEG: float = -10.0
## A family column's width in the table (its head wraps to two lines if long).
const COLUMN_WIDTH: float = 140.0
## Between the table's columns.
const COLUMN_GAP: int = 18

## The timeline (PT12-3, presentation constants). Seconds.
const PAPER_SECONDS: float = 0.5
## Lines print this far apart, each counting up over LINE_COUNT_SECONDS; with many
## lines both shrink so the whole print stays within PRINT_LIMIT_SECONDS.
const LINE_GAP_SECONDS: float = 0.3
const LINE_COUNT_SECONDS: float = 0.25
const PRINT_LIMIT_SECONDS: float = 7.0
const TOTAL_SECONDS: float = 0.8
const STAMP_PAUSE_SECONDS: float = 0.3
const STAMP_SECONDS: float = 0.2
const NOTES_PAUSE_SECONDS: float = 0.3
const NOTES_SECONDS: float = 0.4
## The stamp lands from this scale to 1.
const STAMP_FROM_SCALE: float = 1.6

## Step kinds `print_steps` returns, in this order.
const STEP_PAPER: StringName = &"paper"
const STEP_LINE: StringName = &"line"
const STEP_TOTAL: StringName = &"total"
const STEP_STAMP: StringName = &"stamp"
## The highlight lines, the sign-off and the buttons fade in.
const STEP_NOTES: StringName = &"notes"
const STEP_DONE: StringName = &"done"

## Row kinds `bill_rows` returns.
const ROW_SHOP: StringName = &"shop"
const ROW_RULE: StringName = &"rule"
## One raid: "Raid N · <winner>" and both families' scores, in column order.
const ROW_RAID: StringName = &"raid"
## The table's column heads: the families' names (`teams`); shows with the first row.
const ROW_HEAD: StringName = &"head"
## A table row: its label and one value per family (`clock`: seconds, as mm:ss).
const ROW_TABLE: StringName = &"table"
const ROW_TOTAL: StringName = &"total"
const ROW_STAMP: StringName = &"stamp"
## The highlight lines (MVP, record) and the sign-off; fade in after the stamp.
const ROW_MVP: StringName = &"mvp"
const ROW_RECORD: StringName = &"record"
const ROW_SIGNOFF: StringName = &"signoff"
## Rows that print as a line (STEP_LINE), in order.
const LINE_ROWS: Array[StringName] = [ROW_RAID, ROW_TABLE]
## Rows that show with the first printed row after them.
const FOLLOW_ROWS: Array[StringName] = [ROW_RULE, ROW_HEAD]
## Rows that fade in with STEP_NOTES.
const NOTE_ROWS: Array[StringName] = [ROW_MVP, ROW_RECORD, ROW_SIGNOFF]

## The table's rows in order: id, words.cfg key, fallback, mm:ss.
const TABLE_ITEMS: Array[Array] = [
	[&"busts_made", &"bill_busts_made", "Busts made", false],
	[&"rescues", &"bill_rescues", "Rescues", false],
	[&"jail_seconds", &"bill_jail_time", "Time in jail", true],
]

## The record line (PT15-4, REVIEW): the candidates, each scored by its ratio to a
## yardstick, the highest printed (ties by the match seed's `tie` draw). A getaway
## of GETAWAY_YARDSTICK seconds scores 1 (quicker scores more); a stay in jail of
## JAIL_YARDSTICK seconds scores 1; DROPPED_YARDSTICK bundles dropped when busted
## score 1, and fewer than DROPPED_AT_LEAST never count.
const GETAWAY_YARDSTICK: float = 20.0
const JAIL_YARDSTICK: float = 60.0
const DROPPED_YARDSTICK: float = 2.0
const DROPPED_AT_LEAST: int = 2
const RECORD_GETAWAY: StringName = &"getaway"
const RECORD_JAIL: StringName = &"jail"
const RECORD_DROPPED: StringName = &"dropped"

## The sign-off lines (PT7-3, shown again since PT14-6): `[lines]`, one per line,
## `{winner}` / `{loser}` the families' display names. A missing or empty section
## uses BUILT_IN_LINES.
const LINES_PATH: String = "res://content/receipt_lines.cfg"
## Mixed into the match seed so the receipt's picks are not tied to the end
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
## so a capture over a mid-match world still shows raid lines and TOTALs...
var capture_raids: Array[Dictionary] = []
## ...and (PT15-4) sample counts per seat, in seat order (repeated if short), used
## in place of the tally's whenever set (PT19-8).
var capture_stats: Array[Dictionary] = []

var _root: Control = null
var _receipt: VBoxContainer = null
var _blocks: VBoxContainer = null
## The buttons' row, hidden until the stamp has landed (PT12-0 REDO).
var _buttons: HBoxContainer = null
var _again: Button = null
var _menu: Button = null
var _wait: Label = null
## What the screen was last built from (show_for runs every frame).
var _shown_key: String = ""
var _stamp_holder: Control = null
## Every bill row as built and its node (null for the shop header), for
## `row_alphas`, and its counting labels (one per value; empty for rows without).
var _rows: Array[Dictionary] = []
var _row_nodes: Array[Control] = []
var _row_values: Array[Array] = []
## The lines' print size (ITEM_SIZE, or ITEM_SIZE_SMALL when it would not fit).
var _item_size: int = ITEM_SIZE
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

## The sign-off lines read once from LINES_PATH (BUILT_IN_LINES if none).
static func closing_lines() -> PackedStringArray:
	if not _lines_loaded:
		_lines_loaded = true
		var text: String = ""
		if FileAccess.file_exists(LINES_PATH):
			text = FileAccess.get_file_as_string(LINES_PATH)
		_lines = parse_lines(text)
	return _lines

## The lines under `[lines]`, trimmed; `#` comments, blank lines and other
## sections skipped. None found gives BUILT_IN_LINES.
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

## The receipt's random picks from `seed_value` (the match seed, the same on every
## machine): one generator seeded `seed_value ^ RECEIPT_MIX`, drawn in this fixed
## order, one draw each: {number: 1..999999, tie: a raw draw (the record line's
## tie-break; PT14-6's charge draw), signoff: a raw draw}; a pool's pick is
## `draw % size`.
static func receipt_picks(seed_value: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value ^ RECEIPT_MIX
	var number: int = int(rng.randi() % 999999) + 1
	var tie: int = int(rng.randi())
	var signoff: int = int(rng.randi())
	return {&"number": number, &"tie": tie, &"signoff": signoff}

## The receipt's sign-off line for `seed_value` (`receipt_picks`), names filled in
## as given; an empty pool uses BUILT_IN_LINES.
static func closing_line(lines: PackedStringArray, seed_value: int, winner_name: String,
		loser_name: String) -> String:
	var pool: PackedStringArray = lines if not lines.is_empty() else PackedStringArray(BUILT_IN_LINES)
	var draw: int = int(receipt_picks(seed_value)[&"signoff"])
	return pool[absi(draw) % pool.size()].replace("{winner}", winner_name).replace("{loser}", loser_name)

## The record line's pick (PT15-4, REVIEW) over `players` (seat order; `stats`
## entity id -> MatchTally.stats_of): the candidates that have a value, each its
## best player (ties: first in seat order):
##   getaway  the smallest best_getaway_ticks above 0; scores GETAWAY_YARDSTICK / seconds
##   jail     the most jail_ticks above 0; scores seconds / JAIL_YARDSTICK
##   dropped  the most dropped_busted, at least DROPPED_AT_LEAST; scores n / DROPPED_YARDSTICK
## The highest score wins; candidates on the same score are picked by `tie_draw`
## (% their number, in the order above). {kind, player, value (seconds as a float,
## or the count)}; {} when no candidate has a value.
static func pick_record(players: Array, stats: Dictionary, tie_draw: int) -> Dictionary:
	var found: Array[Dictionary] = []
	var quick: int = 0
	var quick_by: int = SimEntity.NO_ENTITY
	var jailed: int = 0
	var jailed_by: int = SimEntity.NO_ENTITY
	var dropped: int = 0
	var dropped_by: int = SimEntity.NO_ENTITY
	for player: int in players:
		var getaway: int = MatchTally._value(stats, player, &"best_getaway_ticks")
		if getaway > 0 and (quick == 0 or getaway < quick):
			quick = getaway
			quick_by = player
		var jail: int = MatchTally._value(stats, player, &"jail_ticks")
		if jail > jailed:
			jailed = jail
			jailed_by = player
		var lost: int = MatchTally._value(stats, player, &"dropped_busted")
		if lost > dropped:
			dropped = lost
			dropped_by = player
	if quick_by != SimEntity.NO_ENTITY:
		var seconds: float = float(quick) / SimWorld.TICKS_PER_SECOND
		found.append({&"kind": RECORD_GETAWAY, &"player": quick_by, &"value": seconds,
			&"score": GETAWAY_YARDSTICK / seconds})
	if jailed_by != SimEntity.NO_ENTITY:
		var seconds: float = float(jailed) / SimWorld.TICKS_PER_SECOND
		found.append({&"kind": RECORD_JAIL, &"player": jailed_by, &"value": seconds,
			&"score": seconds / JAIL_YARDSTICK})
	if dropped_by != SimEntity.NO_ENTITY and dropped >= DROPPED_AT_LEAST:
		found.append({&"kind": RECORD_DROPPED, &"player": dropped_by, &"value": float(dropped),
			&"score": dropped / DROPPED_YARDSTICK})
	if found.is_empty():
		return {}
	var best: float = 0.0
	for each: Dictionary in found:
		best = maxf(best, float(each[&"score"]))
	var tied: Array = found.filter(func(each: Dictionary) -> bool:
		return absf(float(each[&"score"]) - best) < 0.000001)
	var pick: Dictionary = tied[absi(tie_draw) % tied.size()]
	return {&"kind": pick[&"kind"], &"player": pick[&"player"], &"value": pick[&"value"]}

## A record's line (words.cfg `record_<kind>`), `who` its player's name.
static func record_text(record: Dictionary, who: String) -> String:
	match record.get(&"kind", &""):
		RECORD_GETAWAY:
			return Words.fill(&"record_getaway", "Fastest getaway · %s · %s s",
				[who, "%.1f" % float(record[&"value"])])
		RECORD_JAIL:
			return Words.fill(&"record_jail", "Longest in jail · %s · %s",
				[who, clock_text(int(float(record[&"value"])))])
		RECORD_DROPPED:
			return " · ".join(dropped_lines(record, who))
	return ""

## PT19-8: the Butterfingers award as [name line, why line]: "Butterfingers · Mom",
## "dropped 3 bundles when busted" (printed like the MVP: the why soft, under it).
static func dropped_lines(record: Dictionary, who: String) -> PackedStringArray:
	var dropped: int = int(float(record.get(&"value", 0.0)))
	var why: String = Words.say(&"record_dropped_note_one", "dropped 1 bundle when busted") if dropped == 1 \
		else Words.fill(&"record_dropped_note", "dropped %d bundles when busted", [dropped])
	return PackedStringArray([Words.fill(&"record_dropped", "Butterfingers · %s", [who]), why])

## PT19-8, REVIEW: the receipt's second award, Butterfingers: the player who
## dropped the most bundles when busted (dropped_busted, at least 1; ties: first in
## seat order), as a RECORD_DROPPED record {kind, player, value}; {} when nobody
## dropped one. (pick_record's other lines are no longer printed.)
static func butterfingers(players: Array, stats: Dictionary) -> Dictionary:
	var most: int = 0
	var by: int = SimEntity.NO_ENTITY
	for player: int in players:
		var lost: int = MatchTally._value(stats, player, &"dropped_busted")
		if lost > most:
			most = lost
			by = player
	if by == SimEntity.NO_ENTITY:
		return {}
	return {&"kind": RECORD_DROPPED, &"player": by, &"value": float(most)}

## A raid's score, each family's banked bundles in column order: "7–1".
static func score_text(scores: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for n: Variant in scores:
		parts.append(str(int(n)))
	return "–".join(parts)

## Seconds as "m:ss" (0:00 for 0 or less).
static func clock_text(seconds: int) -> String:
	var s: int = maxi(seconds, 0)
	return "%d:%02d" % [s / 60, s % 60]

## The table's three values for each family in `order`: busts_made (the `caught`
## count summed over every OTHER family's members: with two families exactly the
## busts this family made), rescues (its own members'), jail_seconds (its own
## members' jail_ticks summed, in whole seconds). `members[team]` lists entity ids;
## `stats` maps an entity id to its MatchTally counts (missing = 0).
static func table_values(order: Array[StringName], members: Dictionary, stats: Dictionary) -> Dictionary:
	var caught: Dictionary = {}
	for team: StringName in order:
		caught[team] = _sum_stat(members.get(team, []), stats, &"caught")
	var out: Dictionary = {}
	for team: StringName in order:
		var made: int = 0
		for other: StringName in order:
			if other != team:
				made += int(caught[other])
		out[team] = {&"busts_made": made,
			&"rescues": _sum_stat(members.get(team, []), stats, &"rescues"),
			&"jail_seconds": floori(float(_sum_stat(members.get(team, []), stats, &"jail_ticks"))
				/ SimWorld.TICKS_PER_SECOND)}
	return out

## The bill's rows (PT15-4), a pure function so the test needs no UI, in order:
##   the shop row (label CASH GRAB, note `meta`: the date line and number; PT19-8
##   `feud`: "Feud time m:ss", the raids' `ticks` added up, "" when none); a rule;
##   one RAID row per entry of `raid_list` (label "Raid <its position> · <winner's
##   name>" or "· Draw", then " · <score>" (`score_text`, `order`) and " · m:ss"
##   when it has `ticks`; no values, `scores` each family's banked bundles in
##   `order`; none when no raid ended, and then no rule after them either); a rule;
##   the HEAD row (`teams` = `order`); the TABLE rows (TABLE_ITEMS, values per
##   family, `table_values`); Total bundles (values: MatchTally.total_banked per
##   family, the sum of its RAID scores; no rule over it since PT19-8); the stamp
##   ("WINNER · <FAMILY>" naming `winner`, "DRAWN" for "");
##   the MVP line (MatchTally.pick_mvp by `weights` over every player in seat order:
##   "MVP · <name>", note <why>, team its family; nobody scored: "MVP · nobody scored");
##   the Butterfingers line (PT19-8, `butterfingers`; left out when none; `tie_draw`
##   is no longer used); the
##   sign-off (`signoff`, left out if ""). `names` maps an entity id to its line
##   ("Mom - Ana"; missing "Member n"). Each row is {kind, label, values: Array[int],
##   note, team, clock: bool (values are seconds, printed m:ss), teams}.
static func bill_rows(order: Array[StringName], raid_list: Array, meta: String, winner: StringName,
		members: Dictionary, stats: Dictionary, names: Dictionary = {}, signoff: String = "",
		tie_draw: int = 0, weights: Dictionary[StringName, int] = {}) -> Array[Dictionary]:
	var scoring: Dictionary[StringName, int] = weights if not weights.is_empty() else MatchTally.mvp_weights()
	var rows: Array[Dictionary] = []
	var shop: Dictionary = _row(ROW_SHOP, Words.say(&"receipt_shop", "CASH GRAB"), [], meta)
	# PT19-8: the whole feud's playing time under the date line (none before a raid ended).
	var feud_ticks: int = 0
	for entry: Dictionary in raid_list:
		feud_ticks += maxi(int(entry.get(&"ticks", 0)), 0)
	shop[&"feud"] = ""
	if feud_ticks > 0:
		shop[&"feud"] = Words.fill(&"bill_feud_time", "Feud time %s",
			[clock_text(feud_ticks / SimWorld.TICKS_PER_SECOND)])
	rows.append(shop)
	rows.append(_row(ROW_RULE, "", [], ""))
	for i: int in raid_list.size():
		var entry: Dictionary = raid_list[i]
		var won: StringName = entry.get(&"winner", &"")
		var who: String = FamilyNames.name_of(won) if won != &"" else Words.say(&"bill_raid_draw", "Draw")
		var scores: Array[int] = []
		for team: StringName in order:
			scores.append(int((entry.get(&"banked", {}) as Dictionary).get(team, 0)))
		# PT19-8: "Raid 1 · Donga Family · 7–1 · 3:12", the score in column order and
		# the raid's length in the label; no value columns.
		var label: String = Words.fill(&"bill_raid", "Raid %d · %s", [i + 1, who]) + " · " + score_text(scores)
		if int(entry.get(&"ticks", 0)) > 0:
			label += " · " + clock_text(int(entry[&"ticks"]) / SimWorld.TICKS_PER_SECOND)
		var raid_row: Dictionary = _row(ROW_RAID, label, [], "", won)
		raid_row[&"scores"] = scores
		rows.append(raid_row)
	if not raid_list.is_empty():
		rows.append(_row(ROW_RULE, "", [], ""))
	var head: Dictionary = _row(ROW_HEAD, "", [], "")
	head[&"teams"] = order.duplicate()
	rows.append(head)
	var table: Dictionary = table_values(order, members, stats)
	for item: Array in TABLE_ITEMS:
		var values: Array[int] = []
		for team: StringName in order:
			values.append(int((table[team] as Dictionary)[item[0]]))
		var row: Dictionary = _row(ROW_TABLE, Words.say(item[1], item[2]), values, "")
		row[&"clock"] = bool(item[3])
		rows.append(row)
	# PT19-8: Total bundles is the table's last row (no rule over it).
	var totals: Array[int] = []
	for team: StringName in order:
		totals.append(MatchTally.total_banked(raid_list, team))
	rows.append(_row(ROW_TOTAL, Words.say(&"bill_total_bundles", "Total bundles"), totals, ""))
	var last: String = Words.say(&"bill_drawn", "DRAWN") if winner == &"" \
		else Words.fill(&"stamp_winner", "WINNER · %s", [FamilyNames.name_of(winner).to_upper()])
	rows.append(_row(ROW_STAMP, last, [], "", winner))
	var players: Array = []
	var team_of: Dictionary = {}
	for team: StringName in order:
		for entity_id: int in members.get(team, []):
			players.append(entity_id)
			team_of[entity_id] = team
	var name_of := func(entity_id: int) -> String:
		if names.has(entity_id):
			return str(names[entity_id])
		var family: Array = members.get(team_of.get(entity_id, &""), [])
		return "Member %d" % (family.find(entity_id) + 1)
	var mvp: int = MatchTally.pick_mvp(scoring, players, stats)
	if mvp != SimEntity.NO_ENTITY:
		rows.append(_row(ROW_MVP, Words.fill(&"bill_mvp", "MVP · %s", [name_of.call(mvp)]), [],
			mvp_note(stats.get(mvp, {}), scoring), team_of[mvp]))
	else:
		rows.append(_row(ROW_MVP, Words.say(&"bill_mvp_none", "MVP · nobody scored"), [], ""))
	# PT19-8: the one other award line, Butterfingers (left out when nobody dropped).
	var record: Dictionary = butterfingers(players, stats)
	if not record.is_empty():
		var lines: PackedStringArray = dropped_lines(record, name_of.call(int(record[&"player"])))
		rows.append(_row(ROW_RECORD, lines[0], [], lines[1], team_of[int(record[&"player"])]))
	if signoff != "":
		rows.append(_row(ROW_SIGNOFF, signoff, [], ""))
	return rows

## The printing timeline for `rows` (as `bill_rows` gives them): [{at, kind,
## index, length, bell}] in row order, times strictly rising. The paper slides up;
## each line (LINE_ROWS) prints a gap after the last, counting up; each TOTAL
## counts up over TOTAL_SECONDS; a pause, the stamp lands over STAMP_SECONDS; a
## pause, the notes (highlights, sign-off, buttons) fade in; done. The gap is
## LINE_GAP_SECONDS (counting LINE_COUNT_SECONDS) unless the lines would push the
## whole print past PRINT_LIMIT_SECONDS: then both shrink to fit. `bell` (the till)
## on TOTALs.
static func print_steps(rows: Array[Dictionary]) -> Array[Dictionary]:
	var lines: int = 0
	var totals: int = 0
	for row: Dictionary in rows:
		if LINE_ROWS.has(row[&"kind"]):
			lines += 1
		elif row[&"kind"] == ROW_TOTAL:
			totals += 1
	var fixed: float = PAPER_SECONDS + TOTAL_SECONDS * totals + STAMP_PAUSE_SECONDS + STAMP_SECONDS \
		+ NOTES_PAUSE_SECONDS + NOTES_SECONDS
	var gap: float = LINE_GAP_SECONDS
	if lines > 0:
		gap = minf(LINE_GAP_SECONDS, maxf(PRINT_LIMIT_SECONDS - fixed, 0.5) / lines)
	var count: float = LINE_COUNT_SECONDS * gap / LINE_GAP_SECONDS
	var steps: Array[Dictionary] = []
	var t: float = 0.0
	steps.append(_step(t, STEP_PAPER, 0, PAPER_SECONDS))
	t += PAPER_SECONDS
	var line_i: int = 0
	var total_i: int = 0
	for row: Dictionary in rows:
		if LINE_ROWS.has(row[&"kind"]):
			steps.append(_step(t, STEP_LINE, line_i, count))
			line_i += 1
			t += gap
		elif row[&"kind"] == ROW_TOTAL:
			steps.append(_step(t, STEP_TOTAL, total_i, TOTAL_SECONDS, true))
			total_i += 1
			t += TOTAL_SECONDS
	t += STAMP_PAUSE_SECONDS
	steps.append(_step(t, STEP_STAMP, 0, STAMP_SECONDS))
	t += STAMP_SECONDS + NOTES_PAUSE_SECONDS
	steps.append(_step(t, STEP_NOTES, 0, NOTES_SECONDS))
	t += NOTES_SECONDS
	steps.append(_step(t, STEP_DONE, 0, 0.0))
	return steps

static func _step(at: float, kind: StringName, index: int, length: float, bell: bool = false) -> Dictionary:
	return {&"at": at, &"kind": kind, &"index": index, &"length": length, &"bell": bell}

## When the timeline is finished: the done step's time.
static func finish_time(steps: Array[Dictionary]) -> float:
	return float(steps.back()[&"at"]) if not steps.is_empty() else 0.0

## Where Space leaves the timeline: at its end, or later if already past it.
static func after_skip(elapsed: float, steps: Array[Dictionary]) -> float:
	return maxf(elapsed, finish_time(steps))

## What the screen shows `t` seconds in: {paper: 0..1 (slid up), lines: [per
## line, -1 not printed yet, else 0..1 how far its numbers have counted], totals:
## [the same per TOTAL], stamp: -1 not yet, else 0..1 how far it has landed,
## notes: 0..1 their alpha, done: bool}.
static func state_at(t: float, steps: Array[Dictionary]) -> Dictionary:
	var state: Dictionary = {&"paper": 0.0, &"lines": [], &"totals": [], &"stamp": -1.0, &"notes": 0.0,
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
			STEP_LINE:
				(state[&"lines"] as Array).append(p)
			STEP_TOTAL:
				(state[&"totals"] as Array).append(p)
			STEP_STAMP:
				state[&"stamp"] = p
			STEP_NOTES:
				state[&"notes"] = maxf(p, 0.0)
			STEP_DONE:
				state[&"done"] = p >= 0.0
	return state

## Each bill row's print fill in `state`: a line / TOTAL how far its numbers have
## counted (-1 before it prints; 1 past the state's list); every other row 1.
static func row_fills(rows: Array[Dictionary], state: Dictionary) -> Array[float]:
	var fills: Array[float] = []
	var line_i: int = 0
	var total_i: int = 0
	for row: Dictionary in rows:
		if LINE_ROWS.has(row[&"kind"]):
			fills.append(_fill(state[&"lines"], line_i))
			line_i += 1
		elif row[&"kind"] == ROW_TOTAL:
			fills.append(_fill(state[&"totals"], total_i))
			total_i += 1
		else:
			fills.append(1.0)
	return fills

static func _fill(fills: Array, index: int) -> float:
	return float(fills[index]) if index < fills.size() else 1.0

## Each bill row's alpha in `state`, `rows` as `bill_rows` gives them: the shop 1;
## a line / TOTAL its print fill × 4 (0 before it prints); the stamp its landing ×
## 3; the MVP, record and sign-off the notes' alpha; a rule or the table head the
## alpha of the first row after it that is neither, so it appears with the line
## under it (1 if none follows).
static func row_alphas(rows: Array[Dictionary], state: Dictionary) -> Array[float]:
	var fills: Array[float] = row_fills(rows, state)
	var own: Array[float] = []
	for r: int in rows.size():
		var kind: StringName = rows[r][&"kind"]
		if LINE_ROWS.has(kind) or kind == ROW_TOTAL:
			own.append(clampf(fills[r] * 4.0, 0.0, 1.0) if fills[r] >= 0.0 else 0.0)
		elif kind == ROW_STAMP:
			var land: float = float(state[&"stamp"])
			own.append(clampf(land * 3.0, 0.0, 1.0) if land >= 0.0 else 0.0)
		elif NOTE_ROWS.has(kind):
			own.append(float(state[&"notes"]))
		elif FOLLOW_ROWS.has(kind):
			own.append(-1.0)
		else:
			own.append(1.0)
	for i: int in range(own.size() - 1, -1, -1):
		if own[i] < 0.0:
			own[i] = own[i + 1] if i + 1 < own.size() else 1.0
	return own

## The Another feud / Back to the street buttons' alpha (PT12-0 REDO): hidden while
## the bill prints, they fade in with the notes after the stamp has landed.
static func button_alpha(state: Dictionary) -> float:
	return float(state[&"notes"])

## A raid label split around the family's display name (PT12-0 REDO: the row
## prints in charcoal ink, only the name in the family colour): [before, name,
## after]. A label without the name gives [label, "", ""].
static func label_parts(label: String, family: String) -> PackedStringArray:
	var at: int = label.rfind(family) if family != "" else -1
	if at < 0:
		return PackedStringArray([label, "", ""])
	return PackedStringArray([label.substr(0, at), family, label.substr(at + family.length())])

## A number `fill` of the way through counting up to `value` (not printed: 0).
static func shown(value: int, fill: float) -> int:
	return roundi(value * clampf(fill, 0.0, 1.0))

## One value of a counted row, `fill` of the way up: m:ss for a `clock` row, else
## the number.
static func cell_text(row: Dictionary, column: int, fill: float) -> String:
	var values: Array = row[&"values"]
	if column >= values.size():
		return ""
	var n: int = shown(int(values[column]), fill)
	return clock_text(n) if bool(row.get(&"clock", false)) else str(n)

## A raid row's right-hand text, `fill` of the way up: "5 – 3".
static func value_text(row: Dictionary, fill: float) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in (row[&"values"] as Array).size():
		parts.append(cell_text(row, i, fill))
	return " – ".join(parts)

## The shop header's small line: "06 Dec 2026 · 18:42" from a Time datetime dict
## (this machine's clock, to the minute).
static func meta_text(when: Dictionary) -> String:
	const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep",
		"Oct", "Nov", "Dec"]
	var month: int = clampi(int(when.get("month", 1)), 1, 12)
	return "%02d %s %d · %02d:%02d" % [int(when.get("day", 1)), MONTHS[month - 1],
		int(when.get("year", 2026)), int(when.get("hour", 0)), int(when.get("minute", 0))]

static func _row(kind: StringName, label: String, values: Array, note: String,
		team: StringName = &"") -> Dictionary:
	return {&"kind": kind, &"label": label, &"values": values, &"note": note, &"team": team, &"clock": false,
		&"teams": []}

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
## `rosters` (team id -> the lineup's player lines in slot order) name the MVP and
## the record (PT10-8). `seed_value` (PT14-6: the match seed) draws the receipt
## number, the record's tie-break and the sign-off (`receipt_picks`).
## Called every frame while the feud is over: rebuilds only when something shown
## changed, and the timeline restarts only when the panel opens.
func show_for(world: SimWorld, level: MatchLevel, can_rematch: bool, winner: StringName = &"",
		rosters: Dictionary = {}, tally: MatchTally = null, seed_value: int = 0) -> void:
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
	# PT19-8: a capture prints its sample counts whenever it has them (a mid-match
	# world always has some metres walked, which hid the MVP and Butterfingers lines).
	if not capture_stats.is_empty():
		for i: int in seats.size():
			stats[seats[i]] = capture_stats[i % capture_stats.size()].duplicate()
	_again.visible = can_rematch
	_wait.visible = not can_rematch
	var names: Dictionary = {}
	for team_id: StringName in members:
		var lines: Array = rosters.get(team_id, [])
		# PT16-2: by the body's slot (the roster lines are in slot order), since with
		# bots off a family may have bodies on some slots only.
		for entity_id: Variant in members[team_id]:
			var slot: int = world.get_entity(int(entity_id)).slot
			var words: Array[String] = FamilyLineup.slot_words(team_id, slot + 1)
			names[entity_id] = str(lines[slot]) if slot < lines.size() else words[slot]
	var raid_list: Array[Dictionary] = counted.raids()
	if raid_list.is_empty() and not capture_raids.is_empty():
		raid_list = capture_raids
	var picks: Dictionary = receipt_picks(seed_value)
	var meta: String = "%s · %s" % [meta_text(Time.get_datetime_dict_from_system()),
		Words.fill(&"receipt_number", "No. %06d", [int(picks[&"number"])])]
	# The sign-off's names: a drawn feud names the first family as the winner.
	var first: StringName = won if won != &"" else (order[0] if not order.is_empty() else &"")
	var other: StringName = first
	for team: StringName in order:
		if team != first:
			other = team
			break
	var signoff: String = closing_line(closing_lines(), seed_value, FamilyNames.name_of(first),
		FamilyNames.name_of(other))
	var rows: Array[Dictionary] = bill_rows(order, raid_list, meta, won, members, stats, names, signoff,
		int(picks[&"tie"]))
	var key: String = str(rows) + str(ArtTheme.palette_revision)
	if visible and key == _shown_key:
		return
	_shown_key = key
	_item_size = ITEM_SIZE
	_build(rows, colours)
	if is_inside_tree() and _receipt.get_combined_minimum_size().y > get_viewport().get_visible_rect().size.y:
		_item_size = ITEM_SIZE_SMALL
		_build(rows, colours)
	_steps = print_steps(rows)
	if not visible:
		visible = true
		_elapsed = 0.0
		UiTheme.open_layer(self, _root)
		UiTheme.focus_for_pad(_root)
	_apply(state_at(_elapsed, _steps))

## The panel's top control (PA-5: a pad focuses its first button).
func root() -> Control:
	return _root

func _build(rows: Array[Dictionary], colours: Dictionary[StringName, Color]) -> void:
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	_rows.clear()
	_row_nodes.clear()
	_row_values.clear()
	_stamp_holder = null
	for row: Dictionary in rows:
		_add_row(row, colours)

## A label `width` wide for a family column, right-aligned.
func _cell(content: String, size: int, colour: Color, bold: bool) -> Label:
	var cell: Label = _text(content, size, false, colour)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	cell.clip_text = true
	cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if bold:
		cell.add_theme_font_override("font", UiTheme.body_bold())
	return cell

## A highlight line: a small chip in the player's family colour (none without a
## family), then the text, wrapped.
func _highlight(row: Dictionary) -> Control:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	if row[&"team"] != &"":
		var chip: UiTheme.Swatch = UiTheme.Swatch.make(row[&"team"], Vector2(12.0, 12.0))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(chip)
	var words: Label = _text(str(row[&"label"]), _item_size, false, INK)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A width to wrap at, so its minimum height is its real one (not a word a line).
	words.custom_minimum_size = Vector2(CARD_WIDTH - 90.0, 0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if row[&"kind"] == ROW_MVP:
		words.add_theme_font_override("font", UiTheme.body_bold())
	# PT15-4 REDO: the MVP's why on its own soft line under the name.
	if str(row[&"note"]) == "":
		line.add_child(words)
		return line
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(words)
	var why: Label = _text(str(row[&"note"]), _item_size, false, INK_SOFT)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size = Vector2(CARD_WIDTH - 90.0, 0.0)
	stack.add_child(why)
	line.add_child(stack)
	return line

## One bill row on the paper. The shop header: the name centred in the display
## font, the date line and number small under it. A raid line: label in ink with
## only the winner's name in its colour, the scores right. The table head: the
## family names in their colours (bold, wrapping) over their columns. A table row:
## label left, one number per family column. TOTAL BUNDLES: the same, bold. A rule:
## a dashed line. The stamp: UiTheme.stamp, tilted. The MVP / record: `_highlight`.
## The sign-off: small soft ink, centred, wrapped.
func _add_row(row: Dictionary, colours: Dictionary[StringName, Color]) -> void:
	var kind: StringName = row[&"kind"]
	var label: String = str(row[&"label"])
	var values: Array[Label] = []
	var node: Control = null
	if kind == ROW_SHOP:
		var shop: Label = _text(label, SHOP_SIZE, true, INK)
		shop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(shop)
		var meta: Label = _text(str(row[&"note"]), ROW_SIZE - 1, false, INK_SOFT)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_blocks.add_child(meta)
		if str(row.get(&"feud", "")) != "":
			var feud: Label = _text(str(row[&"feud"]), ROW_SIZE - 1, false, INK_SOFT)
			feud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_blocks.add_child(feud)
	elif kind == ROW_RAID:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		var team: StringName = row[&"team"]
		var family: String = FamilyNames.name_of(team) if team != &"" else ""
		var parts: PackedStringArray = label_parts(label, family)
		for k: int in parts.size():
			if parts[k] == "":
				continue
			var tint: Color = _ink(colours.get(team, INK)) if k == 1 else INK
			var piece: Label = _text(parts[k], _item_size, false, tint)
			if k == 1:
				piece.add_theme_font_override("font", UiTheme.body_bold())
			line.add_child(piece)
		# PT19-8: the score and time are in the label now; the line reads left to right.
		var slack: Control = Control.new()
		slack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(slack)
		_blocks.add_child(line)
		node = line
	elif kind == ROW_HEAD:
		var line: HBoxContainer = HBoxContainer.new()
		# PT15-4 REDO: a gap between the family columns (the second chip touched the
		# first name).
		line.add_theme_constant_override("separation", COLUMN_GAP)
		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(spacer)
		for team: StringName in row[&"teams"]:
			# PA-1: a small chip in the family colour before the name (PT19-7: with
			# its family's pattern when the Colour-blind patterns are on).
			var head: HBoxContainer = HBoxContainer.new()
			head.add_theme_constant_override("separation", 6)
			head.alignment = BoxContainer.ALIGNMENT_END
			head.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
			var chip: UiTheme.Swatch = UiTheme.Swatch.make(team, Vector2(12.0, 12.0))
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(chip)
			var named: Label = _text(FamilyNames.name_of(team), ROW_SIZE - 1, false, _ink(colours.get(team, INK)))
			named.add_theme_font_override("font", UiTheme.body_bold())
			named.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			named.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			named.custom_minimum_size = Vector2(COLUMN_WIDTH - 18.0, 0.0)
			head.add_child(named)
			line.add_child(head)
		_blocks.add_child(line)
		node = line
	elif kind == ROW_TABLE or kind == ROW_TOTAL:
		var bold: bool = kind == ROW_TOTAL
		var size: int = ROW_SIZE if bold else _item_size
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", COLUMN_GAP)
		var named: Label = _text(label, size, false, INK)
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.clip_text = true
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if bold:
			named.add_theme_font_override("font", UiTheme.body_bold())
		line.add_child(named)
		for column: int in (row[&"values"] as Array).size():
			var cell: Label = _cell(cell_text(row, column, 1.0), size, INK, bold)
			line.add_child(cell)
			values.append(cell)
		_blocks.add_child(line)
		node = line
	elif kind == ROW_MVP or kind == ROW_RECORD:
		node = _highlight(row)
		_blocks.add_child(node)
	elif kind == ROW_SIGNOFF:
		var line_off: Label = _text(label, ROW_SIZE - 1, false, INK_SOFT)
		line_off.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line_off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_off.custom_minimum_size = Vector2(CARD_WIDTH - 60.0, 0.0)
		_blocks.add_child(line_off)
		node = line_off
	elif kind == ROW_STAMP:
		var words: Label = _text(label, STAMP_SIZE, true, UiTheme.STAMP_INK)
		_stamp_holder = UiTheme.stamp(words, STAMP_WIDTH, STAMP_TILT_DEG)
		_blocks.add_child(_stamp_holder)
		node = _stamp_holder
	else:
		node = _dashed()
		_blocks.add_child(node)
	_rows.append(row)
	_row_nodes.append(node)
	_row_values.append(values)

func _process(delta: float) -> void:
	if not visible or _steps.is_empty():
		return
	var before: float = _elapsed
	_elapsed = _frozen if _frozen >= 0.0 else _elapsed + delta
	if _elapsed > before and _frozen < 0.0:
		for step: Dictionary in _steps:
			var at: float = float(step[&"at"])
			if at > before and at <= _elapsed:
				if bool(step.get(&"bell", false)):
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

## Puts the screen in `state`: the bill's slide, each printed row and its counted
## numbers, the stamp's landing, and the buttons' alpha and focus (none until
## done, so Space never presses one).
func _apply(state: Dictionary) -> void:
	var paper: float = float(state[&"paper"])
	var eased: float = 1.0 - pow(1.0 - paper, 3.0)
	var drop: float = (1.0 - eased) * get_viewport().get_visible_rect().size.y if is_inside_tree() else 0.0
	_receipt.offset_top = drop
	_receipt.offset_bottom = drop
	var alphas: Array[float] = row_alphas(_rows, state)
	var fills: Array[float] = row_fills(_rows, state)
	for r: int in _row_nodes.size():
		if _row_nodes[r] != null:
			_row_nodes[r].modulate.a = alphas[r]
		var labels: Array = _row_values[r]
		if labels.is_empty():
			continue
		if _rows[r][&"kind"] == ROW_RAID:
			(labels[0] as Label).text = value_text(_rows[r], fills[r])
		else:
			for column: int in labels.size():
				(labels[column] as Label).text = cell_text(_rows[r], column, fills[r])
	if _stamp_holder != null:
		var land: float = float(state[&"stamp"])
		var inner: Control = _stamp_holder.get_child(0) as Control
		if inner != null:
			var s: float = lerpf(STAMP_FROM_SCALE, 1.0, maxf(land, 0.0) * maxf(land, 0.0))
			inner.scale = Vector2(s, s)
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
