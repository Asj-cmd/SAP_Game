class_name TeamTellOverlay
extends Control
## The on-screen half of the D3 team tell (TeamTell, P2-4): (a) a small mark
## over each of YOUR OWN teammates (never over enemies), and (b) a corner
## minimap. Since PT4-5 the minimap shows every figure of both families
## (MAP_SHOWS_ENEMIES), each as its member's HUD head in its family colour
## with a tick the way it faces (`pointer`, PT14-7).
##
## Presentation only. GameMain hands it the drawn bodies each frame; it reads
## nothing from the simulation itself. The minimap draws the level's outline
## (MinimapOutline: lot, yards, houses, fence with its gates, PT4-4), only while
## a match is being played.
##
## PT5-2: the map is shown in every match (no longer only with D3 option (b)),
## as a cream card, north-up: the floor the player is on only ("Ground" /
## "Upstairs"), each house's footprint in its family colour, the family names on
## their lots, vault and jail icons, loose cash; bodies on the other floor faded.
## D3 option (b) `tell.minimap` now means "teammates only": enemies are hidden.
## Holding the map key (Tab) shows the same map big in the middle.
##
## PT6-8: the small always-on card is gone (the user found it useless). The map
## is drawn only while the map key is held (`map_shown`). Instead, faint
## chevrons at the screen edge point at what needs you (`arrow_targets`): a
## jailed teammate, or an opponent carrying your family's cash away. They show
## only for a target off screen or behind the camera.

## One drawn body: its entity id (0 for a capture stand-in), feet position,
## drawn height, team, whether it is yours, the family member it is drawn as
## ("dad", "younger_girl" ...; "" if none) and the yaw it is drawn facing
## (atan2(x, z): 0 faces world +z).
class Body:
	var id: int = 0
	var feet: Vector3 = Vector3.ZERO
	var height: float = 180.0
	var team: StringName = &""
	var mine: bool = false
	var member: StringName = &""
	var heading: float = 0.0

## REVIEW (PT4-5): both families on the minimap, bots and players alike. False
## goes back to P2-4's "own family only".
const MAP_SHOWS_ENEMIES: bool = true
## PT14-7: map icons are the HUD strip's heads, unit radius in px on the small
## map (times the map's body scale), with a facing tick TICK_LENGTH long. REVIEW.
const HEAD_RADIUS: float = 6.0
const HEAD_MINE_RADIUS: float = 7.5
const TICK_LENGTH: float = 7.0

const MARK_LIFT: float = 30.0  # above the head, world units
const MARK_SIZE: float = 9.0  # half-width of the mark, pixels, up close
const MARK_FAR_SCALE: float = 0.55
## PT13-1: a mark is skipped (never a degenerate polygon) when its top point is
## nearer the camera than this, depth along the view (world units, cm), or
## behind it; when it projects further than MARK_OFFSCREEN_MARGIN px outside the
## viewport; or when the triangle would be under MARK_MIN_AREA px².
const MARK_MIN_DISTANCE: float = 100.0
const MARK_OFFSCREEN_MARGIN: float = 64.0
const MARK_MIN_AREA: float = 1.0

## PT5-2 map card: a share of the viewport's height (Tab held: the big one),
## top-right under the cash bar's names, never wider than MAP_MAX_WIDTH of the
## screen. A header row carries the floor label.
const MAP_HEIGHT_SHARE: float = 0.2
const MAP_BIG_SHARE: float = 0.6
const MAP_MAX_WIDTH: float = 0.3
const MAP_BIG_MAX_WIDTH: float = 0.9
const MAP_MARGIN: float = 16.0
const MAP_TOP: float = 130.0  # clear of the cash bar, its names and "YOU"
const MAP_PAD: float = 8.0
const MAP_HEADER: float = 20.0
## A body on the other floor: faded and smaller, so it is not taken for one on yours.
const OTHER_FLOOR_ALPHA: float = 0.35
const OTHER_FLOOR_SCALE: float = 0.7
## PT6-8 edge arrows: filled arrowheads, 40 px in from the screen edge. REVIEW.
## The brief's 18 px open chevrons at alpha 0.45 could not be seen on the lawn
## in the first frames (a sage chevron on green grass); one redo made them
## filled, 24 px, 0.8 opaque, with a cream rim.
const ARROW_SIZE: float = 24.0
const ARROW_ALPHA: float = 0.8
const ARROW_MARGIN: float = 40.0

