class_name RoomArt
extends RefCounted
## PT29-1: a map's finished rooms, and (PT29-3) its houses' outsides. Each room is one
## mesh with its light worked out beforehand (tools/rooms, packed by
## tools/pack_room.gd), drawn in both houses: authored in House A's place, House B is
## the half turn about the middle of the lot. Presentation only: the solid shapes are
## the level's own, and no rule reads this.

## By map id, then by the room's kind (its zone's id without the house's suffix).
const ROOMS: Dictionary[String, Dictionary] = {
	"suburban": {
		"living_room": "res://art/rooms/living.res", "kitchen": "res://art/rooms/kitchen.res",
		"laundry": "res://art/rooms/laundry.res", "garage": "res://art/rooms/garage.res",
		"study": "res://art/rooms/study.res", "playroom": "res://art/rooms/playroom.res",
		"bedroom": "res://art/rooms/bedroom.res", "kids_room": "res://art/rooms/kids.res",
		"jail": "res://art/rooms/basement.res",
	},
}
## House B's own colour on the walls that are blue-grey in House A: a warm clay.
const WALLS_B: Vector3 = Vector3(1.30, 0.93, 0.70)
## A map whose every room is finished also has its houses' outsides (house.py).
const HOUSES: Dictionary[String, String] = {"suburban": "res://art/rooms/house.res"}
## The two houses' own colours (sRGB): their siding, and their door and shutters.
const SIDING: Array[Color] = [Color(0.72, 0.79, 0.77), Color(0.86, 0.78, 0.66)]
const DOORS: Array[Color] = [Color(0.29, 0.42, 0.33), Color(0.62, 0.30, 0.21)]
## The paths round a finished map's houses, House A, on the ground: x, z, size, what
## they are paved with (an ExteriorBuilder key), and whether they end in a street gate.
const PAVING: Dictionary[String, Array] = {
	"suburban": [
		{"rect": Rect2(1100.0, 0.0, 500.0, 425.0), "key": &"pavement", "lift": 0.9, "gate": true}, # the drive
		{"rect": Rect2(1770.0, 0.0, 180.0, 665.0), "key": &"patio", "lift": 0.9, "gate": true}, # the front walk
		{"rect": Rect2(1950.0, 480.0, 850.0, 130.0), "key": &"patio", "lift": 0.8}, # round to the main gate
		{"rect": Rect2(2670.0, 610.0, 130.0, 1315.0), "key": &"patio", "lift": 0.8},
		{"rect": Rect2(2800.0, 1795.0, 825.0, 130.0), "key": &"patio", "lift": 0.8},
		{"rect": Rect2(2670.0, 1925.0, 130.0, 610.0), "key": &"patio", "lift": 0.8}, # and to the back door
		{"rect": Rect2(2440.0, 2405.0, 230.0, 130.0), "key": &"patio", "lift": 0.8},
		{"rect": Rect2(2126.0, 2397.0, 314.0, 330.0), "key": &"patio", "lift": 0.9}, # the back patio
		{"rect": Rect2(1130.0, 2397.0, 160.0, 330.0), "key": &"patio", "lift": 0.9}, # the head of the cellar steps
	],
}
## Where the ground is open under a finished map's house, House A: the way down to the
## basement. No lawn is laid over it.
const WAYS_DOWN: Dictionary[String, Array] = {"suburban": [Rect2(1060.0, 1781.0, 200.0, 384.0)]}
## Planted beds along a finished map's houses, House A: x, z, size. Drawn only.
const BEDS: Dictionary[String, Array] = {
	"suburban": [
		Rect2(2026.0, 612.0, 410.0, 50.0), Rect2(2444.0, 700.0, 50.0, 1640.0),
		Rect2(976.0, 760.0, 50.0, 1580.0), Rect2(1034.0, 2399.0, 90.0, 50.0),
	],
}
## Trees in the gardens, House A: where the trunk stands (build_suburban.gd's boxes).
const TREES: Dictionary[String, Array] = {"suburban": [Vector2(520.0, 1700.0), Vector2(2450.0, 3250.0)]}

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
	return _drawn(level, "room", "")

## PT30-2: the boards and thresholds in each room's doorways, apart from the room: they
## show from the other side of a shut door as well.
static func doorways(level: MatchLevel) -> Array[MeshInstance3D]:
	return _drawn(level, "frames", "_doorways")

