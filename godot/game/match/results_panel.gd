class_name ResultsPanel
extends CanvasLayer
## Shown at MATCH_END in place of the headline. Reads the confirmed world only.
##
## PT6-10: a till receipt. PT7-3: a simpler one. PT8-3: a plain bill. PT11-6: in a
## real bill's order. PT12-3: a printing bill, split in two. PT14-6: itemised.
## PT15-4: ONE bill, every number once, the totals adding up (`bill_rows`).
## PT20-3 (REVIEW): the user's till-receipt layout, line for line, as a grid of
## RECEIPT_COLUMNS monospaced characters (`row_text`; labels left, numbers right):
##   CASH GRAB; this machine's date and time and the receipt number; a rule; one
##   line per raid ("RAID 1   GREEN FAMILY     7-0     1:09"; DRAW); FEUD TIME; a
##   double rule; the family heads with their colour squares; BUSTS (the other
##   family's times busted), RESCUES, TIME IN JAIL (m:ss, the members summed); a
##   rule; TOTAL BUNDLES (the raid scores added up); a double rule; the red WINNER
##   stamp over a gap ("DRAWN" for a level feud); MVP and BUTTERFINGERS with dot
##   leaders; a rule; NO REFUNDS...; a barcode. PT21-7: the user's shorter layout
##   (no branch, SERVED BY, till, sign-off, thank-you or award details). Black ink
##   on grainy off-white paper; only the stamp and the two squares in colour. Long
##   names are cut with "…" so the columns never break. The number is drawn from the
##   match seed, so every machine prints the same. The Another feud / Back to the
##   street buttons sit below.
## It prints (`print_steps`, `state_at`): the paper slides up, each raid and table
## line prints in turn with its numbers counting up, the TOTAL counts up, the stamp
## thumps down (the one sound the receipt makes), the award lines, footer and buttons fade in.
## Space skips to the finished state; the buttons take no focus until then, so
## that Space can never press one. No awards on it. No confetti (D2).

signal play_again
signal main_menu
## A placeless sound to play (GameAudio.play_flat): only STAMP_CUE (PT23-2).
signal sound(event: StringName)
## PT22-2: the sounds this receipt will play, asked for as it opens, so that none
## is loaded on the frame it plays (GameAudio.prepare).
signal prepare_sounds(events: Array[StringName])

## PT22-3 (REVIEW): wide enough for the grid at ITEM_SIZE (38 x 0.6 x 22 = 502 px)
## plus PAPER_MARGIN each side.
const CARD_WIDTH: float = 590.0
## The bill's column centre, as a share of the screen width.
const RECEIPT_CENTRE: float = 0.5
## PT20-3 (REVIEW): off-white thermal paper with a faint grain, near-black ink.
const PAPER: Color = Color(0.957, 0.945, 0.91)
const INK: Color = Color(0.10, 0.10, 0.10)
## The grain: dark specks, each up to this alpha (about 2 % on average).
const GRAIN_ALPHA: float = 0.07
const GRAIN_SIZE: int = 128
## Between the paper's edge and the print, left and right.
const PAPER_MARGIN: float = 44.0
## PT22-3: above the shop name and below the barcode.
const PAPER_TOP: float = 20.0
const PAPER_BOTTOM: float = 12.0
## The receipt is a grid this many characters wide (the user's layout).
const RECEIPT_COLUMNS: int = 38
## The table: one value column per family, right-aligned, this wide; the label
## takes the rest.
const VALUE_COLUMNS: int = 10
## A raid line: "RAID n" padded, the winner's name, the score, the time.
const RAID_TAG_COLUMNS: int = 9
const RAID_NAME_COLUMNS: int = 14
const RAID_SCORE_COLUMNS: int = 5
const RAID_TIME_COLUMNS: int = 9
## Dot leaders have at least this many dots.
const LEADER_DOTS: int = 2
## The family colour squares stand in for this character in the head's text.
const SQUARE: String = "■"
const ELLIPSIS: String = "…"
## The lines' print. Courier Prime advances 0.6 em: 22 px prints 38 characters in
## 502 px. PT22-3: when the bill would not fit the screen the WHOLE receipt is
## scaled down (`fit_scale`), never the type alone.
const ITEM_SIZE: int = 22
## PT23-2 (REVIEW): rows print this many line heights apart (PT22-3's 1.5 made the paper too
## tall; the first receipt had 1.0), and every rule has RULE_SPACE of a line above it and the
## same below it (no full blank lines between sections).
const LINE_PITCH: float = 1.2
const RULE_SPACE: float = 0.5
## The dashed rule's own height, without the blank line.
const RULE_HEIGHT: float = 8.0
## The fit leaves this much screen above and below the receipt and its buttons.
const FIT_MARGIN: float = 12.0
const TOOTH: float = 9.0
const SHOP_SIZE: int = 34
## PT22-3: 26 -> 28 and 380 -> 420 with the larger print and wider card.
const STAMP_SIZE: int = 28
const STAMP_WIDTH: float = 420.0
const STAMP_TILT_DEG: float = -8.0
## The gap after TOTAL that the stamp is pressed over: the tilted one-line label
## spans about ±40 px about its centre at -8° (only the box's corners reach the
## rules either side). PT22-3: 82 -> 120; PT23-2: 112 (a little more room than the other sections).
const STAMP_GAP: float = 112.0
## The stamp's words on one line: its type shrinks for a long name, to this least.
const STAMP_SIZE_LEAST: int = 14
## Courier Prime's advance, a share of the font size.
const MONO_ADVANCE: float = 0.6