var camera: Camera3D = null
var own_team: StringName = &""
var bodies: Array[Body] = []
var tell: TeamTell = null
var colours: Dictionary[StringName, Color] = {}
## True only while a match is being played on this machine (GameMain sets it
## every frame): never on the menu, in the lobby or under the results (PT4-4).
var in_match: bool = false
## True while a cut-away camera has the screen (the round-start lineup, the end
## sequence): no teammate marks then (PT6-2). They were drawn over the lineup
## from the chase camera's frame, which still turns with the mouse.
var marks_hidden: bool = false
## Bundles at rest or in flight (not carried), sim positions; GameMain sets
## them from the confirmed world each frame (PT5-2).
var loose_cash: Array[Vector3] = []
## The map key is held (PT5-2): the map is drawn, big, only then (PT6-8).
var big: bool = false
## Entity ids the edge arrows point at (PT6-8, `arrow_targets`); GameMain
## sets them from the confirmed world each frame.
var arrow_ids: Array[int] = []
## Family display names by team, for the lots (PT5-2).
var names: Dictionary[StringName, String] = {}
## What the map shows (MinimapOutline, built once per level). North-up and fixed
## (PT5-2): world -z is the top of the map on every machine.
var _outline: MinimapOutline = null
const UP: Vector2 = Vector2(0.0, -1.0)
var _up: Vector2 = UP
var _card: StyleBoxFlat = null

## The lawn pale and greyed, so a sage-green family pointer still stands out on it.
const MAP_LOT: Color = Color(0.76, 0.79, 0.69)
const MAP_YARD: Color = Color(0.80, 0.83, 0.73)
const MAP_HOUSE_SHARE: float = 0.7  # family colour over cream

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = StyleBoxFlat.new()
	_card.bg_color = UiTheme.CREAM
	_card.border_color = UiTheme.CHARCOAL
	_card.set_border_width_all(2)
	_card.set_corner_radius_all(UiTheme.CORNER)
	_card.anti_aliasing = true
	_card.shadow_color = UiTheme.SHADOW_COLOUR
	_card.shadow_size = UiTheme.SHADOW_SIZE
	_card.shadow_offset = Vector2(0.0, UiTheme.SHADOW_OFFSET)

## The map's world (null clears it).
func set_level(outline: MinimapOutline) -> void:
	_outline = outline

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if tell == null:
		return
	if tell.marker and not marks_hidden:
		_draw_marks()
	if in_match and not marks_hidden:
		_draw_arrows()
	if map_shown(in_match, big) and _outline != null and _outline.lot.size != Vector2.ZERO:
		_draw_map()

## Whether the map is drawn this frame (PT6-8): only in a match and only while
## the map key is held. There is no always-on corner map any more.
static func map_shown(playing: bool, held: bool) -> bool:
	return playing and held

## Who the edge arrows point at (PT6-8), from the confirmed world and this
## machine's actor `mine`: every jailed teammate, and every free opponent
## carrying a bundle that belongs to your family. Nobody else: not an
## opponent carrying their own cash back, not your own family's carriers, not
## yourself. Entity id order.
static func arrow_targets(world: SimWorld, mine: int) -> Array[int]:
	var targets: Array[int] = []
	var me: SimEntity = world.get_entity(mine)
	if me == null or not me.is_actor():
		return targets
	for entity_id: int in world.actor_ids():
		if entity_id == mine:
			continue
		var other: SimEntity = world.get_entity(entity_id)
		if other.team == me.team:
			if other.is_captured:
				targets.append(entity_id)
		elif other.is_carrying() and not other.is_captured:
			var bundle: SimEntity = world.get_entity(other.carrying_id)
			if bundle != null and bundle.team == me.team:
				targets.append(entity_id)
	return targets

