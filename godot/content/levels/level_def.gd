class_name LevelDef
extends Resource
## Everything a level is, in one file: its rooms, its rosters, and its walls.
##
## Baked from a blockout scene rather than hand-written (WORLD_AUTHORING.md §6
## and §8 step 4). One resource rather than a directory of them because the
## pieces are meaningless apart - a ZoneDef without the collision it sits in
## describes nothing - and because loading a level should be one load().
##
## Nothing here is edited by hand. Edit the blockout, run the baker.

@export var id: StringName = &""
@export var display_name: String = ""
@export var zones: Array[ZoneDef] = []
@export var teams: Array[TeamDef] = []
@export var collision: WorldCollisionDef = null
## The walkable surface for this level, precomputed by the baker.
##
## Stored with the level because it is a pure function of the level's geometry
## and the body that walks it - deriving it at load is work with a known answer,
## and the answer grows with level volume. Null falls back to building it at
## load, which is what fixtures do.
@export var surface: WalkableSurfaceDef = null
## Which blockout scene produced this, so a stale bake can be traced back.
@export var source_scene: String = ""
## Furniture, for PRESENTATION only (P3-3): which model is drawn where. The sim
## never reads this. A piece that blocks has its own box in `collision` as well
## (baked from a `blocker_furniture_*` node), and `furniture` lists those boxes
## so the shell does not draw them as walls.
@export var props: Array[PropPlacement] = []
@export var furniture: Array[AABB] = []
## PT19-3: every opening a body walks through (lot space: the gap's width, the
## wall's thickness, floor to the head), and what it is: &"interior", &"outer"
## (an outside door), &"front" (the front door) or &"window" (a walk-through
## window: a clear zone, no door). Data only, for the furniture's clear zones and
## the drawn doors; the sim never reads it. Parallel arrays, same order.
@export var doorways: Array[AABB] = []
@export var doorway_kinds: Array[StringName] = []
## PT26-2: a grey test level, drawn by PlainBoxBuilder alone (flat boxes, no
## models). Presentation only. Off for the house, so its file does not carry it.
@export var plain: bool = false
## PT28-2: a team smaller than its spawn row stands in the row's middle, not at its
## first places (MatchLevel shifts it). Off for the house.
@export var centre_spawns: bool = false
## PT28-2, presentation only: what each family's end scenes are measured from, a
## point on the ground and the way to its street, by team id. Empty: its spawn row.
@export var end_points: Dictionary[StringName, Vector3] = {}
@export var end_fronts: Dictionary[StringName, Vector3] = {}

## PT19-3 (REVIEW): nothing that stands may enter this far in front of an
## opening, on either side of its wall, across its full width, floor to head. A
## 120 door leaf swung square reaches 120 into the room, so the zone covers the
## sweep (the user asked for at least 1.0 m).
const DOORWAY_CLEAR: float = 125.0
## Flat on the floor: a body and a door leaf pass over them (rugs, doormats).
const DOORWAY_FLAT_KINDS: Array[String] = ["rug", "doormat", "patio"]
## A piece placed by a point (decor kept at its own size) counts this far round.
const DOORWAY_POINT_REACH: float = 30.0

## The clear zone in front of and behind `opening`: its full width, the wall's
## thickness plus DOORWAY_CLEAR each side (the thin axis is the opening's
## smaller horizontal side), floor to head.
static func doorway_zone(opening: AABB) -> AABB:
	var zone: AABB = opening
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	zone.position[thin] -= DOORWAY_CLEAR
	zone.size[thin] += DOORWAY_CLEAR * 2.0
	return zone

## PT20-1 (REVIEW): a walk-through window's open leaves lie flat against the wall
## beside it (ShellBuilder._leaves; PT20-5 moves the climb windows' leaves to
## the outside face), so both faces count. Nothing may hang or stand in that
## strip: this far out from the wall face (the leaf is 4 deep, its handles
## reach about 11) ...
const DOORWAY_REST_DEPTH: float = 20.0
## ... and this far along the wall past the leaf's free end.
const DOORWAY_REST_MARGIN: float = 10.0
## Kinds whose open leaves or panels lie flat on the wall. PT21-3: a window's and
## an outside door's sliding glass panels (DoorSwinger) are slid aside over the
## INSIDE face; an inside door's two leaves swing into one room and come to rest
## flat against that room's wall (doorway_rest_face picks the room). The front
## door's leaves still open square to the wall, inside doorway_zone (a 240
## opening's 120 leaf against DOORWAY_CLEAR 125), and need no strip.
const DOORWAY_FLAT_LEAF_KINDS: Array[StringName] = [&"window", &"outer", &"interior"]

