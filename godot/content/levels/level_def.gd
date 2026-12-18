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
const DOORWAY_FLAT_KINDS: Array[String] = ["rug", "doormat"]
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