## A faint chevron at the screen edge for each arrow target that is off screen
## or behind the camera, in the target's family colour (a jailed teammate: your
## own colour; a thief: theirs), pointing toward it.
func _draw_arrows() -> void:
	if camera == null or arrow_ids.is_empty():
		return
	var middle: Vector2 = size * 0.5
	var inner: Rect2 = Rect2(Vector2(ARROW_MARGIN, ARROW_MARGIN), size - Vector2(ARROW_MARGIN, ARROW_MARGIN) * 2.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	for body: Body in bodies:
		if body.id == 0 or not arrow_ids.has(body.id):
			continue
		var chest: Vector3 = body.feet + Vector3(0.0, body.height * 0.6, 0.0)
		var direction: Vector2 = Vector2.ZERO
		if camera.is_position_behind(chest):
			# Behind: point the way it lies sideways from the view, and down.
			var local: Vector3 = camera.global_transform.affine_inverse() * chest
			direction = Vector2(local.x, absf(local.x) * 0.25 + 1.0).normalized()
		else:
			var at: Vector2 = camera.unproject_position(chest)
			if inner.has_point(at):
				continue
			direction = (at - middle).normalized()
		if direction == Vector2.ZERO or not direction.is_finite():
			continue
		var spot: Vector2 = edge_point(middle, direction, inner)
		_chevron(spot, direction, Color(colours.get(body.team, Color.WHITE), ARROW_ALPHA))

## Where a ray from `from` along `direction` leaves `rect` (from inside it).
static func edge_point(from: Vector2, direction: Vector2, rect: Rect2) -> Vector2:
	var reach: float = INF
	if direction.x > 0.0001:
		reach = minf(reach, (rect.end.x - from.x) / direction.x)
	elif direction.x < -0.0001:
		reach = minf(reach, (rect.position.x - from.x) / direction.x)
	if direction.y > 0.0001:
		reach = minf(reach, (rect.end.y - from.y) / direction.y)
	elif direction.y < -0.0001:
		reach = minf(reach, (rect.position.y - from.y) / direction.y)
	if reach == INF:
		return from
	return from + direction * reach

## A filled arrowhead, `ARROW_SIZE` long, tip at `tip` pointing along
## `direction`, notched at the back, with a dark shadow and a cream rim so it
## reads on lawn and sky alike.
func _chevron(tip: Vector2, direction: Vector2, colour: Color) -> void:
	var side: Vector2 = Vector2(-direction.y, direction.x)
	var back: Vector2 = tip - direction * ARROW_SIZE
	var notch: Vector2 = tip - direction * ARROW_SIZE * 0.65
	var points: PackedVector2Array = PackedVector2Array([
		tip, back + side * ARROW_SIZE * 0.55, notch, back - side * ARROW_SIZE * 0.55])
	# A dark disc behind it: a sage arrow on the lawn was all but invisible in
	# the redo frames, an orange one on the same lawn was not.
	draw_circle(tip - direction * ARROW_SIZE * 0.5, ARROW_SIZE * 0.85, Color(UiTheme.CHARCOAL, 0.5))
	draw_colored_polygon(points, colour)
	points.append(points[0])
	draw_polyline(points, Color(UiTheme.CREAM, colour.a), 2.0, true)

## The map card's rect on a `viewport`-sized screen (PT5-2): small top-right,
## or centred and big while the map key is held. Height is a share of the
## screen's; width follows the lot's shape, capped.
static func card_rect(viewport: Vector2, lot: Rect2, held: bool) -> Rect2:
	var tall: float = viewport.y * (MAP_BIG_SHARE if held else MAP_HEIGHT_SHARE)
	var inner_h: float = tall - MAP_PAD * 2.0 - MAP_HEADER
	var aspect: float = lot.size.x / maxf(lot.size.y, 1.0)
	var wide: float = minf(inner_h * aspect + MAP_PAD * 2.0,
		viewport.x * (MAP_BIG_MAX_WIDTH if held else MAP_MAX_WIDTH))
	if held:
		return Rect2((viewport - Vector2(wide, tall)) * 0.5, Vector2(wide, tall))
	return Rect2(Vector2(viewport.x - wide - MAP_MARGIN, MAP_TOP), Vector2(wide, tall))

## The floor this machine's body is on (0 ground, 1 upstairs), from its feet.
func own_floor() -> int:
	for body: Body in bodies:
		if body.mine:
			return MinimapOutline.floor_of(body.feet.y, _outline.upper_floor_y)
	return 0

func _draw_marks() -> void:
	if marks_hidden or camera == null or own_team == &"":
		return
	var shade: Color = Color(0.08, 0.08, 0.08, 0.85)
	var to_view: Transform3D = camera.global_transform.affine_inverse()
	for body: Body in bodies:
		if body.mine or body.team != own_team:
			continue
		var top: Vector3 = body.feet + Vector3(0.0, body.height + MARK_LIFT, 0.0)
		if not top.is_finite():
			continue
		# Depth in front of the camera: zero or less is at or behind it, where
		# unproject_position mirrors or blows up (PT13-1).
		var depth: float = -(to_view * top).z
		if depth < MARK_MIN_DISTANCE:
			continue
		var at: Vector2 = camera.unproject_position(top)
		# A small point-down triangle: a pointer, not a badge. Shrinks with
		# distance (full at 10 m, MARK_FAR_SCALE from 30 m) so a far teammate's
		# mark is not bigger than their head.
		var far: float = clampf((camera.global_position.distance_to(top) - 1000.0) / 2000.0, 0.0, 1.0)
		var s: float = MARK_SIZE * lerpf(1.0, MARK_FAR_SCALE, far)
		var tri: PackedVector2Array = mark_points(at, depth, size, s)
		if tri.is_empty():
			continue
		var rim: PackedVector2Array = PackedVector2Array([
			at + Vector2(-s - 2.0, -s * 1.1 - 1.5), at + Vector2(s + 2.0, -s * 1.1 - 1.5),
			at + Vector2(0.0, s * 0.6 + 2.5)])
		draw_colored_polygon(rim, shade)
		draw_colored_polygon(tri, colours.get(own_team, Color.WHITE))

## The teammate mark's triangle (PT13-1) for a top point projected to `at`,
## `depth` in front of the camera (world units; zero or less is at or behind
## it), on a `viewport`-sized screen, `half` its half-width in pixels. Empty when
## the mark must be skipped: anything not finite, nearer than MARK_MIN_DISTANCE,
## further off screen than MARK_OFFSCREEN_MARGIN, or a triangle under
## MARK_MIN_AREA px². The rim is the same triangle grown, so the one guard
## covers both polygons.
static func mark_points(at: Vector2, depth: float, viewport: Vector2, half: float) -> PackedVector2Array:
	var none: PackedVector2Array = PackedVector2Array()
	if not at.is_finite() or not is_finite(depth) or not is_finite(half) or not viewport.is_finite():
		return none
	if depth < MARK_MIN_DISTANCE:
		return none
	var bounds: Rect2 = Rect2(Vector2.ZERO, viewport).grow(MARK_OFFSCREEN_MARGIN)
	if not bounds.has_point(at):
		return none
	var tri: PackedVector2Array = PackedVector2Array([
		at + Vector2(-half, -half * 1.1), at + Vector2(half, -half * 1.1), at + Vector2(0.0, half * 0.6)])
	var area: float = absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) * 0.5
	if area < MARK_MIN_AREA:
		return none
	return tri