## PT20-1: the wall strips the open leaves of an opening of `kind` rest
## against: for each jamb, along the wall from the jamb outward by a leaf (half
## the opening's width) plus DOORWAY_REST_MARGIN, DOORWAY_REST_DEPTH out from the
## face, from the opening's base to its head. `face` (+1 / -1 along the thin
## axis, doorway_rest_face) gives the two on that face; 0 gives both faces of a
## window (four, the PT20-1 rule `build_house.gd` checks before it has a level)
## and none for the other kinds, whose face needs the level's rooms.
static func doorway_rest_zones(opening: AABB, kind: StringName, face: float = 0.0) -> Array[AABB]:
	var strips: Array[AABB] = []
	if not DOORWAY_FLAT_LEAF_KINDS.has(kind) or (face == 0.0 and kind != &"window"):
		return strips
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var along: int = 2 - thin
	var reach: float = opening.size[along] * 0.5 + DOORWAY_REST_MARGIN
	for low_jamb: bool in [true, false]:
		for near_face: bool in [true, false]:
			if (face > 0.0 and near_face) or (face < 0.0 and not near_face):
				continue
			var strip: AABB = opening
			strip.size[along] = reach
			strip.position[along] = opening.position[along] - reach if low_jamb \
				else opening.end[along]
			strip.size[thin] = DOORWAY_REST_DEPTH
			strip.position[thin] = opening.position[thin] - DOORWAY_REST_DEPTH if near_face \
				else opening.end[thin]
			strips.append(strip)
	return strips

## PT21-3: every doorway's rest strips on its rest face (doorway_rest_face), in
## doorway order, where something rests: both of an inside door's, and of a
## window's or an outside door's the ones its panels use (doorway_panel_sides).
## `owners` gets each strip's doorway index.
func rest_strips(owners: Array[int]) -> Array[AABB]:
	var strips: Array[AABB] = []
	for i: int in doorways.size():
		if not DOORWAY_FLAT_LEAF_KINDS.has(doorway_kinds[i]) or doorway_hinged(i):
			continue
		var used: Array[bool] = [true, true]
		if doorway_kinds[i] != &"interior":
			used = doorway_panel_sides(i)
		var side: int = 0
		for strip: AABB in doorway_rest_zones(doorways[i], doorway_kinds[i], doorway_rest_face(i)):
			if used[side]:
				strips.append(strip)
				owners.append(i)
			side += 1
	return strips

## PT21-3 (REVIEW): which of a window's or an outside door's two rest strips on
## its inside face (low jamb's, high jamb's) its sliding panels lie in: a strip
## with any blocker (a corner, a stair, furniture) or a standing prop in it is
## not used. One free strip takes both panels, stacked; none, no panels.
## PT22-7: nor is a strip not wholly over floor (a stairwell: Landing B's panels
## hung over stair B's well), or one over another opening in the same wall or
## its casing (doorway_strip_floored, doorway_strip_clear_of_openings).
func doorway_panel_sides(i: int) -> Array[bool]:
	var free: Array[bool] = []
	for strip: AABB in doorway_rest_zones(doorways[i], doorway_kinds[i], doorway_rest_face(i)):
		var clear: bool = doorway_strip_floored(strip) and doorway_strip_clear_of_openings(i, strip)
		if clear and collision != null:
			for box: AABB in collision.blockers:
				if doorway_clash(&"blocker", box, [strip] as Array[AABB]) >= 0:
					clear = false
					break
		for placement: PropPlacement in props:
			if clear and doorway_clash(placement.model, placement.box, [strip] as Array[AABB]) >= 0:
				clear = false
		free.append(clear)
	while free.size() < 2:
		free.append(false)
	return free

