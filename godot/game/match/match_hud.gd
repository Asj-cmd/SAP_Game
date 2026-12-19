class_name MatchHud
extends Control
## The top bar (P5-2): a tug-of-war of banked cash. The first family is always on
## the left, on every machine. Presentation only; reads the confirmed world.
##
## Look (PT2-6, UiTheme): a framed bar in the two family colours, each family's
## display name and banked count at its own end (a banknote beside the count, the
## round wins as dots under the name), the clock on a charcoal plate in the middle
## that turns mustard for the last 10 s (no flashing). Under the world, one plain
## chip for what is true of your own body: carrying, a teammate to free, jailed.

const BAR_HEIGHT: float = 28.0
const BAR_TOP: float = 22.0
const BAR_WIDTH_SHARE: float = 0.56
const EASE_SECONDS: float = 0.3
const PLATE_SIZE: Vector2 = Vector2(132.0, 76.0)
const LAST_SECONDS: int = 10
const PIP_RADIUS: float = 7.0
const NOTE_SIZE: Vector2 = Vector2(36.0, 22.0)
const NOTE_GAP: float = 10.0
const BUMP_SECONDS: float = 0.2
const BUMP_SCALE: float = 0.15
## PT6-8 family strip: one icon per member under each half of the bar, in seat
## order reading outward (the left family from the bar's left end, the right
## family from its right end, as the round pips do). REVIEW.
const STRIP_GAP: float = 4.0  # under the "YOU" / pips row
const STRIP_RADIUS: float = 11.0  # PT7-5: ~22 px heads
const STRIP_STEP: float = 33.0  # head to head (a girl's pigtails reach 1.3 radii out)
const STRIP_JAILED_ALPHA: float = 0.35
const STRIP_SECONDS_SIZE: int = 13
const STRIP_BADGE: Vector2 = Vector2(16.0, 10.0)
## PT7-5: the strip's icons are small front-view heads, each member's real hair
## silhouette (P2-6 / PT2-8 / PT6-12) over a blank egg in the family colour, in
## units of STRIP_RADIUS, y down. Per kind (HEAD_KIND_OF): "polys" hair outlines
## in HAIR_TONE, "blobs" hair ellipses (cx, cy, rx, ry) drawn behind the head,
## "lines" accessories [from, to, colour key] and "rings" (cx, cy, r) dad's glasses.
## The younger children are YOUNGER_SCALE of the elder. REVIEW.
const HEAD_CENTRE: Vector2 = Vector2(0.0, 0.12)
const HEAD_RADII: Vector2 = Vector2(0.66, 0.84)
const YOUNGER_SCALE: float = 0.86
const HAIR_TONE: Color = Color(0.17, 0.14, 0.12)
const HAIR_HIGHLIGHT: Color = Color(0.9, 0.78, 0.48)
const HEAD_SHAPES: Dictionary[StringName, Dictionary] = {
	# Dad: short hair with a side part, glasses frames and a mustache.
	&"dad": {
		"polys": [[Vector2(-0.7, -0.04), Vector2(-0.73, -0.36), Vector2(-0.6, -0.66), Vector2(-0.32, -0.86),
			Vector2(0.0, -0.9), Vector2(0.34, -0.86), Vector2(0.61, -0.65), Vector2(0.73, -0.36),
			Vector2(0.7, -0.04), Vector2(0.6, -0.2), Vector2(0.52, -0.42), Vector2(0.14, -0.47),
			Vector2(-0.18, -0.52), Vector2(-0.5, -0.42), Vector2(-0.6, -0.2)],
			[Vector2(-0.34, 0.47), Vector2(0.34, 0.47), Vector2(0.28, 0.62), Vector2(0.0, 0.56),
			Vector2(-0.28, 0.62)]],
		"rings": [Vector3(-0.27, 0.1, 0.19), Vector3(0.27, 0.1, 0.19)],
		"lines": [[Vector2(-0.08, 0.08), Vector2(0.08, 0.08), &"hair"]],
	},
	# Mom: the "speak to the manager" bob, blunt fringe, blond streaks.
	&"mom": {
		"polys": [[Vector2(-0.86, 0.6), Vector2(-0.92, 0.0), Vector2(-0.82, -0.6), Vector2(-0.46, -0.94),
			Vector2(0.0, -1.0), Vector2(0.46, -0.94), Vector2(0.82, -0.6), Vector2(0.92, 0.0),
			Vector2(0.86, 0.6), Vector2(0.6, 0.62), Vector2(0.64, 0.0), Vector2(0.54, -0.2),
			Vector2(-0.54, -0.2), Vector2(-0.64, 0.0), Vector2(-0.6, 0.62)]],
		"lines": [[Vector2(-0.34, -0.86), Vector2(-0.18, -0.3), &"highlight"],
			[Vector2(0.22, -0.9), Vector2(0.34, -0.32), &"highlight"]],
	},
	# A girl: centre-parted cap and two uneven pigtails.
	&"girl": {
		"blobs": [Vector4(-0.98, -0.24, 0.32, 0.23), Vector4(0.98, 0.04, 0.28, 0.27)],
		"polys": [[Vector2(-0.7, 0.0), Vector2(-0.73, -0.36), Vector2(-0.6, -0.67), Vector2(-0.32, -0.88),
			Vector2(0.0, -0.92), Vector2(0.32, -0.88), Vector2(0.6, -0.67), Vector2(0.73, -0.36),
			Vector2(0.7, 0.0), Vector2(0.6, -0.12), Vector2(0.5, -0.38), Vector2(0.07, -0.5),
			Vector2(0.0, -0.64), Vector2(-0.07, -0.5), Vector2(-0.5, -0.38), Vector2(-0.6, -0.12)]],
	},
	# A boy: a mohawk of chunky tufts leaning different ways, over a sweatband
	# (PT9-4; PT10-10 tufts, as the rebaked hair).
	&"boy": {
		"polys": [[Vector2(-0.3, -0.7), Vector2(-0.35, -0.97), Vector2(-0.27, -1.13), Vector2(-0.13, -1.01),
			Vector2(-0.04, -1.2), Vector2(0.08, -1.04), Vector2(0.2, -1.15), Vector2(0.34, -0.96),
			Vector2(0.3, -0.7)]],
		"lines": [[Vector2(-0.6, -0.36), Vector2(0.6, -0.36), &"band"]],
	},
}
## An icon's state (strip_states).
const FREE: StringName = &"free"
const CARRYING: StringName = &"carrying"
const JAILED: StringName = &"jailed"

