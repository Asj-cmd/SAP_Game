class_name RoomArt
extends RefCounted
## PT29-1: the finished rooms of a map whose other rooms are still grey. Each is one
## mesh with its light worked out beforehand (tools/rooms, packed by
## tools/pack_room.gd), drawn in both houses: authored in House A's place, House B is
## the half turn about the middle of the lot. Presentation only: the solid shapes are
## the level's own, and no rule reads this.

## By map id, then by the room's kind (its zone's id without the house's suffix).
const ROOMS: Dictionary[String, Dictionary] = {
	"suburban": {"living_room": "res://art/rooms/living.res"},
}
## Windows of a finished room, House A, on the outside of the wall: (box). They are
## painted, never openings, like PlainBoxBuilder's own.
const PANES: Dictionary[String, Array] = {
	"living_room": [
		AABB(Vector3(2150.0, 485.0, 664.6), Vector3(240.0, 110.0, 1.0)),
		AABB(Vector3(2439.4, 485.0, 720.0), Vector3(1.0, 110.0, 170.0)),
	],
}

## The finished rooms of `level`, as zones; empty for a map without any.
static func zones(level: MatchLevel) -> Array[ZoneDef]:
	var found: Array[ZoneDef] = []
	var rooms: Dictionary = ROOMS.get(MatchLevel.MAPS[level.map_index]["id"], {})
	for zone: ZoneDef in level.zones:
		if rooms.has(kind(zone)) and ResourceLoader.exists(rooms[kind(zone)]):
			found.append(zone)
	return found

static func kind(zone: ZoneDef) -> String:
	return String(zone.id).left(-2)

static func build(level: MatchLevel) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	var rooms: Dictionary = ROOMS.get(MatchLevel.MAPS[level.map_index]["id"], {})
	for zone: ZoneDef in zones(level):
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = "room_%s" % zone.id
		part.mesh = load(rooms[kind(zone)])
		part.transform = _placed(level, zone)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(part)
	return made

## True when a finished room draws `box` itself: it stands wholly inside one.
static func draws(inside: Array[ZoneDef], box: AABB) -> bool:
	for zone: ZoneDef in inside:
		if zone.bounds.grow(0.5).encloses(box):
			return true
	return false

static func panes(level: MatchLevel) -> Array[AABB]:
	var found: Array[AABB] = []
	for zone: ZoneDef in zones(level):
		for pane: AABB in PANES.get(kind(zone), []):
			found.append(_placed(level, zone) * pane)
	return found

static func _placed(level: MatchLevel, zone: ZoneDef) -> Transform3D:
	if String(zone.id).ends_with("_a"):
		return Transform3D.IDENTITY
	var middle: Vector3 = level.collision.bounds.get_center() * Vector3(2.0, 0.0, 2.0)
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), middle)