func _draw_map() -> void:
	var box: Rect2 = card_rect(size, _outline.lot, big)
	draw_style_box(_card, box)
	var storey: int = own_floor()
	var scale_up: float = box.size.y / (size.y * MAP_HEIGHT_SHARE)  # 1 small, 3 big
	var font: Font = UiTheme.body_bold()
	var label_size: int = int(round(UiTheme.SMALL_SIZE * (1.0 + (scale_up - 1.0) * 0.4)))
	draw_string(font, box.position + Vector2(MAP_PAD + 2.0, MAP_PAD + label_size * 0.95),
		"Upstairs" if storey == 1 else "Ground", HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_size,
		UiTheme.CHARCOAL)
	var area: Rect2 = Rect2(box.position + Vector2(MAP_PAD, MAP_PAD + MAP_HEADER * minf(scale_up, 1.6)),
		box.size - Vector2(MAP_PAD * 2.0, MAP_PAD * 2.0 + MAP_HEADER * minf(scale_up, 1.6)))
	var lot: Rect2 = _outline.lot
	var fit: float = minf(area.size.x / lot.size.x, area.size.y / lot.size.y)
	var centre: Vector2 = lot.get_center()
	var middle: Vector2 = area.get_center()
	# Lot, yards a shade lighter, each house's footprint on this floor in its
	# family colour, the fence as a dark line broken at its gates.
	draw_colored_polygon(_map_rect(lot, centre, middle, fit), MAP_LOT)
	for yard: Rect2 in _outline.yards:
		draw_colored_polygon(_map_rect(yard, centre, middle, fit), MAP_YARD)
	for foot: MinimapOutline.Footprint in _outline.footprints_on(storey):
		var family: Color = colours.get(foot.team, UiTheme.GREY)
		var corners: PackedVector2Array = _map_rect(foot.rect, centre, middle, fit)
		draw_colored_polygon(corners, UiTheme.CREAM.lerp(family, MAP_HOUSE_SHARE))
		# PT19-7: the family's pattern over its footprint when the Colour-blind
		# patterns are on (the map is turned by whole quarter turns, so the
		# corners span an axis-aligned box).
		var pattern: StringName = ArtTheme.team_pattern(foot.team)
		if pattern != &"":
			var span: Rect2 = Rect2(corners[0], Vector2.ZERO)
			for corner: Vector2 in corners:
				span = span.expand(corner)
			UiTheme.draw_pattern(self, span, pattern, Color(family.darkened(0.5), 0.35), 7.0, 1.5)
		corners.append(corners[0])
		draw_polyline(corners, family.darkened(0.35), 2.0)
	for panel: Vector2 in _outline.fence_panels:
		draw_line(_to_map(Vector2(_outline.fence_x, panel.x), centre, middle, fit),
			_to_map(Vector2(_outline.fence_x, panel.y), centre, middle, fit), UiTheme.CHARCOAL, 2.5)
	var lot_edge: PackedVector2Array = _map_rect(lot, centre, middle, fit)
	lot_edge.append(lot_edge[0])
	draw_polyline(lot_edge, Color(UiTheme.CHARCOAL, 0.5), 1.0)
	# Family names on their own lots.
	var name_size: int = int(round(11.0 * (1.0 + (scale_up - 1.0) * 0.5)))
	for i: int in _outline.houses.size():
		var team: StringName = _outline.house_teams[i]
		var text: String = names.get(team, String(team))
		var spot: Vector2 = _to_map(_outline.name_spot(_outline.houses[i]), centre, middle, fit)
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_size).x
		draw_string(font, spot + Vector2(-width * 0.5, name_size * 0.35), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_size, colours.get(team, UiTheme.CHARCOAL).darkened(0.45))
	# Vault and jail icons on this floor. Cash lying in a vault room is shown by
	# that vault's icon (a green slot), not as marks on top of it.
	var icon: float = 5.0 * (1.0 + (scale_up - 1.0) * 0.5)
	var marks: Array[MinimapOutline.Mark] = _outline.marks_on(storey)
	var stray: Array[Vector3] = []
	var stocked: Dictionary[int, bool] = {}
	for cash: Vector3 in loose_cash:
		if MinimapOutline.floor_of(cash.y, _outline.upper_floor_y) != storey:
			continue
		var in_vault: bool = false
		for i: int in marks.size():
			if marks[i].kind == &"vault" and marks[i].room.has_point(Vector2(cash.x, cash.z)):
				stocked[i] = true
				in_vault = true
		if not in_vault:
			stray.append(cash)
	for i: int in marks.size():
		_draw_icon(_to_map(marks[i].at, centre, middle, fit), marks[i].kind, icon, stocked.has(i))
	# Loose cash on this floor, outside the vaults.
	for cash: Vector3 in stray:
		var at: Vector2 = _to_map(Vector2(cash.x, cash.z), centre, middle, fit)
		draw_circle(at, icon * 0.75, UiTheme.CHARCOAL)
		draw_circle(at, icon * 0.55, UiTheme.CASH_GREEN)
	# Everyone else first, your own body last so it sits on top; a body on the
	# other floor faded and smaller.
	var body_scale: float = 1.0 + (scale_up - 1.0) * 0.4
	for pass_mine: bool in [false, true]:
		for body: Body in bodies:
			if body.mine != pass_mine:
				continue
			if not body.mine and body.team != own_team and (not MAP_SHOWS_ENEMIES or tell.minimap):
				continue
			var other: bool = MinimapOutline.floor_of(body.feet.y, _outline.upper_floor_y) != storey
			var at: Vector2 = _to_map(Vector2(body.feet.x, body.feet.z), centre, middle, fit)
			_draw_pointer(at, pointer(body.member, body.mine, body.heading, _up), body.member,
				colours.get(body.team, Color.WHITE),
				body_scale * (OTHER_FLOOR_SCALE if other else 1.0),
				OTHER_FLOOR_ALPHA if other else 1.0)