var _left_colour: Color = Color.TRANSPARENT
var _right_colour: Color = Color.TRANSPARENT
## PT19-7: each end's pattern (ArtTheme.team_pattern: none unless the
## Colour-blind patterns are on, then stripes / dots), so both ends share a style.
var _left_pattern: StringName = &""
var _right_pattern: StringName = &""
var _split: float = 0.5
var _target: float = 0.5
var _left_name: Label = null
var _right_name: Label = null
var _left_count: Label = null
var _right_count: Label = null
var _left_you: Label = null
var _right_you: Label = null
var _clock: Label = null
var _round: Label = null
var _goal: Label = null  # "FIRST TO 7 BUNDLES" (words.cfg), under the clock plate
var _chip: PanelContainer = null
var _chip_icon: TextureRect = null
var _chip_text: Label = null
var _jail: PanelContainer = null
var _jail_text: Label = null
## PT7-2: the stance mark while your own body is crouched (Words.stance_mark).
var _stance: PanelContainer = null
var _stance_icon: TextureRect = null
var _stance_text: Label = null
var _bar_rect: Rect2 = Rect2()
var _plate_rect: Rect2 = Rect2()
var _late: bool = false
var _wins: Vector2i = Vector2i.ZERO
var _to_win: int = 2
var _last_first: int = -1
var _last_second: int = -1
var _bump_left: float = 0.0
var _bump_right: float = 0.0
var _note: Texture2D = null
var _bar_frame: StyleBoxFlat = null
var _plate_box: StyleBoxFlat = null
var _plate_late: StyleBoxFlat = null
var _chip_urgent: StyleBoxFlat = null
## PT15-5: the connection dot in the clock plate's corner: PING_HIDDEN = not
## drawn (solo, practice), -1 = not measured yet (grey), else this machine's ms
## (MatchLink.shown_ping_ms). `ping_detail` (the map key held) writes the ms
## under the target line.
const PING_HIDDEN: int = -2
var ping_ms: int = PING_HIDDEN
var ping_detail: bool = false
## PT15-7: the lines under JAILED (watching a teammate, help coming), set by
## MatchHudDriver.jail_lines before each refresh.
var jail_lines: PackedStringArray = PackedStringArray()
var _jail_note: Label = null
var _left_strip: Array[Dictionary] = []
var _right_strip: Array[Dictionary] = []

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.current()
	_note = UiTheme.cash_icon()
	_left_name = _label(UiTheme.HUD_BIG, 28, HORIZONTAL_ALIGNMENT_LEFT)
	_right_name = _label(UiTheme.HUD_BIG, 28, HORIZONTAL_ALIGNMENT_RIGHT)
	_left_count = _label(UiTheme.HUD_BIG, 44, HORIZONTAL_ALIGNMENT_RIGHT)
	_right_count = _label(UiTheme.HUD_BIG, 44, HORIZONTAL_ALIGNMENT_LEFT)
	_left_you = _label(UiTheme.HUD, 15, HORIZONTAL_ALIGNMENT_LEFT)
	_right_you = _label(UiTheme.HUD, 15, HORIZONTAL_ALIGNMENT_RIGHT)
	_clock = _label(UiTheme.HUD_BIG, 38, HORIZONTAL_ALIGNMENT_CENTER)
	_clock.add_theme_constant_override("outline_size", 0)
	_round = _label(UiTheme.HUD, 14, HORIZONTAL_ALIGNMENT_CENTER)
	_round.add_theme_constant_override("outline_size", 0)
	_goal = _label(UiTheme.HUD, 15, HORIZONTAL_ALIGNMENT_CENTER)
	_jail_note = _label(UiTheme.HUD, 20, HORIZONTAL_ALIGNMENT_CENTER)
	var chip: Array = _make_chip(22)
	_chip = chip[0]
	_chip_icon = chip[1]
	_chip_text = chip[2]
	var jail: Array = _make_chip(44)
	_jail = jail[0]
	_jail_text = jail[2]
	(jail[1] as TextureRect).texture = UiTheme.icon("locked")
	(jail[1] as TextureRect).custom_minimum_size = Vector2(52.0, 52.0)
	var stance: Array = _make_chip(18)
	_stance = stance[0]
	_stance_icon = stance[1]
	_stance_text = stance[2]
	_stance_icon.texture = UiTheme.shield_icon()
	_stance_icon.custom_minimum_size = Vector2(20.0, 24.0)
	_bar_frame = StyleBoxFlat.new()
	_bar_frame.draw_center = false
	_bar_frame.border_color = UiTheme.CHARCOAL
	_bar_frame.set_border_width_all(UiTheme.BORDER)
	_bar_frame.set_corner_radius_all(4)
	_bar_frame.expand_margin_left = 1
	_bar_frame.expand_margin_right = 1
	_bar_frame.expand_margin_top = 1
	_bar_frame.expand_margin_bottom = 1
	_plate_box = _plate(UiTheme.CHARCOAL)
	_plate_late = _plate(UiTheme.MUSTARD)
	_chip_urgent = _plate(UiTheme.MUSTARD)
	for side: String in ["left", "right"]:
		_chip_urgent.set("content_margin_" + side, 14.0)
	for side: String in ["top", "bottom"]:
		_chip_urgent.set("content_margin_" + side, 8.0)