static func _drawn(level: MatchLevel, what: String, suffix: String) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	var rooms: Dictionary = ROOMS.get(MatchLevel.MAPS[level.map_index]["id"], {})
	for zone: ZoneDef in zones(level):
		var path: String = String(rooms[kind(zone)]).replace(".res", suffix + ".res")
		if not ResourceLoader.exists(path):
			continue
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = "%s_%s" % [what, zone.id]
		part.mesh = load(path)
		part.transform = _placed(level, zone)
		if String(zone.id).ends_with("_b"):
			for s: int in part.mesh.get_surface_count():
				var look: ShaderMaterial = part.mesh.surface_get_material(s).duplicate()
				look.set_shader_parameter(&"wall_tint", WALLS_B)
				part.set_surface_override_material(s, look)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(part)
	return made

## True when a finished room draws `box` itself: it stands wholly inside one.
static func draws(inside: Array[ZoneDef], box: AABB) -> bool:
	for zone: ZoneDef in inside:
		if zone.bounds.grow(0.5).encloses(box):
			return true
	return false

## The outsides of both houses, or nothing for a map without them.
static func houses(level: MatchLevel) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	var path: String = houses_path(level)
	if path == "":
		return made
	for zone: ZoneDef in zones(level):
		if kind(zone) != "living_room":
			continue
		var side: int = 1 if String(zone.id).ends_with("_b") else 0
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = "house_%s" % ["a", "b"][side]
		part.mesh = load(path)
		part.transform = _placed(level, zone)
		part.layers = WorldBackdrop.OUTDOOR_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s: int in part.mesh.get_surface_count():
			var name: String = part.mesh.surface_get_material(s).resource_name
			if name == "siding" or name == "door":
				var look: StandardMaterial3D = part.mesh.surface_get_material(s).duplicate()
				look.albedo_color = SIDING[side] if name == "siding" else DOORS[side]
				part.set_surface_override_material(s, look)
		made.append(part)
	return made

## BEDS, WAYS_DOWN and TREES for both houses. A turned one is the half turn of House A's.
static func beds(level: MatchLevel) -> Array[Rect2]:
	return _both(level, BEDS)

static func ways_down(level: MatchLevel) -> Array[Rect2]:
	return _both(level, WAYS_DOWN)

static func _both(level: MatchLevel, of: Dictionary[String, Array]) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var middle: Vector3 = level.collision.bounds.get_center() * 2.0
	for bed: Rect2 in of.get(MatchLevel.MAPS[level.map_index]["id"], []):
		found.append(bed)
		found.append(Rect2(middle.x - bed.end.x, middle.z - bed.end.y, bed.size.x, bed.size.y))
	return found

static func trees(level: MatchLevel) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var middle: Vector3 = level.collision.bounds.get_center() * 2.0
	for at: Vector2 in TREES.get(MatchLevel.MAPS[level.map_index]["id"], []):
		found.append(at)
		found.append(Vector2(middle.x, middle.z) - at)
	return found

static func paving(level: MatchLevel) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for path: Dictionary in PAVING.get(MatchLevel.MAPS[level.map_index]["id"], []):
		for turned: bool in [false, true]:
			var made: Dictionary = path.duplicate()
			if turned:
				var middle: Vector3 = level.collision.bounds.get_center() * 2.0
				var at: Rect2 = path["rect"]
				made["rect"] = Rect2(middle.x - at.end.x, middle.z - at.end.y, at.size.x, at.size.y)
			found.append(made)
	return found

## An opening with no door in it on a finished map: the 400-wide one, the study's open
## window, and the way into the jail from the cellar, whose gate stands open (tools/rooms/rooms.py).
static func open_way(level: MatchLevel, opening: AABB, kind_of: StringName = &"") -> bool:
	return level.level != null and level.level.plain \
		and (maxf(opening.size.x, opening.size.z) > 300.0 or kind_of == &"window"
			or opening.position.y < PlainBoxBuilder.ground_top(level.zones) - 1.0)

## True when every room of `level` is finished, and its houses' outsides with them.
static func whole(level: MatchLevel) -> bool:
	if houses_path(level) == "":
		return false
	var done: Array[ZoneDef] = zones(level)
	return level.zones.all(func(zone: ZoneDef) -> bool: return zone.outdoor or done.has(zone))

static func houses_path(level: MatchLevel) -> String:
	var path: String = HOUSES.get(MatchLevel.MAPS[level.map_index]["id"], "")
	return path if path != "" and ResourceLoader.exists(path) else ""

static func _placed(level: MatchLevel, zone: ZoneDef) -> Transform3D:
	if String(zone.id).ends_with("_a"):
		return Transform3D.IDENTITY
	var middle: Vector3 = level.collision.bounds.get_center() * Vector3(2.0, 0.0, 2.0)
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), middle)