## A vault (a dark safe with a slot, green when cash lies in its room) or a
## jail (a square with three bars) at `at`, `half` its half-size in pixels.
func _draw_icon(at: Vector2, kind: StringName, half: float, stocked: bool = false) -> void:
	var square: Rect2 = Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0)
	if kind == &"vault":
		draw_rect(square.grow(1.0), UiTheme.CREAM)
		draw_rect(square, UiTheme.CHARCOAL)
		if stocked:
			draw_rect(Rect2(at - Vector2(half * 0.6, half * 0.3), Vector2(half * 1.2, half * 0.6)),
				UiTheme.CASH_PALE)
		else:
			draw_line(at + Vector2(-half * 0.55, 0.0), at + Vector2(half * 0.55, 0.0), UiTheme.CREAM, 1.5)
	else:
		draw_rect(square.grow(1.0), UiTheme.CREAM)
		draw_rect(square, UiTheme.CHARCOAL, false, 1.5)
		for step: int in 3:
			var x: float = at.x - half * 0.5 + half * 0.5 * step
			draw_line(Vector2(x, at.y - half), Vector2(x, at.y + half), UiTheme.CHARCOAL, 1.5)

## One figure's head on the map, `at` its map position, drawn `grow` times its
## size and `alpha` opaque: the HUD strip's head (MatchHud.draw_head) in the
## family colour, then the facing tick on top.
func _draw_pointer(at: Vector2, head: Dictionary, member: StringName, fill: Color,
		grow: float = 1.0, alpha: float = 1.0) -> void:
	var mine: bool = head[&"mine"]
	var radius: float = head[&"radius"] * grow
	if mine:
		# Your own: a dark halo behind it, so it shows on lawn and floor alike.
		draw_circle(at, radius * 1.6, Color(UiTheme.CHARCOAL, 0.8 * alpha))
	MatchHud.draw_head(self, at, radius, member, Color(fill, alpha), alpha, mine)
	var tick: PackedVector2Array = head[&"tick"]
	if tick.size() == 2:
		# Two-tone, so it is not lost in the dark hair (a girl's pigtail faced
		# sideways swallowed a plain charcoal tick in the first frames).
		var tone: Color = Color(UiTheme.CREAM if mine else UiTheme.CHARCOAL, alpha)
		var rim: Color = Color(UiTheme.CHARCOAL if mine else UiTheme.CREAM, alpha)
		var width: float = (2.2 if mine else 1.8) * grow
		var start: Vector2 = at + tick[0] * grow
		var end: Vector2 = at + tick[1] * grow
		var along: Vector2 = (end - start).normalized()
		draw_line(start, end + along * grow, rim, width + 2.0 * grow, true)
		draw_line(start, end, tone, width, true)