## PT22-7 (REVIEW): an outside door on the ground floor (the back door and the
## kitchen side door) is a pair of half-glazed leaves that open a quarter turn
## into the house (DoorSwinger), inside its clear zone (doorway_zone) like the
## front door's, so it has no rest strip; every other outside door and every
## walk-through window keeps its sliding glass door.
func doorway_hinged(i: int) -> bool:
	if i >= doorway_kinds.size() or doorway_kinds[i] != &"outer":
		return false
	var lowest: float = INF
	for other: int in doorways.size():
		# PT29-3: not a cellar's outside door, under the ground floor.
		if doorway_kinds[other] != &"outer":
			lowest = minf(lowest, doorways[other].position.y)
	return doorways[i].position.y < lowest + 1.0

## Grid step (cm) for doorway_strip_floored.
const STRIP_FLOOR_STEP: float = 10.0

## PT22-7: true when the floor runs under all of `strip` (a blocker's top at its
## base, sampled every STRIP_FLOOR_STEP): not over a stairwell or off a landing.
func doorway_strip_floored(strip: AABB) -> bool:
	if collision == null:
		return true
	var nx: int = maxi(1, ceili(strip.size.x / STRIP_FLOOR_STEP))
	var nz: int = maxi(1, ceili(strip.size.z / STRIP_FLOOR_STEP))
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			var p: Vector3 = Vector3(lerpf(strip.position.x + 0.5, strip.end.x - 0.5, float(ix) / nx),
				strip.position.y - 1.0, lerpf(strip.position.z + 0.5, strip.end.z - 0.5, float(iz) / nz))
			var under: bool = false
			for box: AABB in collision.blockers:
				if box.has_point(p) and absf(box.end.y - strip.position.y) < 1.5:
					under = true
					break
			if not under:
				return false
	return true

## Margin round another opening (its casing, cm) a strip may not reach into.
const STRIP_OPENING_MARGIN: float = 15.0

## PT22-7: true when `strip`, in front of doorway `i`'s wall, covers no other
## opening of that wall (nor its casing, STRIP_OPENING_MARGIN round it).
func doorway_strip_clear_of_openings(i: int, strip: AABB) -> bool:
	var own: AABB = doorways[i]
	var thin: int = 0 if own.size.x < own.size.z else 2
	var along: int = 2 - thin
	for k: int in doorways.size():
		if k == i:
			continue
		var other: AABB = doorways[k]
		var other_thin: int = 0 if other.size.x < other.size.z else 2
		if other_thin != thin or absf(other.get_center()[thin] - own.get_center()[thin]) > own.size[thin]:
			continue
		if other.position[along] - STRIP_OPENING_MARGIN < strip.end[along] \
				and other.end[along] + STRIP_OPENING_MARGIN > strip.position[along] \
				and other.position.y - STRIP_OPENING_MARGIN < strip.end.y \
				and other.end.y + STRIP_OPENING_MARGIN > strip.position.y:
			return false
	return true

## PT21-3 (REVIEW): the face of doorway `i`'s wall (+1 / -1 along its thin axis)
## its leaves or panels rest on. A window, an outside door or the front door: the
## indoor side. An inside door swings into a ROOM: the side that is not a hall or
## a landing; if both sides are rooms (or both halls), the side whose sweep is
## clear (doorway_swing_clear); if both are, the larger room. A preferred side
## whose sweep is not clear gives way to the other side if that one is.
func doorway_rest_face(i: int) -> float:
	var opening: AABB = doorways[i]
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var rooms: Array[ZoneDef] = [_room_beside(opening, thin, -1.0), _room_beside(opening, thin, 1.0)]
	if doorway_kinds[i] != &"interior":
		return 1.0 if rooms[1] != null and rooms[0] == null else -1.0
	var hall: Array[bool] = [_is_hall(rooms[0]), _is_hall(rooms[1])]
	var clear: Array[bool] = [doorway_swing_clear(i, -1.0), doorway_swing_clear(i, 1.0)]
	var pick: int = 1
	if hall[0] != hall[1]:
		pick = 0 if hall[1] else 1
	elif clear[0] != clear[1]:
		pick = 0 if clear[0] else 1
	elif rooms[0] != null and rooms[1] != null:
		var area: Array[float] = []
		for room: ZoneDef in rooms:
			area.append(room.bounds.size.x * room.bounds.size.z)
		pick = 0 if area[0] > area[1] else 1
	if not clear[pick] and clear[1 - pick]:
		pick = 1 - pick
	return -1.0 if pick == 0 else 1.0