## The timeline (PT12-3, presentation constants). Seconds.
const PAPER_SECONDS: float = 0.5
## Lines print this far apart, each counting up over LINE_COUNT_SECONDS; with many
## lines both shrink so the whole print stays within PRINT_LIMIT_SECONDS.
const LINE_GAP_SECONDS: float = 0.3
const LINE_COUNT_SECONDS: float = 0.25
const PRINT_LIMIT_SECONDS: float = 7.0
const TOTAL_SECONDS: float = 0.8
const STAMP_PAUSE_SECONDS: float = 0.3
## PT22-2: the stamp comes down exactly as the newspaper's "RICH!" does
## (FrontPage.STAMP_DROP / STAMP_FROM): from STAMP_FROM_SCALE to 1 over
## STAMP_SECONDS along u², its alpha min(1, 3u) (fully visible a third of the way
## down), and its sound (STAMP_CUE, the newspaper's own entry) on the frame it
## reaches full size, the same frame as the ink and the start of the shake (PT21-8).
const STAMP_SECONDS: float = 0.12
const NOTES_PAUSE_SECONDS: float = 0.3
const NOTES_SECONDS: float = 0.4
## The stamp lands from this scale to 1.
const STAMP_FROM_SCALE: float = 1.6
## The stamp's sound: GameAudio's &"page_stamp", the newspaper's stamp (PT22-2). PT23-2:
## it is the ONLY sound the receipt plays (the till bell and the old &"stamp"
## entry are gone).
const STAMP_CUE: StringName = &"page_stamp"
## PT21-8: the paper's tiny jolt as the stamp lands: up to STAMP_SHAKE_PX, dying
## away over STAMP_SHAKE_SECONDS (well inside the pause before the notes).
const STAMP_SHAKE_SECONDS: float = 0.12
const STAMP_SHAKE_PX: float = 3.0

## Step kinds `print_steps` returns, in this order.
const STEP_PAPER: StringName = &"paper"
const STEP_LINE: StringName = &"line"
const STEP_TOTAL: StringName = &"total"
const STEP_STAMP: StringName = &"stamp"
## The award lines, the footer and the buttons fade in.
const STEP_NOTES: StringName = &"notes"
const STEP_DONE: StringName = &"done"

## Row kinds `bill_rows` returns.
const ROW_SHOP: StringName = &"shop"
## The date and time (`label`) and the receipt number (`right`).
const ROW_META: StringName = &"meta"
const ROW_RULE: StringName = &"rule"
## A double ("=") rule.
const ROW_DOUBLE: StringName = &"double"
## One raid: "RAID N" (`label`), the winner's name or DRAW (`who`), both families'
## scores in column order (`values`), its length in seconds (`seconds`, 0 none).
const ROW_RAID: StringName = &"raid"
## FEUD TIME: the raids' playing time added up (`values` [seconds], `clock`).
const ROW_FEUD: StringName = &"feud"
## The table's column heads: the families (`teams`), their short names (`heads`).
const ROW_HEAD: StringName = &"head"
## A table row: its label and one value per family (`clock`: seconds, as m:ss).
const ROW_TABLE: StringName = &"table"
const ROW_TOTAL: StringName = &"total"
const ROW_STAMP: StringName = &"stamp"
## The award lines (`label` the award, `who` the player) and the footer; fade in
## after the stamp.
const ROW_MVP: StringName = &"mvp"
const ROW_RECORD: StringName = &"record"
const ROW_FOOTER: StringName = &"footer"
## Rows that print as a line (STEP_LINE), in order.
const LINE_ROWS: Array[StringName] = [ROW_RAID, ROW_FEUD, ROW_TABLE]
## Rows that show with the first printed row after them.
const FOLLOW_ROWS: Array[StringName] = [ROW_RULE, ROW_DOUBLE, ROW_HEAD]
## Rows that fade in with STEP_NOTES.
const NOTE_ROWS: Array[StringName] = [ROW_MVP, ROW_RECORD, ROW_FOOTER]