## The map icon for one figure (PT14-7; shapes since PT4-5): the member's HUD
## head (MatchHud.HEAD_SHAPES) and, since a head has no facing of its own, a
## short tick from the egg's edge out the way the body faces. `heading` is the
## drawn yaw (atan2(x, z)); `up` the world x/z direction the map shows at the
## top. Your own is bigger.
##
## Returns {kind (the HEAD_SHAPES key), radius (the head's unit, before the
## younger members' own shrink), mine, facing (map unit vector), tick ([from,
## to]), tip (the tick's end)}, in map pixels about the map position.
static func pointer(member: StringName, mine: bool, heading: float, up: Vector2) -> Dictionary:
	var radius: float = HEAD_MINE_RADIUS if mine else HEAD_RADIUS
	var facing: Vector2 = turn(Vector2(sin(heading), cos(heading)), up).normalized()
	var unit: float = radius * (MatchHud.YOUNGER_SCALE if String(member).begins_with("younger") else 1.0)
	# The egg's edge along the facing, from the egg's own centre.
	var radii: Vector2 = MatchHud.HEAD_RADII
	var reach: float = 1.0 / sqrt(pow(facing.x / radii.x, 2.0) + pow(facing.y / radii.y, 2.0))
	var from: Vector2 = (MatchHud.HEAD_CENTRE + facing * reach) * unit
	var tip: Vector2 = from + facing * TICK_LENGTH
	return {&"kind": MatchHud.head_kind_of(member), &"radius": radius, &"mine": mine,
		&"facing": facing, &"tick": PackedVector2Array([from, tip]), &"tip": tip}

## A world x/z rectangle's four corners in map pixels.
func _map_rect(rect: Rect2, centre: Vector2, middle: Vector2, fit: float) -> PackedVector2Array:
	var corners: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]:
		corners.append(_to_map(corner, centre, middle, fit))
	return corners

## World x/z -> map pixels, turned so `_up` points up the screen.
func _to_map(world: Vector2, centre: Vector2, middle: Vector2, fit: float) -> Vector2:
	return middle + turn(world - centre, _up) * fit

## A world x/z direction in map axes: `up` maps to screen up (-y).
static func turn(world: Vector2, up: Vector2) -> Vector2:
	var right: Vector2 = Vector2(-up.y, up.x)
	return Vector2(world.dot(right), -world.dot(up))