## PT21-3: nothing solid in the path of doorway `i`'s two leaves swinging into
## its `face` side and coming to rest flat on that face: no blocker and no prop
## standing (rugs and mats are flat) in either quarter-to-half disc, radius a
## leaf (half the opening), round each jamb on that face, over the leaf's height.
## The wall the door is in, and the floor under it, do not count.
func doorway_swing_clear(i: int, face: float) -> bool:
	var opening: AABB = doorways[i]
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var along: int = 2 - thin
	var leaf: float = opening.size[along] * 0.5
	var plane: float = opening.end[thin] if face > 0.0 else opening.position[thin]
	# The half-space in front of the face, over the leaf's height.
	var front: AABB = opening
	front.position.y += 5.0
	front.size.y -= 10.0
	front.position[along] -= leaf + 1.0
	front.size[along] += leaf * 2.0 + 2.0
	front.position[thin] = plane + 1.0 if face > 0.0 else plane - leaf - 1.0
	front.size[thin] = leaf
	var solids: Array[AABB] = []
	if collision != null:
		solids.append_array(collision.blockers)
	for placement: PropPlacement in props:
		if DOORWAY_FLAT_KINDS.has(String(placement.model).get_slice("/", 0)):
			continue
		var box: AABB = placement.box
		if box.size.x <= 0.0 and box.size.z <= 0.0:
			box = AABB(box.position - Vector3(DOORWAY_POINT_REACH, 0.0, DOORWAY_POINT_REACH),
				Vector3(DOORWAY_POINT_REACH * 2.0, maxf(box.size.y, 1.0), DOORWAY_POINT_REACH * 2.0))
		solids.append(box)
	for solid: AABB in solids:
		if not solid.intersects(front):
			continue
		var part: AABB = solid.intersection(front)
		for jamb: float in [opening.position[along], opening.end[along]]:
			# The point of `part` nearest the hinge line (jamb, on the face).
			var hinge: Vector2 = Vector2(jamb, plane)
			var near: Vector2 = Vector2(clampf(jamb, part.position[along], part.end[along]),
				clampf(plane, part.position[thin], part.end[thin]))
			if near.distance_to(hinge) < leaf:
				return false
	return true

## The indoor room 60 past `opening`'s face on its `side`, at a body's height, or null.
func _room_beside(opening: AABB, thin: int, side: float) -> ZoneDef:
	var probe: Vector3 = opening.get_center()
	probe[thin] = (opening.end[thin] if side > 0.0 else opening.position[thin]) + side * 60.0
	probe.y = opening.position.y + 100.0
	for zone: ZoneDef in ZoneDef.sorted_for_resolution(zones):
		if not zone.outdoor and zone.bounds.has_point(probe):
			return zone
	return null

## A hall or a landing (or no room at all): an inside door opens away from it.
static func _is_hall(room: ZoneDef) -> bool:
	if room == null:
		return true
	var id: String = String(room.id)
	return id.contains("hall") or id.begins_with("landing")

## PT20-4 (REVIEW): where a body dropping out of an upstairs window lands. On the
## ground under the opening's OUTSIDE face: the opening's width plus LANDING_SIDE
## each way along the wall, LANDING_DEPTH out from the face, from the ground up
## to the opening's head. Like a doorway's clear zone, nothing that stands may be
## in it (flat things may: rugs, mats, the patio's own floor).
const LANDING_DEPTH: float = 200.0
const LANDING_SIDE: float = 60.0
## PT21-4 (REVIEW): every drop window opens onto a balcony this deep (build_house
## `_balcony`), so the drop starts at the balcony's front edge, a gap in its
## railing, and the landing zone starts there too, not at the wall's face.
const DROP_BALCONY_DEPTH: float = 150.0