## The table's rows in order: id, words.cfg key, fallback, m:ss.
const TABLE_ITEMS: Array[Array] = [
	[&"busts_made", &"bill_busts_made", "BUSTS", false],
	[&"rescues", &"bill_rescues", "RESCUES", false],
	[&"jail_seconds", &"bill_jail_time", "TIME IN JAIL", true],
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

## Mixed into the match seed so the receipt's picks are not tied to the end
## sequence's (EndSequence.SEED_MIX) or the lineup's.
const RECEIPT_MIX: int = 0x2EC317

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
## The lines' print size.
var _item_size: int = ITEM_SIZE
## PT22-3: the whole receipt's scale (1, or less when it would not fit the screen).
var _fit: float = 1.0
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
	# PT22-3: taller than the screen it grows both ways from the middle, and the fit
	# scale shrinks it about its own centre.
	_receipt.grow_vertical = Control.GROW_DIRECTION_BOTH
	_receipt.resized.connect(func() -> void: _receipt.pivot_offset = _receipt.size * 0.5)
	_receipt.add_child(_torn_edge(true))
	var paper: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.content_margin_left = PAPER_MARGIN
	style.content_margin_right = PAPER_MARGIN
	style.content_margin_top = PAPER_TOP
	style.content_margin_bottom = PAPER_BOTTOM
	paper.add_theme_stylebox_override("panel", style)
	# PT20-3: the thermal paper's faint grain over the plain fill, under the print.
	paper.draw.connect(func() -> void:
		var grain: Texture2D = _grain()
		var y: float = 0.0
		while y < paper.size.y:
			var x: float = 0.0
			while x < paper.size.x:
				var cell: Vector2 = Vector2(minf(GRAIN_SIZE, paper.size.x - x), minf(GRAIN_SIZE, paper.size.y - y))
				paper.draw_texture_rect_region(grain, Rect2(Vector2(x, y), cell), Rect2(Vector2.ZERO, cell))
				x += GRAIN_SIZE
			y += GRAIN_SIZE)
	_receipt.add_child(paper)
	_receipt.add_child(_torn_edge(false))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	paper.add_child(column)
	_blocks = VBoxContainer.new()
	# PT22-3: the gap between rows (LINE_PITCH), set in `_build` from the print size.
	_blocks.add_theme_constant_override("separation", 0)
	# As wide as the print's grid, centred on the paper (the rules span the grid).
	_blocks.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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

## A line (or lines) of the receipt's print: monospaced, black ink, no wrapping
## (the text is already laid out on the character grid).
func _print(content: String, size: int, bold: bool) -> Label:
	var made: Label = Label.new()
	made.text = content
	made.add_theme_font_override("font", UiTheme.mono_bold() if bold else UiTheme.mono_font())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", INK)
	made.add_theme_constant_override("line_spacing", 0)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made

static var _grain_texture: Texture2D = null

## The paper's grain: GRAIN_SIZE square, dark specks of random strength (a fixed
## seed, so every receipt has the same paper), made once.
static func _grain() -> Texture2D:
	if _grain_texture != null:
		return _grain_texture
	var image: Image = Image.create(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x7A1E
	for y: int in GRAIN_SIZE:
		for x: int in GRAIN_SIZE:
			var r: float = rng.randf()
			image.set_pixel(x, y, Color(0.25, 0.22, 0.16, r * r * GRAIN_ALPHA))
	_grain_texture = ImageTexture.create_from_image(image)
	return _grain_texture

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

## One printed line's height at the print size.
func _line_height() -> float:
	return UiTheme.mono_font().get_height(_item_size)

## A dashed rule across the print's width (`double`: two, for the "=" rules), in
## the middle of a box RULE_SPACE of a line clear above and below it (PT23-2).
func _dashed(double: bool = false) -> Control:
	var rule: Control = Control.new()
	# The rows' own gap (LINE_PITCH) already sits either side of the rule's box.
	rule.custom_minimum_size = Vector2(0.0,
			RULE_HEIGHT + roundf(_line_height() * 2.0 * (RULE_SPACE - (LINE_PITCH - 1.0))))
	rule.draw.connect(func() -> void:
		var y: float = rule.size.y * 0.5
		var ys: Array[float] = [y]
		if double:
			ys = [y - 2.0, y + 2.0]
		for at: float in ys:
			rule.draw_dashed_line(Vector2(0.0, at), Vector2(rule.size.x, at), INK, 1.5, 6.0))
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

## The receipt's random picks from `seed_value` (the match seed, the same on every
## machine): one generator seeded `seed_value ^ RECEIPT_MIX`, drawn in this fixed
## order, one draw each: {number: 1..999999, tie: a raw draw (the record line's
## tie-break; PT14-6's charge draw)}. (PT21-7: the sign-off's draw and the till
## are gone; the number and tie are drawn as before.)
static func receipt_picks(seed_value: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value ^ RECEIPT_MIX
	var number: int = int(rng.randi() % 999999) + 1
	var tie: int = int(rng.randi())
	return {&"number": number, &"tie": tie}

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
			return "%s · %s · %s" % [Words.say(&"record_dropped", "BUTTERFINGERS"), who, dropped_note(record)]
	return ""

## PT19-8: the Butterfingers award's why, "dropped 3 bundles when busted" (PT20-3:
## under the award line, like the MVP's counts).
static func dropped_note(record: Dictionary) -> String:
	var dropped: int = int(float(record.get(&"value", 0.0)))
	return Words.say(&"record_dropped_note_one", "dropped 1 bundle when busted") if dropped == 1 \
		else Words.fill(&"record_dropped_note", "dropped %d bundles when busted", [dropped])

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

## A raid's score, each family's banked bundles in column order: "7-1" (PT20-3: a
## plain hyphen, as a till prints it).
static func score_text(scores: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for n: Variant in scores:
		parts.append(str(int(n)))
	return "-".join(parts)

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

## The bill's rows (PT15-4; PT20-3 the user's layout), a pure function so the test
## needs no UI, in order:
##   SHOP (CASH GRAB); META (label `meta`, this machine's date and time; right
##   "No. <number>"); when a raid ended, a rule and one RAID row per entry of
##   `raid_list` (label "RAID <its position>", who the winner's name in capitals or
##   DRAW, values each family's banked bundles in `order` (also `scores`), seconds
##   its playing time from `ticks`, 0 when none); when the raids' ticks add up to a
##   second or more, FEUD (in whole seconds, m:ss); a double rule; the HEAD (`teams`
##   = `order`, `heads` their short names); the TABLE rows (TABLE_ITEMS, values per
##   family, `table_values`); a rule; TOTAL BUNDLES (values: MatchTally.total_banked
##   per family, the sum of its RAID scores); a double rule; the STAMP ("WINNER ·
##   <FAMILY>" naming `winner`, "DRAWN" for ""); the MVP (MatchTally.pick_mvp by
##   `weights` over every player in seat order: who its name in capitals, team its
##   family; nobody scored: who NOBODY SCORED); Butterfingers (PT19-8,
##   `butterfingers`, left out when none); a rule; the FOOTER (NO REFUNDS...).
##   `names` maps an entity id to its line ("Mom - Ana"; missing "Member n"). Each
##   row is {kind, label, values: Array[int], note, team, clock: bool (values are
##   seconds, printed m:ss), teams, who, right}; `row_text` lays one out on the grid.
static func bill_rows(order: Array[StringName], raid_list: Array, meta: String, winner: StringName,
		members: Dictionary, stats: Dictionary, names: Dictionary = {},
		weights: Dictionary[StringName, int] = {}, number: int = 0) -> Array[Dictionary]:
	var scoring: Dictionary[StringName, int] = weights if not weights.is_empty() else MatchTally.mvp_weights()
	var rows: Array[Dictionary] = []
	rows.append(_row(ROW_SHOP, Words.say(&"receipt_shop", "CASH GRAB"), [], ""))
	var dated: Dictionary = _row(ROW_META, meta, [], "")
	dated[&"right"] = Words.fill(&"receipt_number", "No. %06d", [number])
	rows.append(dated)
	if not raid_list.is_empty():
		rows.append(_row(ROW_RULE, "", [], ""))
	var feud_ticks: int = 0
	for i: int in raid_list.size():
		var entry: Dictionary = raid_list[i]
		var won: StringName = entry.get(&"winner", &"")
		var scores: Array[int] = []
		for team: StringName in order:
			scores.append(int((entry.get(&"banked", {}) as Dictionary).get(team, 0)))
		var raid_row: Dictionary = _row(ROW_RAID, Words.fill(&"bill_raid", "RAID %d", [i + 1]), scores, "", won)
		raid_row[&"who"] = FamilyNames.name_of(won).to_upper() if won != &"" \
			else Words.say(&"bill_raid_draw", "DRAW")
		raid_row[&"scores"] = scores
		var ticks: int = maxi(int(entry.get(&"ticks", 0)), 0)
		raid_row[&"seconds"] = ticks / SimWorld.TICKS_PER_SECOND
		feud_ticks += ticks
		rows.append(raid_row)
	# PT19-8: the whole feud's playing time, the raids' ticks added up (none before a
	# raid ended).
	if feud_ticks / SimWorld.TICKS_PER_SECOND > 0:
		var feud: Dictionary = _row(ROW_FEUD, Words.say(&"bill_feud_time", "FEUD TIME"),
			[feud_ticks / SimWorld.TICKS_PER_SECOND], "")
		feud[&"clock"] = true
		rows.append(feud)
	rows.append(_row(ROW_DOUBLE, "", [], ""))
	var head: Dictionary = _row(ROW_HEAD, "", [], "")
	head[&"teams"] = order.duplicate()
	head[&"heads"] = order.map(func(team: StringName) -> String: return short_family(FamilyNames.name_of(team)))
	rows.append(head)
	var table: Dictionary = table_values(order, members, stats)
	for item: Array in TABLE_ITEMS:
		var values: Array[int] = []
		for team: StringName in order:
			values.append(int((table[team] as Dictionary)[item[0]]))
		var row: Dictionary = _row(ROW_TABLE, Words.say(item[1], item[2]), values, "")
		row[&"clock"] = bool(item[3])
		rows.append(row)
	rows.append(_row(ROW_RULE, "", [], ""))
	var totals: Array[int] = []
	for team: StringName in order:
		totals.append(MatchTally.total_banked(raid_list, team))
	rows.append(_row(ROW_TOTAL, Words.say(&"bill_total_bundles", "TOTAL BUNDLES"), totals, ""))
	rows.append(_row(ROW_DOUBLE, "", [], ""))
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
	var award: Dictionary = _row(ROW_MVP, Words.say(&"bill_mvp", "MVP"), [], "")
	award[&"who"] = Words.say(&"bill_mvp_none", "NOBODY SCORED")
	if mvp != SimEntity.NO_ENTITY:
		award = _row(ROW_MVP, Words.say(&"bill_mvp", "MVP"), [], "", team_of[mvp])
		award[&"who"] = str(name_of.call(mvp)).to_upper()
	rows.append(award)
	# PT19-8: the one other award line, Butterfingers (left out when nobody dropped).
	var record: Dictionary = butterfingers(players, stats)
	if not record.is_empty():
		var player: int = int(record[&"player"])
		var fingers: Dictionary = _row(ROW_RECORD, Words.say(&"record_dropped", "BUTTERFINGERS"), [], "",
			team_of[player])
		fingers[&"who"] = str(name_of.call(player)).to_upper()
		rows.append(fingers)
	rows.append(_row(ROW_RULE, "", [], ""))
	rows.append(_row(ROW_FOOTER, Words.say(&"receipt_refunds", "NO REFUNDS · NO RETURNS · NO MERCY"), [], ""))
	return rows

## A family's display name for a column head: without the trailing " Family", in
## capitals ("Green Family" -> "GREEN").
static func short_family(display_name: String) -> String:
	var words: PackedStringArray = display_name.strip_edges().split(" ", false)
	if words.size() > 1 and words[words.size() - 1].to_lower() == FamilyNames.SUFFIX.to_lower():
		words.remove_at(words.size() - 1)
	return " ".join(words).to_upper()

# ---- the character grid (PT20-3) ----

## `text` cut to `width` characters, its last one "…" when it was longer.
static func fit(text: String, width: int) -> String:
	if width <= 0:
		return ""
	if text.length() <= width:
		return text
	return text.substr(0, width - 1) + ELLIPSIS

## `text` fitted and padded with spaces to exactly `width`, at the left / right.
static func pad_right(text: String, width: int) -> String:
	return fit(text, width).rpad(width)

static func pad_left(text: String, width: int) -> String:
	return fit(text, width).lpad(width)

## `text` fitted and centred in exactly `width` (an odd space goes to the right).
static func centred(text: String, width: int) -> String:
	var cut: String = fit(text, width)
	return (" ".repeat((width - cut.length()) / 2) + cut).rpad(width)

## One receipt line exactly `width` wide: `left` at the left edge, `right` at the
## right, at least one space between; `left` is cut ("…") to make room, and
## `right` only when it alone is too wide.
static func receipt_line(left: String, right: String, width: int) -> String:
	var r: String = fit(right, width)
	var room: int = width - r.length() - (1 if r != "" and left != "" else 0)
	var l: String = fit(left, maxi(room, 0))
	return l + " ".repeat(maxi(width - l.length() - r.length(), 0)) + r

## "MVP ........ NAME": `left`, a space, dot leaders, a space, `right`, exactly
## `width`; at least LEADER_DOTS dots, `right` cut ("…") to keep them.
static func leader(left: String, right: String, width: int) -> String:
	var r: String = fit(right, maxi(width - left.length() - 2 - LEADER_DOTS, 1))
	var dots: int = maxi(width - left.length() - r.length() - 2, 0)
	return fit(left + " " + ".".repeat(dots) + " " + r, width)

## A bill row as printed on the grid, `fill` of the way through counting its
## numbers up (1: finished), `width` characters a line ("\n" between a row's lines):
##   FOOTER centred; SHOP its label (printed large, centred by the label);
##   META `receipt_line(label, right)`; RAID "RAID 1" in RAID_TAG_COLUMNS,
##   the name in RAID_NAME_COLUMNS, a space, the score right in RAID_SCORE_COLUMNS,
##   the time right in RAID_TIME_COLUMNS; FEUD `receipt_line(label, m:ss)`; HEAD
##   blank under the labels, then per family SQUARE + " " + its short name, right in
##   VALUE_COLUMNS; TABLE / TOTAL the label left, then each value right in
##   VALUE_COLUMNS; MVP / RECORD `leader(label, who)` (PT21-7: no note under it);
##   RULE "-" and DOUBLE "=" across; STAMP its label.
static func row_text(row: Dictionary, fill: float = 1.0, width: int = RECEIPT_COLUMNS) -> String:
	var label: String = str(row.get(&"label", ""))
	var values: Array = row.get(&"values", [])
	match row[&"kind"]:
		ROW_FOOTER:
			return centred(label, width)
		ROW_META:
			return receipt_line(label, str(row.get(&"right", "")), width)
		ROW_RAID:
			var counted: Array[int] = []
			for n: Variant in values:
				counted.append(shown(int(n), fill))
			var seconds: int = int(row.get(&"seconds", 0))
			var name_width: int = maxi(width - RAID_TAG_COLUMNS - 1 - RAID_SCORE_COLUMNS - RAID_TIME_COLUMNS, 1)
			return pad_right(label, RAID_TAG_COLUMNS) + pad_right(str(row.get(&"who", "")), name_width) + " " \
				+ pad_left(score_text(counted), RAID_SCORE_COLUMNS) \
				+ pad_left(clock_text(seconds) if seconds > 0 else "", RAID_TIME_COLUMNS)
		ROW_FEUD:
			return receipt_line(label, cell_text(row, 0, fill), width)
		ROW_HEAD:
			var heads: Array = row.get(&"heads", [])
			var line: String = " ".repeat(maxi(width - VALUE_COLUMNS * heads.size(), 0))
			for head: Variant in heads:
				line += pad_left(SQUARE + " " + fit(str(head), VALUE_COLUMNS - 2), VALUE_COLUMNS)
			return line
		ROW_TABLE, ROW_TOTAL:
			var line: String = pad_right(label, maxi(width - VALUE_COLUMNS * values.size(), 0))
			for column: int in values.size():
				line += pad_left(cell_text(row, column, fill), VALUE_COLUMNS)
			return line
		ROW_MVP, ROW_RECORD:
			return leader(label, str(row.get(&"who", "")), width)
		ROW_RULE:
			return "-".repeat(width)
		ROW_DOUBLE:
			return "=".repeat(width)
	return label

## The printing timeline for `rows` (as `bill_rows` gives them): [{at, kind,
## index, length}] in row order, times strictly rising. The paper slides up;
## each line (LINE_ROWS) prints a gap after the last, counting up; each TOTAL
## counts up over TOTAL_SECONDS; a pause, the stamp lands over STAMP_SECONDS; a
## pause, the notes (awards, footer, buttons) fade in; done. The gap is
## LINE_GAP_SECONDS (counting LINE_COUNT_SECONDS) unless the lines would push the
## whole print past PRINT_LIMIT_SECONDS: then both shrink to fit.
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
			steps.append(_step(t, STEP_TOTAL, total_i, TOTAL_SECONDS))
			total_i += 1
			t += TOTAL_SECONDS
	t += STAMP_PAUSE_SECONDS
	steps.append(_step(t, STEP_STAMP, 0, STAMP_SECONDS))
	t += STAMP_SECONDS + NOTES_PAUSE_SECONDS
	steps.append(_step(t, STEP_NOTES, 0, NOTES_SECONDS))
	t += NOTES_SECONDS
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

## When a step's sound plays: the stamp when it LANDS (PT21-8: the end of its
## STAMP_SECONDS, not the start); -1 for none (PT23-2: no other step has a sound).
static func cue_time(step: Dictionary) -> float:
	if step[&"kind"] == STEP_STAMP:
		return float(step[&"at"]) + float(step[&"length"])
	return -1.0

## The sounds to play on a frame that moved the timeline from `before` to `now`
## seconds: each step whose `cue_time` is in (before, now], in order (only
## STAMP_CUE). A jump past a cue (Space) is a frame like any other, so the caller
## only asks for frames that ran (see `_process`).
static func cues_between(before: float, now: float, steps: Array[Dictionary]) -> Array[StringName]:
	var cues: Array[StringName] = []
	for step: Dictionary in steps:
		var at: float = cue_time(step)
		if at > before and at <= now:
			cues.append(STAMP_CUE)
	return cues

## What the screen shows `t` seconds in: {paper: 0..1 (slid up), lines: [per
## line, -1 not printed yet, else 0..1 how far its numbers have counted], totals:
## [the same per TOTAL], stamp: -1 not yet, else 0..1 how far it has landed (1 only
## once landed), ink: bool landed (PT21-8: from the stamp's `cue_time` on, the
## same test as its sound), shake: 0..1 the landing jolt left (1 on the landing,
## 0 after STAMP_SHAKE_SECONDS), notes: 0..1 their alpha, done: bool}.
static func state_at(t: float, steps: Array[Dictionary]) -> Dictionary:
	var state: Dictionary = {&"paper": 0.0, &"lines": [], &"totals": [], &"stamp": -1.0, &"ink": false,
		&"shake": 0.0, &"notes": 0.0, &"done": false}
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
				var land: float = cue_time(step)
				var inked: bool = t >= land
				state[&"ink"] = inked
				state[&"stamp"] = 1.0 if inked else (minf(p, 0.999) if p >= 0.0 else -1.0)
				var since: float = t - land
				state[&"shake"] = 1.0 - since / STAMP_SHAKE_SECONDS \
					if inked and since < STAMP_SHAKE_SECONDS else 0.0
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
## 3 in the air (PT22-2: the newspaper's, full a third of the way down), 1 once
## inked; the MVP, record and footer the notes' alpha; a rule or the table head the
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
			if bool(state.get(&"ink", land >= 1.0)):
				own.append(1.0)
			else:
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

## The paper's jolt for `shake` (state_at: 1 on the landing frame, falling to 0):
## pressed straight down STAMP_SHAKE_PX on the landing, then a few dying wobbles.
## Zero only once the shake is over.
static func shake_offset(shake: float) -> Vector2:
	if shake <= 0.0:
		return Vector2.ZERO
	var phase: float = 1.0 - shake
	return STAMP_SHAKE_PX * shake * Vector2(0.6 * sin(phase * TAU * 2.5), cos(phase * TAU * 3.0))

## The Another feud / Back to the street buttons' alpha (PT12-0 REDO): hidden while
## the bill prints, they fade in with the notes after the stamp has landed.
static func button_alpha(state: Dictionary) -> float:
	return float(state[&"notes"])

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

## The receipt's date line: "19 DEC 2026  21:09" from a Time datetime dict (this
## machine's clock, to the minute; PT20-3: capitals, two spaces before the time).
static func meta_text(when: Dictionary) -> String:
	const MONTHS: Array[String] = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP",
		"OCT", "NOV", "DEC"]
	var month: int = clampi(int(when.get("month", 1)), 1, 12)
	return "%02d %s %d  %02d:%02d" % [int(when.get("day", 1)), MONTHS[month - 1],
		int(when.get("year", 2026)), int(when.get("hour", 0)), int(when.get("minute", 0))]

static func _row(kind: StringName, label: String, values: Array, note: String,
		team: StringName = &"") -> Dictionary:
	return {&"kind": kind, &"label": label, &"values": values, &"note": note, &"team": team, &"clock": false,
		&"teams": [], &"who": "", &"right": ""}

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
## number (`receipt_picks`).
## Called every frame while the feud is over: rebuilds only when something shown
## changed, and the timeline restarts only when the panel opens.
func show_for(world: SimWorld, level: MatchLevel, can_rematch: bool, winner: StringName = &"",
		rosters: Dictionary = {}, tally: MatchTally = null, seed_value: int = 0) -> void:
	var won: StringName = winner if winner != &"" else world.match_winner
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
	var meta: String = meta_text(Time.get_datetime_dict_from_system())
	var rows: Array[Dictionary] = bill_rows(order, raid_list, meta, won, members, stats, names, {},
		int(picks[&"number"]))
	var key: String = str(rows) + str(ArtTheme.palette_revision)
	if visible and key == _shown_key:
		return
	_shown_key = key
	_item_size = ITEM_SIZE
	_build(rows)
	_steps = print_steps(rows)
	if not visible:
		visible = true
		_elapsed = 0.0
		UiTheme.open_layer(self, _root)
		UiTheme.focus_for_pad(_root)
		# PT22-2: prepared as it opens. The stamp is already in the tree, drawn from
		# this first frame at alpha 0 (modulate, not `visible`, so its Label still
		# draws and its glyphs are rasterised now, not on the landing frame), and the
		# sounds are loaded now if the lineup's warm-up has not already.
		prepare_sounds.emit([STAMP_CUE] as Array[StringName])
		_stamp_log_open()
		_sound_log_open()
	_apply(state_at(_elapsed, _steps))

## The panel's top control (PA-5: a pad focuses its first button).
func root() -> Control:
	return _root

## PT22-3: the one scale for the whole receipt (paper, print, stamp, teeth and
## buttons) so that `need` (its unscaled size) fits `screen` with FIT_MARGIN above
## and below (and at the sides); 1 when it fits as it is.
static func fit_scale(need: Vector2, screen: Vector2) -> float:
	if need.x <= 0.0 or need.y <= 0.0:
		return 1.0
	var room: Vector2 = screen - Vector2.ONE * FIT_MARGIN * 2.0
	return clampf(minf(room.x / need.x, room.y / need.y), 0.1, 1.0)

## The receipt's scale as built (fit_scale; layout checks read it).
func receipt_scale() -> float:
	return _fit

## PT23-2: the receipt with its buttons at scale 1 (layout checks read it).
func receipt_need() -> Vector2:
	return _receipt.get_combined_minimum_size()

func _build(rows: Array[Dictionary]) -> void:
	# PT22-3: rows LINE_PITCH line heights apart.
	_blocks.add_theme_constant_override("separation", roundi(_line_height() * (LINE_PITCH - 1.0)))
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	_rows.clear()
	_row_nodes.clear()
	_row_values.clear()
	_stamp_holder = null
	for row: Dictionary in rows:
		_add_row(row)

## The head row on the grid: its text in print, each SQUARE replaced by a small
## block in that family's colour (UiTheme.Swatch: PT19-7's pattern when the
## Colour-blind patterns are on), one character wide so the columns stay true.
func _head_row(row: Dictionary) -> Control:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var teams: Array = row.get(&"teams", [])
	var char_width: float = UiTheme.mono_font().get_char_size(ord("M"), _item_size).x
	var parts: PackedStringArray = row_text(row).split(SQUARE)
	for k: int in parts.size():
		if k > 0:
			var cell: CenterContainer = CenterContainer.new()
			cell.custom_minimum_size = Vector2(char_width, 0.0)
			var team: StringName = teams[k - 1] if k - 1 < teams.size() else &""
			cell.add_child(UiTheme.Swatch.make(team, Vector2.ONE * roundf(char_width * 0.85)))
			line.add_child(cell)
		if parts[k] != "":
			line.add_child(_print(parts[k], _item_size, false))
	return line

## The stamp's font size for `words`: STAMP_SIZE, or smaller (not under
## STAMP_SIZE_LEAST) so the words fit the stamp on one line.
static func stamp_size(words: String) -> int:
	var room: float = STAMP_WIDTH - 28.0
	var fits: int = floori(room / (MONO_ADVANCE * maxi(words.length(), 1)))
	return clampi(fits, STAMP_SIZE_LEAST, STAMP_SIZE)

## One bill row on the paper (PT20-3): the shop name large and bold, centred; a
## rule or double rule drawn dashed across the grid; the head with its colour
## squares (`_head_row`); the stamp (UiTheme.stamp, tilted, pressed over STAMP_GAP
## and drawn over the lines it overlaps); every other row its `row_text` in print,
## TOTAL in bold. Rows whose numbers count up keep their label in `_row_values`.
func _add_row(row: Dictionary) -> void:
	var kind: StringName = row[&"kind"]
	var values: Array[Label] = []
	var node: Control = null
	if kind == ROW_SHOP:
		var shop: Label = _print(row_text(row), SHOP_SIZE, true)
		shop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node = shop
	elif kind == ROW_RULE or kind == ROW_DOUBLE:
		node = _dashed(kind == ROW_DOUBLE)
	elif kind == ROW_HEAD:
		node = _head_row(row)
	elif kind == ROW_STAMP:
		var words: Label = _print(str(row[&"label"]), stamp_size(str(row[&"label"])), true)
		_stamp_holder = UiTheme.stamp(words, STAMP_WIDTH, STAMP_TILT_DEG, STAMP_GAP)
		# Pressed on after printing: over the print it overlaps, not under it.
		(_stamp_holder.get_child(0) as CanvasItem).z_index = 1
		node = _stamp_holder
	else:
		var printed: Label = _print(row_text(row), _item_size, kind == ROW_TOTAL)
		if LINE_ROWS.has(kind) or kind == ROW_TOTAL:
			values.append(printed)
		node = printed
	_blocks.add_child(node)
	_rows.append(row)
	_row_nodes.append(node)
	_row_values.append(values)

func _process(delta: float) -> void:
	if not visible or _steps.is_empty():
		return
	var before: float = _elapsed
	_elapsed = _frozen if _frozen >= 0.0 else _elapsed + delta
	var started: int = Time.get_ticks_usec() if _stamp_log else 0
	var cues: Array[StringName] = []
	if _elapsed > before and _frozen < 0.0:
		# PT21-8: the same frame's state below shows the stamp's ink and shake.
		cues = cues_between(before, _elapsed, _steps)
		for cue: StringName in cues:
			sound.emit(cue)
	var played: int = Time.get_ticks_usec() if _stamp_log else 0
	_apply(state_at(_elapsed, _steps))
	_sound_log_frame(cues)
	if _stamp_log:
		_stamp_log_frame(delta, cues, float(played - started) / 1000.0,
			float(Time.get_ticks_usec() - played) / 1000.0)

## PT23-2 (debug): `--sound-log` prints SOUND_LOG lines (GameAudio) for every sound played, and
## here RECEIPT_SOUND_LOG lines for the receipt's open, each cue it asks for, the buttons
## showing (the notes step done), then quits 1.5 s later. Reads clocks only; never in a normal run.
var _sound_log: bool = false
var _sound_log_buttons: bool = false
var _sound_log_quit_at: int = -1

func _sound_log_open() -> void:
	_sound_log = OS.get_cmdline_user_args().has("--sound-log")
	_sound_log_buttons = false
	if _sound_log:
		print("RECEIPT_SOUND_LOG %d ms receipt open (the stamp lands %.3f s in)" % [Time.get_ticks_msec(), _stamp_land()])

func _sound_log_frame(cues: Array[StringName]) -> void:
	if not _sound_log:
		return
	for cue: StringName in cues:
		print("RECEIPT_SOUND_LOG %d ms cue %s at %.3f s" % [Time.get_ticks_msec(), cue, _elapsed])
	if not _sound_log_buttons and is_finished():
		_sound_log_buttons = true
		_sound_log_quit_at = Time.get_ticks_msec() + 1500
		print("RECEIPT_SOUND_LOG %d ms buttons showing at %.3f s" % [Time.get_ticks_msec(), _elapsed])
	if _sound_log_quit_at >= 0 and Time.get_ticks_msec() >= _sound_log_quit_at:
		print("RECEIPT_SOUND_LOG %d ms done" % Time.get_ticks_msec())
		get_tree().quit()

## PT22-2 (debug): `--stamp-frame-log` logs every frame's real (wall-clock) time
## from STAMP_LOG_AROUND seconds before the stamp lands to as long after, in a
## real results screen (after a real match end), with the sounds played on it and
## what this panel spent (the sound calls, `_apply`). It prints the frames
## (STAMP_FRAME_LOG lines) and quits. Never in a normal run; reads clocks only.
const STAMP_LOG_AROUND: float = 0.5
const STAMP_LOG_TAG: String = "STAMP_FRAME_LOG"
var _stamp_log: bool = false
var _stamp_log_usec: int = -1
var _stamp_log_rows: PackedStringArray = PackedStringArray()
var _stamp_log_times: PackedFloat64Array = PackedFloat64Array()

## The stamp's landing time on the timeline (its sound's `cue_time`), -1 none.
func _stamp_land() -> float:
	for step: Dictionary in _steps:
		if step[&"kind"] == STEP_STAMP:
			return cue_time(step)
	return -1.0

func _stamp_log_open() -> void:
	_stamp_log = OS.get_cmdline_user_args().has("--stamp-frame-log")
	if not _stamp_log:
		return
	_stamp_log_usec = Time.get_ticks_usec()
	_stamp_log_rows.clear()
	_stamp_log_times.clear()
	print("%s receipt open, the stamp lands %.3f s in" % [STAMP_LOG_TAG, _stamp_land()])

func _stamp_log_frame(delta: float, cues: Array[StringName], sound_ms: float, apply_ms: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _stamp_log_usec) / 1000.0
	_stamp_log_usec = now
	var land: float = _stamp_land()
	var since: float = _elapsed - land
	if since < -STAMP_LOG_AROUND:
		return
	if since <= STAMP_LOG_AROUND:
		_stamp_log_times.append(ms)
		_stamp_log_rows.append("%s %+.3f s  frame %5.1f ms  delta %5.1f ms  sound %.2f ms  apply %.2f ms%s" % [
			STAMP_LOG_TAG, since, ms, delta * 1000.0, sound_ms, apply_ms,
			("  cues " + str(cues)) if not cues.is_empty() else ""])
		return
	_stamp_log = false
	var over: int = 0
	var worst: float = 0.0
	for t: float in _stamp_log_times:
		worst = maxf(worst, t)
		if t > 40.0:
			over += 1
	for line: String in _stamp_log_rows:
		print(line)
	print("%s %d frames within %.1f s of the landing, worst %.1f ms, over 40 ms: %d" % [STAMP_LOG_TAG,
		_stamp_log_times.size(), STAMP_LOG_AROUND, worst, over])
	get_tree().quit()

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
	var jolt: Vector2 = shake_offset(float(state.get(&"shake", 0.0)))
	# PT22-3: every frame, so the stamp's late-set height and a resized window count.
	_fit = fit_scale(_receipt.get_combined_minimum_size(), get_viewport().get_visible_rect().size) \
		if is_inside_tree() else 1.0
	_receipt.scale = Vector2(_fit, _fit)
	_receipt.offset_top = drop + jolt.y
	_receipt.offset_bottom = drop + jolt.y
	_receipt.offset_left = -CARD_WIDTH * 0.5 + jolt.x
	_receipt.offset_right = CARD_WIDTH * 0.5 + jolt.x
	var alphas: Array[float] = row_alphas(_rows, state)
	var fills: Array[float] = row_fills(_rows, state)
	for r: int in _row_nodes.size():
		if _row_nodes[r] != null:
			_row_nodes[r].modulate.a = alphas[r]
		var labels: Array = _row_values[r]
		if labels.is_empty():
			continue
		(labels[0] as Label).text = row_text(_rows[r], fills[r])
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

func hide_panel() -> void:
	visible = false
	_frozen = -1.0
