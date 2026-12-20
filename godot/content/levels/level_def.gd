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
## Kinds whose open leaves lie flat on the wall. A door's leaves (DoorSwinger)
## open square to the wall: hinged at a jamb, half the opening long, so both
## their sweep and where they come to rest lie inside doorway_zone (a 240
## opening's 120 leaf against DOORWAY_CLEAR 125), and need no strip.
const DOORWAY_FLAT_LEAF_KINDS: Array[StringName] = [&"window"]

## PT20-1: the wall strips the open leaves of an opening of `kind` rest
## against: for each jamb and each face of the wall, along the wall from the
## jamb outward by a leaf (half the opening's width) plus DOORWAY_REST_MARGIN,
## DOORWAY_REST_DEPTH out from the face, from the opening's base to its head.
## Four boxes for a window, none for a door (DOORWAY_FLAT_LEAF_KINDS).
static func doorway_rest_zones(opening: AABB, kind: StringName) -> Array[AABB]:
	var strips: Array[AABB] = []
	if not DOORWAY_FLAT_LEAF_KINDS.has(kind):
		return strips
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var along: int = 2 - thin
	var reach: float = opening.size[along] * 0.5 + DOORWAY_REST_MARGIN
	for low_jamb: bool in [true, false]:
		for near_face: bool in [true, false]:
			var strip: AABB = opening
			strip.size[along] = reach
			strip.position[along] = opening.position[along] - reach if low_jamb \
				else opening.end[along]
			strip.size[thin] = DOORWAY_REST_DEPTH
			strip.position[thin] = opening.position[thin] - DOORWAY_REST_DEPTH if near_face \
				else opening.end[thin]
			strips.append(strip)
	return strips

## PT20-4 (REVIEW): where a body dropping out of an upstairs window lands. On the
## ground under the opening's OUTSIDE face: the opening's width plus LANDING_SIDE
## each way along the wall, LANDING_DEPTH out from the face, from the ground up
## to the opening's head. Like a doorway's clear zone, nothing that stands may be
## in it (flat things may: rugs, mats, the patio's own floor).
const LANDING_DEPTH: float = 200.0
const LANDING_SIDE: float = 60.0

## The landing zone of `opening` on its side `out_sign` (+1 / -1 along the wall's
## thin axis), down to `ground`.
static func landing_zone(opening: AABB, ground: float, out_sign: float) -> AABB:
	var thin: int = 0 if opening.size.x < opening.size.z else 2
	var along: int = 2 - thin
	var zone: AABB = opening
	zone.position[along] -= LANDING_SIDE
	zone.size[along] += LANDING_SIDE * 2.0
	zone.position[thin] = opening.end[thin] if out_sign > 0.0 else opening.position[thin] - LANDING_DEPTH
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