## The landing zone of `opening` on its side `out_sign` (+1 / -1 along the wall's
## thin axis), down to `ground`: from DROP_BALCONY_DEPTH out of the wall's face,
## LANDING_DEPTH deep.
static func landing_zone(opening: AABB, ground: float, out_sign: float) -> AABB:
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var along: int = 2 - thin
	var zone: AABB = opening
	zone.position[along] -= LANDING_SIDE
	zone.size[along] += LANDING_SIDE * 2.0
	zone.position[thin] = opening.end[thin] + DROP_BALCONY_DEPTH if out_sign > 0.0 \
		else opening.position[thin] - DROP_BALCONY_DEPTH - LANDING_DEPTH
	zone.size[thin] = LANDING_DEPTH
	zone.position.y = ground
	zone.size.y = opening.end.y - ground
	return zone

## True when `opening` of `kind` is a drop: a walk-through window whose sill
## stands above `ground` (the study's U4), not a ground-floor climb.
static func is_drop(opening: AABB, kind: StringName, ground: float) -> bool:
	return kind == &"window" and opening.position.y > ground + 1.0

## Every drop window's landing zone in this level (lot space). The outside is the
## side where a point a metre out at the ground lies in no indoor zone; the
## ground is the lowest outdoor zone's floor.
func landing_zones() -> Array[AABB]:
	var ground: float = INF
	for zone: ZoneDef in zones:
		if zone.outdoor:
			ground = minf(ground, zone.bounds.position.y)
	var found: Array[AABB] = []
	if is_inf(ground):
		return found
	for i: int in doorways.size():
		var opening: AABB = doorways[i]
		if not is_drop(opening, doorway_kinds[i], ground):
			continue
		var thin: int = 0 if opening.size.x < opening.size.z else 2
		for out_sign: float in [-1.0, 1.0]:
			var probe: Vector3 = opening.get_center()
			probe[thin] += out_sign * (opening.size[thin] * 0.5 + 100.0)
			probe.y = ground + 10.0
			var indoors: bool = false
			for zone: ZoneDef in zones:
				if not zone.outdoor and zone.bounds.has_point(probe):
					indoors = true
					break
			if not indoors:
				found.append(landing_zone(opening, ground, out_sign))
				break
	return found

## The index of the first zone `box` goes into (more than a millimetre), or -1.
## A flat piece (`model`'s kind in DOORWAY_FLAT_KINDS) never counts; a zero-size
## box is a point grown by DOORWAY_POINT_REACH across (not up).
static func doorway_clash(model: StringName, box: AABB, zones: Array[AABB]) -> int:
	if DOORWAY_FLAT_KINDS.has(String(model).get_slice("/", 0)):
		return -1
	var reach: AABB = box
	if box.size.x <= 0.0 and box.size.z <= 0.0:
		reach = AABB(box.position - Vector3(DOORWAY_POINT_REACH, 0.0, DOORWAY_POINT_REACH),
			Vector3(DOORWAY_POINT_REACH * 2.0, maxf(box.size.y, 1.0), DOORWAY_POINT_REACH * 2.0))
	for i: int in zones.size():
		if reach.grow(-0.1).intersects(zones[i]):
			return i
	return -1

## Deep copy, for a caller that needs to vary something without editing the
## shared asset every other caller is reading.
func duplicated() -> LevelDef:
	var copy: LevelDef = LevelDef.new()
	copy.id = id
	copy.display_name = display_name
	copy.source_scene = source_scene
	copy.collision = collision
	copy.surface = surface
	copy.props = props
	copy.furniture = furniture
	copy.doorways = doorways
	copy.doorway_kinds = doorway_kinds
	copy.plain = plain
	copy.centre_spawns = centre_spawns
	copy.end_points = end_points.duplicate()
	copy.end_fronts = end_fronts.duplicate()
	var zone_copies: Array[ZoneDef] = []
	for zone: ZoneDef in zones:
		zone_copies.append(zone.duplicate())
	copy.zones = zone_copies
	var team_copies: Array[TeamDef] = []
	for team: TeamDef in teams:
		team_copies.append(team.duplicate())
	copy.teams = team_copies
	return copy

func zone(zone_id: StringName) -> ZoneDef:
	for candidate: ZoneDef in zones:
		if candidate.id == zone_id:
			return candidate
	return null

## Rooms that shelter, which is what a safe-room variant is a question about.
func sheltered_zones() -> Array[ZoneDef]:
	var found: Array[ZoneDef] = []
	for candidate: ZoneDef in zones:
		if candidate.role == ZoneDef.Role.CASH_ROOM:
			found.append(candidate)
	return found