func _plate(fill: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = UiTheme.CHARCOAL
	box.set_border_width_all(UiTheme.BORDER)
	box.set_corner_radius_all(UiTheme.CORNER)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	box.shadow_offset = Vector2(3.0, 3.0)
	return box

func _label(variation: StringName, font_size: int, align: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

## [plate, icon, text]: a charcoal plate with an icon and a line in the display font.
func _make_chip(font_size: int) -> Array:
	var plate: PanelContainer = PanelContainer.new()
	plate.theme_type_variation = UiTheme.PLATE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.visible = false
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(row)
	var icon: TextureRect = TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(30.0, 30.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text: Label = Label.new()
	text.add_theme_font_override("font", UiTheme.display_font())
	text.add_theme_font_size_override("font_size", font_size)
	text.add_theme_color_override("font_color", UiTheme.CREAM)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	add_child(plate)
	return [plate, icon, text]

## `input` may be null (no local player); it supplies the rescue prompt. `body`
## is your own body in the predicted world (null = use `mine`), so the stance
## mark answers the crouch key the frame it changes.
func refresh(world: SimWorld, level: MatchLevel, mine: SimEntity, input: LocalPlayerInput,
		body: SimEntity = null) -> void:
	var first: TeamDef = level.teams[0]
	var second: TeamDef = level.teams[1]
	var first_score: int = world.score_for(first.id)
	var second_score: int = world.score_for(second.id)
	if first_score > _last_first and _last_first >= 0:
		_bump_left = BUMP_SECONDS
	if second_score > _last_second and _last_second >= 0:
		_bump_right = BUMP_SECONDS
	_last_first = first_score
	_last_second = second_score
	var layout: Dictionary = bar_layout(first_score, second_score, first.id, second.id, ArtTheme.current())
	_target = layout[&"split"]
	_left_colour = layout[&"left"]
	_right_colour = layout[&"right"]
	_left_pattern = ArtTheme.team_pattern(first.id)
	_right_pattern = ArtTheme.team_pattern(second.id)
	_wins = Vector2i(world.round_wins_for(first.id), world.round_wins_for(second.id))
	_to_win = world.mode.rounds_to_win

	var width: float = size.x * BAR_WIDTH_SHARE
	_bar_rect = Rect2((size.x - width) * 0.5, BAR_TOP, width, BAR_HEIGHT)
	_plate_rect = Rect2(Vector2((size.x - PLATE_SIZE.x) * 0.5, BAR_TOP + BAR_HEIGHT * 0.5 - PLATE_SIZE.y * 0.5 + 4.0), PLATE_SIZE)
	var below: float = _bar_rect.end.y + 4.0
	var half: float = width * 0.5 - PLATE_SIZE.x * 0.5 - 12.0
	_place(_left_name, Vector2(_bar_rect.position.x, below), Vector2(half, 40.0))
	_place(_right_name, Vector2(_bar_rect.end.x - half, below), Vector2(half, 40.0))
	_place(_left_you, Vector2(_bar_rect.position.x + _to_win * PIP_RADIUS * 3.0 + 6.0, below + 40.0), Vector2(half, 24.0))
	_place(_right_you, Vector2(_bar_rect.end.x - half - _to_win * PIP_RADIUS * 3.0 - 6.0, below + 40.0), Vector2(half, 24.0))
	# [count][note][ bar ][note][count]
	var count_w: float = 110.0
	var count_y: float = _bar_rect.get_center().y - 30.0
	var gap: float = NOTE_GAP * 2.0 + NOTE_SIZE.x
	_place(_left_count, Vector2(_bar_rect.position.x - gap - count_w, count_y), Vector2(count_w, 60.0))
	_place(_right_count, Vector2(_bar_rect.end.x + gap, count_y), Vector2(count_w, 60.0))
	_left_name.text = FamilyNames.name_of(first.id).to_upper()
	_right_name.text = FamilyNames.name_of(second.id).to_upper()
	# Each name in its own family's colour, so a bar that is all one colour
	# (0 against 6) still says whose end is whose (PT4-4).
	_left_name.add_theme_color_override("font_color", _left_colour.lightened(0.2))
	_right_name.add_theme_color_override("font_color", _right_colour.lightened(0.2))
	# The banked count alone: "0/6" at each end read as a score of 0 against 6.
	# The target is said once, on the clock plate.
	_left_count.text = "%d" % first_score
	_right_count.text = "%d" % second_score
	_left_you.text = "YOU" if mine != null and mine.team == first.id else ""
	_right_you.text = "YOU" if mine != null and mine.team == second.id else ""
	var mine_id: int = mine.id if mine != null else SimEntity.NO_ENTITY
	_left_strip = strip_states(world, first.id, mine_id, ArtTheme.current())
	_right_strip = strip_states(world, second.id, mine_id, ArtTheme.current())

	_clock.text = MatchStatus.clock_text(world)
	var seconds_left: int = ceili(SimWorld.ticks_to_seconds(world.phase_ticks_remaining))
	_late = world.match_phase == SimWorld.MatchPhase.PLAYING and seconds_left <= LAST_SECONDS
	_clock.add_theme_color_override("font_color", UiTheme.CHARCOAL if _late else UiTheme.CREAM)
	_round.add_theme_color_override("font_color", UiTheme.CHARCOAL if _late else Color(UiTheme.CREAM, 0.75))
	_place(_clock, _plate_rect.position + Vector2(0.0, 0.0), Vector2(PLATE_SIZE.x, 50.0))
	_round.text = Words.fill(&"hud_round", "ROUND %d", [world.round_number])
	_place(_round, _plate_rect.position + Vector2(0.0, 52.0), Vector2(PLATE_SIZE.x, 18.0))
	_goal.text = Words.fill(&"hud_goal", "FIRST TO %d", [world.mode.score_to_win()])
	_place(_goal, Vector2(_plate_rect.position.x - 40.0, _plate_rect.end.y + 4.0), Vector2(PLATE_SIZE.x + 80.0, 22.0))

	_chip.visible = false
	_jail.visible = false
	if mine != null:
		if mine.is_captured:
			_jail_text.text = "JAILED  %d" % ceili(SimWorld.ticks_to_seconds(mine.capture_ticks_remaining))
			_jail.visible = true
		elif mine.is_carrying():
			_set_chip(_note, "CARRYING CASH", false)
		if not mine.is_captured and input != null:
			var ally: int = input.rescue_target(world)
			if ally != SimEntity.NO_ENTITY:
				# PA-5: the binding's name, or the pad's button when the pad was used last.
				var seize_label: String = PlayerSettings.pad_label(&"seize") if LocalPlayerInput.pad_in_use() \
					else PlayerSettings.current().label_for(&"seize")
				_set_chip(UiTheme.icon("unlocked"), "[%s]  FREE A TEAMMATE" % seize_label, true)
	_centre(_chip, size.y - 132.0)
	_centre(_jail, size.y * 0.3)
	# PT15-7: under the JAILED chip, clear of the clock plate and target line.
	_jail_note.visible = _jail.visible and not jail_lines.is_empty()
	if _jail_note.visible:
		_jail_note.text = "\n".join(jail_lines)
		_jail_note.reset_size()
		_place(_jail_note, Vector2(0.0, _jail.position.y + _jail.size.y + 10.0),
			Vector2(size.x, _jail_note.get_minimum_size().y))
	var rule: int = GameModeDef.rule_of(world.mode)
	var mark: String = stance_mark_text(world.match_phase, rule, body if body != null else mine)
	_stance.visible = mark != ""
	if _stance.visible:
		_stance_text.text = mark
		_stance_icon.visible = rule == GameModeDef.CrouchRule.LOW_CATCH
		_centre(_stance, size.y - 84.0)
	queue_redraw()

## The bar's numbers (PT4-4), the one place `_draw` takes them from: `split` is
## where the colours meet (0.0 = all the second family's, 1.0 = all the first's,
## 0.5 when nothing is banked), `left` / `right` are the first and second
## family's colours, read from the theme by team id.
static func bar_layout(first_score: int, second_score: int, first_id: StringName,
		second_id: StringName, theme: ArtTheme) -> Dictionary:
	return {
		&"split": MatchStatus.cash_split(first_score, second_score),
		&"left": theme.family_colour(first_id),
		&"right": theme.family_colour(second_id),
	}

## The stance mark (PT7-2): Words.stance_mark for `rule` while `body` is free,
## crouched and the raid is live; "" otherwise (standing, jailed, no body, the
## lineup's countdown, between raids). The whole HUD is hidden after the match
## (MatchHudDriver.hud_hidden_after_match, PT15-3).
static func stance_mark_text(phase: SimWorld.MatchPhase, rule: int, body: SimEntity) -> String:
	if body == null or body.is_captured or body.stance != SimEntity.Stance.CROUCHED:
		return ""
	if phase != SimWorld.MatchPhase.PLAYING:
		return ""
	return Words.stance_mark(rule)

## The family strip for `team_id` (PT6-8), read from the confirmed world: one
## entry per seated member in seat order, {id, member (the drawn member id,
## `ArtTheme.member_of`: the active Kid Swap, PT15-2), state (FREE / CARRYING /
## JAILED), seconds_left (whole seconds of jail left, 0 unless jailed), mine}.
static func strip_states(world: SimWorld, team_id: StringName, mine_id: int,
		theme: ArtTheme) -> Array[Dictionary]:
	var members: Array[SimEntity] = []
	for entity_id: int in world.actor_ids():
		var entity: SimEntity = world.get_entity(entity_id)
		if entity.team == team_id:
			members.append(entity)
	members.sort_custom(func(a: SimEntity, b: SimEntity) -> bool:
		return a.slot < b.slot if a.slot != b.slot else a.id < b.id)
	var states: Array[Dictionary] = []
	for entity: SimEntity in members:
		var member: FamilyMember = theme.member_of(entity.team, entity.slot) \
			if theme != null else null
		var state: StringName = FREE
		var seconds: int = 0
		if entity.is_captured:
			state = JAILED
			seconds = maxi(ceili(SimWorld.ticks_to_seconds(entity.capture_ticks_remaining)), 0)
		elif entity.is_carrying():
			state = CARRYING
		states.append({&"id": entity.id, &"member": member.id if member != null else &"",
			&"state": state, &"seconds_left": seconds, &"mine": entity.id == mine_id})
	return states

## The centre of icon `index` of a strip under a bar at `bar` (PT6-8): the left
## family reads from the bar's left end rightward, the right family mirrored.
static func strip_icon_at(bar: Rect2, index: int, left: bool) -> Vector2:
	var y: float = bar.end.y + 4.0 + 40.0 + 24.0 + STRIP_GAP + STRIP_BADGE.y + STRIP_RADIUS
	var along: float = STRIP_RADIUS + 2.0 + index * STRIP_STEP
	return Vector2(bar.position.x + along if left else bar.end.x - along, y)

func _set_chip(icon: Texture2D, text: String, urgent: bool) -> void:
	_chip_icon.texture = icon
	_chip_icon.visible = icon != null
	_chip_text.text = text
	_chip_text.add_theme_color_override("font_color", UiTheme.CHARCOAL if urgent else UiTheme.CREAM)
	_chip_icon.modulate = UiTheme.CHARCOAL if urgent else Color.WHITE
	if urgent:
		_chip.add_theme_stylebox_override("panel", _chip_urgent)
	else:
		_chip.remove_theme_stylebox_override("panel")
	_chip.visible = true

func _centre(control: Control, top: float) -> void:
	control.reset_size()
	control.position = Vector2((size.x - control.size.x) * 0.5, top)

## The lowest pixel row the top block reaches (PT6-2): since PT6-8 the family
## strip's jail seconds, under the "YOU" line, which ends below the clock
## plate's "FIRST TO N". Mirrors the layout in `refresh` / `strip_icon_at`;
## anything placed under the bar starts below this.
static func top_block_bottom() -> float:
	var goal_end: float = BAR_TOP + BAR_HEIGHT * 0.5 + PLATE_SIZE.y * 0.5 + 4.0 + 4.0 + 22.0
	var you_end: float = BAR_TOP + BAR_HEIGHT + 4.0 + 40.0 + 24.0
	var strip_end: float = you_end + STRIP_GAP + STRIP_BADGE.y + STRIP_RADIUS * 2.0 + 2.0 \
		+ STRIP_SECONDS_SIZE + 2.0
	return maxf(goal_end, maxf(you_end, strip_end))

static func _place(control: Control, at: Vector2, extent: Vector2) -> void:
	control.position = at
	control.size = extent

func _process(delta: float) -> void:
	if not visible:
		return
	_split = move_toward(_split, _target, delta / EASE_SECONDS)
	_bump_left = maxf(_bump_left - delta, 0.0)
	_bump_right = maxf(_bump_right - delta, 0.0)
	_apply_bump(_left_count, _bump_left, true)
	_apply_bump(_right_count, _bump_right, false)
	queue_redraw()

## The banked-cash count grows 1.0 -> 1.15 -> 1.0 over BUMP_SECONDS (P5-4).
func _apply_bump(label: Label, left: float, from_right: bool) -> void:
	var t: float = 1.0 - left / BUMP_SECONDS if left > 0.0 else 1.0
	var grow: float = BUMP_SCALE * sin(t * PI) if left > 0.0 else 0.0
	label.pivot_offset = Vector2(label.size.x if from_right else 0.0, label.size.y * 0.5)
	label.scale = Vector2.ONE * (1.0 + grow)

func _draw() -> void:
	if _bar_rect.size.x <= 0.0:
		return
	var first_colour: Color = _left_colour
	var second_colour: Color = _right_colour
	draw_rect(_bar_rect.grow(4.0), Color(UiTheme.CHARCOAL, 0.35))
	var left_w: float = _bar_rect.size.x * _split
	draw_rect(Rect2(_bar_rect.position, Vector2(left_w, BAR_HEIGHT)), first_colour)
	draw_rect(Rect2(_bar_rect.position + Vector2(left_w, 0.0),
		Vector2(_bar_rect.size.x - left_w, BAR_HEIGHT)), second_colour)
	# PT19-7: each share its family's pattern (none by default: both ends alike).
	UiTheme.draw_pattern(self, Rect2(_bar_rect.position, Vector2(left_w, BAR_HEIGHT)), _left_pattern)
	UiTheme.draw_pattern(self, Rect2(_bar_rect.position + Vector2(left_w, 0.0),
		Vector2(_bar_rect.size.x - left_w, BAR_HEIGHT)), _right_pattern)
	# A lighter top half on each colour: a painted board catching the light, flat.
	draw_rect(Rect2(_bar_rect.position, Vector2(_bar_rect.size.x, BAR_HEIGHT * 0.35)), Color(1, 1, 1, 0.12))
	# The rope's knot: where the two colours meet.
	draw_rect(Rect2(_bar_rect.position.x + left_w - 2.0, _bar_rect.position.y - 4.0, 4.0, BAR_HEIGHT + 8.0), UiTheme.CREAM)
	draw_style_box(_bar_frame, _bar_rect)
	# The banknote beside each count, outside the bar's ends.
	if _note != null:
		var note_y: float = _bar_rect.get_center().y - NOTE_SIZE.y * 0.5
		draw_texture_rect(_note, Rect2(Vector2(_bar_rect.position.x - NOTE_GAP - NOTE_SIZE.x, note_y), NOTE_SIZE), false)
		draw_texture_rect(_note, Rect2(Vector2(_bar_rect.end.x + NOTE_GAP, note_y), NOTE_SIZE), false)
	# Round wins as dots under each name, filled in the family colour.
	var dot_y: float = _bar_rect.end.y + 4.0 + 40.0 + 11.0
	for i: int in _to_win:
		_pip(Vector2(_bar_rect.position.x + PIP_RADIUS + i * PIP_RADIUS * 3.0, dot_y), i < _wins.x, first_colour)
		_pip(Vector2(_bar_rect.end.x - PIP_RADIUS - i * PIP_RADIUS * 3.0, dot_y), i < _wins.y, second_colour)
	draw_style_box(_plate_late if _late else _plate_box, _plate_rect)
	if ping_ms != PING_HIDDEN:
		var dot: Vector2 = Vector2(_plate_rect.end.x - 11.0, _plate_rect.position.y + 11.0)
		draw_circle(dot, 5.0, UiTheme.CHARCOAL)
		draw_circle(dot, 3.5, MatchLink.ping_colour(MatchLink.ping_band(ping_ms)))
		if ping_detail:
			var font: Font = UiTheme.body_bold()
			var text: String = MatchLink.ping_text(ping_ms)
			var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
			var at: Vector2 = Vector2(_plate_rect.get_center().x - w * 0.5, _plate_rect.end.y + 4.0 + 22.0 + 17.0)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, 4, UiTheme.CHARCOAL)
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, UiTheme.CREAM)
	# A dark plate behind each strip, so the icons read on sky and lawn alike.
	for left: bool in [true, false]:
		var count: int = _left_strip.size() if left else _right_strip.size()
		if count == 0:
			continue
		var a: Vector2 = strip_icon_at(_bar_rect, 0, left)
		var b: Vector2 = strip_icon_at(_bar_rect, count - 1, left)
		var plate: Rect2 = Rect2(Vector2(minf(a.x, b.x), a.y), Vector2(absf(b.x - a.x), 0.0)) \
			.grow_individual(STRIP_RADIUS + 7.0, STRIP_RADIUS + STRIP_BADGE.y + 3.0,
				STRIP_RADIUS + 7.0, STRIP_RADIUS + STRIP_SECONDS_SIZE + 4.0)
		draw_rect(plate, Color(UiTheme.CHARCOAL, 0.45))
	for i: int in _left_strip.size():
		_strip_icon(strip_icon_at(_bar_rect, i, true), _left_strip[i], first_colour)
	for i: int in _right_strip.size():
		_strip_icon(strip_icon_at(_bar_rect, i, false), _right_strip[i], second_colour)

## Which HEAD_SHAPES entry a member id draws (kid swap is already in the id).
static func head_kind_of(member_id: StringName) -> StringName:
	var id: String = String(member_id)
	if id == "dad" or id == "mom":
		return StringName(id)
	if id.ends_with("girl"):
		return &"girl"
	if id.ends_with("boy"):
		return &"boy"
	return &""

## One family-strip icon (PT6-8; a head since PT7-5): the member's head with its
## hair, the egg in the family colour. Carrying: a banknote badge over it.
## Jailed: faded, with the whole seconds left under it. Your own: a cream edge on
## a dark disc.
func _strip_icon(at: Vector2, entry: Dictionary, colour: Color) -> void:
	var jailed: bool = entry[&"state"] == JAILED
	var alpha: float = STRIP_JAILED_ALPHA if jailed else 1.0
	var mine: bool = entry[&"mine"]
	if mine:
		draw_circle(at, STRIP_RADIUS * 1.45, Color(UiTheme.CHARCOAL, 0.75 * alpha))
	_head(at, entry[&"member"], Color(colour, alpha), alpha, mine)
	if entry[&"state"] == CARRYING and _note != null:
		var badge: Rect2 = Rect2(at + Vector2(-STRIP_BADGE.x * 0.5, -STRIP_RADIUS - STRIP_BADGE.y - 1.0),
			STRIP_BADGE)
		draw_rect(badge.grow(1.0), UiTheme.CHARCOAL)
		draw_texture_rect(_note, badge, false)
	if jailed:
		var text: String = "%d" % int(entry[&"seconds_left"])
		var font: Font = UiTheme.body_bold()
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, STRIP_SECONDS_SIZE).x
		var baseline: Vector2 = at + Vector2(-width * 0.5, STRIP_RADIUS + 2.0 + STRIP_SECONDS_SIZE)
		draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, STRIP_SECONDS_SIZE,
			3, Color(UiTheme.CHARCOAL, 0.8))
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, STRIP_SECONDS_SIZE, UiTheme.CREAM)

## A head icon (HEAD_SHAPES) centred on `at`: hair blobs behind, the egg in
## `fill` with a charcoal (or, `mine`, a thicker cream) edge, the hair in
## HAIR_TONE with a thin dark edge, then glasses, streaks and the band.
func _head(at: Vector2, member_id: StringName, fill: Color, alpha: float, mine: bool) -> void:
	draw_head(self, at, STRIP_RADIUS, member_id, fill, alpha, mine)

## The head icon on any canvas at any size (PT8-4: the menu's and lobby's member
## cards draw the same heads as the strip). `radius` is an elder member's unit.
static func draw_head(canvas: CanvasItem, at: Vector2, radius: float, member_id: StringName,
		fill: Color, alpha: float, mine: bool) -> void:
	var id: String = String(member_id)
	var unit: float = radius * (YOUNGER_SCALE if id.begins_with("younger") else 1.0)
	var weight: float = maxf(1.0, radius / STRIP_RADIUS)
	var shape: Dictionary = HEAD_SHAPES.get(head_kind_of(member_id), {})
	var hair: Color = Color(HAIR_TONE, alpha)
	var line_edge: Color = Color(UiTheme.CHARCOAL, 0.9 * alpha)
	for blob: Vector4 in shape.get("blobs", []):
		var oval: PackedVector2Array = _oval(at + Vector2(blob.x, blob.y) * unit, Vector2(blob.z, blob.w) * unit)
		canvas.draw_colored_polygon(oval, hair)
		oval.append(oval[0])
		canvas.draw_polyline(oval, line_edge, weight, true)
	var egg: PackedVector2Array = _oval(at + HEAD_CENTRE * unit, HEAD_RADII * unit)
	canvas.draw_colored_polygon(egg, fill)
	egg.append(egg[0])
	canvas.draw_polyline(egg, Color(UiTheme.CREAM, alpha) if mine else line_edge,
		(2.5 if mine else 1.2) * weight, true)
	for outline: Array in shape.get("polys", []):
		var placed: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in outline:
			placed.append(at + point * unit)
		canvas.draw_colored_polygon(placed, hair)
		placed.append(placed[0])
		canvas.draw_polyline(placed, line_edge, weight, true)
	for ring: Vector3 in shape.get("rings", []):
		canvas.draw_arc(at + Vector2(ring.x, ring.y) * unit, ring.z * unit, 0.0, TAU, 12, hair,
			1.3 * weight, true)
	for stroke: Array in shape.get("lines", []):
		var tone: Color = HAIR_TONE
		match stroke[2]:
			&"highlight":
				tone = HAIR_HIGHLIGHT
			&"band":
				tone = UiTheme.CREAM
		canvas.draw_line(at + (stroke[0] as Vector2) * unit, at + (stroke[1] as Vector2) * unit,
			Color(tone, alpha), maxf(1.3, unit * 0.13), true)

static func _oval(centre: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		var angle: float = TAU * i / 20.0
		points.append(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points

func _pip(at: Vector2, won: bool, colour: Color) -> void:
	draw_circle(at, PIP_RADIUS + 2.0, UiTheme.CHARCOAL)
	draw_circle(at, PIP_RADIUS, colour if won else Color(UiTheme.CREAM, 0.85))
