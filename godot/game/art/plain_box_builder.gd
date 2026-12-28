class_name PlainBoxBuilder
extends RefCounted
## PT26-2: the whole drawn world of a grey test level (LevelDef.plain): every
## blocker as a flat box, each room's floor in its purpose's colour, a plain
## pitched roof on each house, and the land round the lot. No models, textures,
## doors or lamps; LOOK.md and the style gate do not apply to it. Presentation
## only: nothing here is collision and no rule reads it. PT29-1: a room that is
## finished (RoomArt) draws its own floor, stairs and furniture, so they are left out.

const WALLS: Color = Color(0.80, 0.80, 0.78)
const COVER: Color = Color(0.62, 0.60, 0.57)
const LAWN: Color = Color(0.47, 0.58, 0.38)
const ROOF: Color = Color(0.52, 0.44, 0.40)
## By the room's kind (its id without the house's suffix).
const ROOMS: Dictionary[String, Color] = {
	"study": Color(0.92, 0.78, 0.28), "bedroom": Color(0.92, 0.78, 0.28),
	"jail": Color(0.78, 0.30, 0.27), "cellar": Color(0.78, 0.30, 0.27),
	"living_room": Color(0.42, 0.58, 0.80), "laundry": Color(0.60, 0.48, 0.80),
	"playroom": Color(0.88, 0.55, 0.30), "kids_room": Color(0.90, 0.62, 0.72),
	"kitchen": Color(0.30, 0.66, 0.64), "garage": Color(0.55, 0.56, 0.58),
}
## The windows on the wall that faces the other family: painted on, never an opening.
const PANE: Color = Color(0.20, 0.24, 0.30)
const PANE_WIDE: float = 160.0
const PANE_FROM: float = 100.0 ## over the room's floor
const PANE_TO: float = 220.0
## The painted floor lies this far over the slab it is on.
const PAINT: float = 0.4
const ROOF_RISE: float = 260.0
const EAVES: float = 40.0
## The solid walls behind the finished rooms' faces (`_cores`), and how far inside them.
const CORE: Color = Color(0.60, 0.59, 0.55)
const CORE_BELOW: Color = Color(0.17, 0.16, 0.14)
const CORE_INSET: float = 0.4

static func build(level: MatchLevel, far: float) -> Array[MeshInstance3D]:
	if RoomArt.whole(level):
		return _finished(level)
	var parts: Array[MeshInstance3D] = []
	var blockers: Array[AABB] = level.collision.blockers
	var ground_y: float = ground_top(level.zones)
	var cover: Dictionary[AABB, bool] = {}
	for box: AABB in level.level.furniture:
		cover[box] = true

	var finished: Array[ZoneDef] = RoomArt.zones(level)
	var solids: SurfaceTool = _tool()
	var lawn: SurfaceTool = _tool()
	for box: AABB in blockers:
		if RoomArt.draws(finished, box):
			continue
		if is_earth(box, level.collision.bounds, ground_y):
			_box(lawn, box, WALLS, LAWN)
		else:
			_box(solids, box, COVER if cover.has(box) else WALLS, COVER if cover.has(box) else WALLS)
	for zone: ZoneDef in level.zones:
		var colour: Color = ROOMS.get(String(zone.id).left(-2), Color.TRANSPARENT)
		if colour.a > 0.0 and not finished.has(zone):
			for patch: Rect2 in floor_patches(zone, blockers):
				_flat(solids, patch, zone.bounds.position.y + PAINT, colour)
	# A doorway stands on the lot's earth where there is no basement: its sill is
	# painted like the others, or a strip of lawn shows between the walls.
	for opening: AABB in level.level.doorways:
		if absf(opening.position.y - ground_y) < 1.0:
			_flat(solids, Rect2(opening.position.x, opening.position.z, opening.size.x, opening.size.z),
				ground_y + PAINT, WALLS)
	for house: AABB in _houses(level):
		_pitched_roof(solids, house)
	for pane: AABB in window_panes(level):
		_box(solids, pane, PANE, PANE)
	parts.append(_instance(solids))
	parts.append_array(RoomArt.build(level))

	# The land round the lot, open over the lot itself: one sheet would cover the
	# cellar pit and the jail stairs. Level with the lawn: any step shows as a line.
	var lot: AABB = level.collision.bounds
	var reach: float = far * 2.0
	var y: float = ground_y
	_flat(lawn, Rect2(lot.position.x - reach, lot.position.z - reach, lot.size.x + reach * 2.0, reach), y, LAWN)
	_flat(lawn, Rect2(lot.position.x - reach, lot.end.z, lot.size.x + reach * 2.0, reach), y, LAWN)
	_flat(lawn, Rect2(lot.position.x - reach, lot.position.z, reach, lot.size.z), y, LAWN)
	_flat(lawn, Rect2(lot.end.x, lot.position.z, reach, lot.size.z), y, LAWN)
	var land: MeshInstance3D = _instance(lawn)
	land.layers = WorldBackdrop.OUTDOOR_LAYER
	parts.append(land)
	return parts

## PT30-1: the solid walls themselves, a hair inside their drawn faces, in one flat
## colour: where two drawn faces meet at a corner a slit as thin as a thread showed the
## garden behind the house. Lit by nothing, drawn after the rooms, so it costs little.
static func _cores(level: MatchLevel, finished: Array[ZoneDef], ground_y: float) -> MeshInstance3D:
	var inside: SurfaceTool = _tool()
	for box: AABB in level.collision.blockers:
		if RoomArt.draws(finished, box) or level.level.furniture.has(box):
			continue
		var below: bool = box.end.y <= ground_y + 1.0
		_box(inside, box.grow(-CORE_INSET), CORE_BELOW if below else CORE, CORE_BELOW if below else CORE)
	var cores: MeshInstance3D = _instance(inside)
	cores.name = "wall_cores"
	var look: StandardMaterial3D = cores.mesh.surface_get_material(0)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.render_priority = 1
	cores.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cores

## PT29-3: a map with every room and both outsides finished: nothing of the plain boxes
## is seen. They only throw the houses' shadow; the land is ExteriorBuilder's (GameMain).
static func _finished(level: MatchLevel) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = RoomArt.build(level) + RoomArt.doorways(level) + RoomArt.houses(level)
	var ground_y: float = ground_top(level.zones)
	var solids: SurfaceTool = _tool()
	var finished: Array[ZoneDef] = RoomArt.zones(level)
	for box: AABB in level.collision.blockers:
		if not RoomArt.draws(finished, box) and not is_earth(box, level.collision.bounds, ground_y) \
				and box.end.y > ground_y + 1.0 and not level.level.furniture.has(box):
			_box(solids, box, WALLS, WALLS)
	for house: AABB in _houses(level):
		_pitched_roof(solids, house)
	var shadow: MeshInstance3D = _instance(solids)
	shadow.name = "house_shadows"
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parts.append(shadow)
	parts.append(_cores(level, finished, ground_y))
	# The same grass on to the horizon, round the lot, as WorldBackdrop.ground lays it
	# under the house's: a whole sheet would cover the cellar pits.
	var lot: AABB = level.collision.bounds
	var reach: float = ChaseCamera.FAR_PLANE * 2.0
	var land: SurfaceTool = _tool()
	for strip: Rect2 in [Rect2(lot.position.x - reach, lot.position.z - reach, lot.size.x + reach * 2.0, reach),
			Rect2(lot.position.x - reach, lot.end.z, lot.size.x + reach * 2.0, reach),
			Rect2(lot.position.x - reach, lot.position.z, reach, lot.size.z),
			Rect2(lot.end.x, lot.position.z, reach, lot.size.z)]:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var at: Vector2 = strip.position + strip.size * corner
			land.set_normal(Vector3.UP)
			land.set_uv(at)
			land.add_vertex(Vector3(at.x, ground_y - WorldBackdrop.GROUND_DROP, at.y))
	var far: MeshInstance3D = MeshInstance3D.new()
	land.set_material(ArtTheme.current().floors.get(&"yard", null))
	far.mesh = land.commit()
	far.name = "far_grass"
	far.layers = WorldBackdrop.OUTDOOR_LAYER
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.append(far)
	return parts

## The lawn's height: the floor of the widest outdoor zone (a yard, never a pit).
static func ground_top(zones: Array[ZoneDef]) -> float:
	var widest: ZoneDef = null
	for zone: ZoneDef in zones:
		if zone.outdoor and (widest == null or zone.bounds.size.x * zone.bounds.size.z
				> widest.bounds.size.x * widest.bounds.size.z):
			widest = zone
	return widest.bounds.position.y if widest != null else 0.0

## A piece of the lot's ground: from the shell's bottom up to the lawn.
static func is_earth(box: AABB, shell: AABB, ground_y: float) -> bool:
	return absf(box.position.y - shell.position.y) < 1.0 and absf(box.end.y - ground_y) < 1.0

## Where `zone` has floor: the tops, level with its own floor, of the boxes under it.
static func floor_patches(zone: ZoneDef, blockers: Array[AABB]) -> Array[Rect2]:
	var room: Rect2 = Rect2(zone.bounds.position.x, zone.bounds.position.z,
		zone.bounds.size.x, zone.bounds.size.z)
	var found: Array[Rect2] = []
	for box: AABB in blockers:
		if absf(box.end.y - zone.bounds.position.y) > 0.5:
			continue
		var part: Rect2 = room.intersection(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		if part.size.x > 0.5 and part.size.y > 0.5:
			found.append(part)
	return found

## One pane a room on the wall between it and the other family, thick enough to show
## on both faces. The face inside is left bare where something stands against it.
static func window_panes(level: MatchLevel) -> Array[AABB]:
	var panes: Array[AABB] = []
	var middle: float = level.collision.bounds.get_center().x
	for house: AABB in _houses(level):
		var walls: AABB = house.grow(-EAVES)
		var side: float = signf(middle - walls.get_center().x)
		var outer: float = walls.end.x if side > 0.0 else walls.position.x
		var inner: float = outer - side * MinimapOutline.WALL
		for zone: ZoneDef in level.zones:
			var edge: float = zone.bounds.end.x if side > 0.0 else zone.bounds.position.x
			if zone.outdoor or absf(edge - inner) > 1.0:
				continue
			var from: Vector3 = Vector3(minf(outer, inner), zone.bounds.position.y + PANE_FROM,
				zone.bounds.get_center().z - PANE_WIDE * 0.5)
			var pane: AABB = AABB(from, Vector3(MinimapOutline.WALL, PANE_TO - PANE_FROM, PANE_WIDE))
			var against: AABB = pane
			against.position.x -= side * 2.0
			var hidden: bool = level.collision.blockers.any(func(box: AABB) -> bool:
				return box.intersects(against) and not box.intersects(pane) and box.end.y > pane.get_center().y)
			pane.size.x += PAINT if hidden else PAINT * 2.0
			if side < 0.0 or not hidden:
				pane.position.x -= PAINT
			panes.append(pane)
	return panes

## Each family's top storey, walls included: what its pitched roof covers.
static func _houses(level: MatchLevel) -> Array[AABB]:
	var found: Array[AABB] = []
	for team: TeamDef in level.teams:
		var top: float = -INF
		var house: AABB = AABB()
		for zone: ZoneDef in level.zones:
			if zone.outdoor or zone.owner_team != team.id:
				continue
			if zone.bounds.position.y > top + 1.0:
				top = zone.bounds.position.y
				house = zone.bounds
			elif absf(zone.bounds.position.y - top) <= 1.0:
				house = house.merge(zone.bounds)
		if house.size.x > 0.0:
			found.append(house.grow(MinimapOutline.WALL + EAVES))
	return found

## A ridge along x over `house`, its eaves at the top of the storey's flat roof.
static func _pitched_roof(into: SurfaceTool, house: AABB) -> void:
	var y: float = house.end.y - MinimapOutline.WALL - EAVES + 1.0
	var a: Vector3 = Vector3(house.position.x, y, house.position.z)
	var b: Vector3 = Vector3(house.end.x, y, house.position.z)
	var c: Vector3 = Vector3(house.end.x, y, house.end.z)
	var d: Vector3 = Vector3(house.position.x, y, house.end.z)
	var middle: float = house.get_center().z
	var west: Vector3 = Vector3(a.x, y + ROOF_RISE, middle)
	var east: Vector3 = Vector3(b.x, y + ROOF_RISE, middle)
	_quad(into, [a, b, east, west], Vector3(0.0, house.size.z * 0.5, -ROOF_RISE).normalized(), ROOF)
	_quad(into, [d, c, east, west], Vector3(0.0, house.size.z * 0.5, ROOF_RISE).normalized(), ROOF)
	_quad(into, [a, d, west, west], Vector3.LEFT, ROOF)
	_quad(into, [b, c, east, east], Vector3.RIGHT, ROOF)
	_quad(into, [a, b, c, d], Vector3.DOWN, ROOF)

static func _tool() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

static func _instance(from: SurfaceTool) -> MeshInstance3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	from.set_material(material)
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = from.commit()
	return part

static func _box(into: SurfaceTool, box: AABB, sides: Color, top: Color) -> void:
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for high: bool in [false, true]:
			var normal: Vector3 = Vector3.ZERO
			normal[axis] = 1.0 if high else -1.0
			var corners: Array[Vector3] = []
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var at: Vector3 = box.position
				at[axis] = box.end[axis] if high else box.position[axis]
				at[u] += box.size[u] * float(step.x)
				at[v] += box.size[v] * float(step.y)
				corners.append(at)
			_quad(into, corners, normal, top if axis == 1 and high else sides)

static func _flat(into: SurfaceTool, at: Rect2, y: float, colour: Color) -> void:
	_quad(into, [Vector3(at.position.x, y, at.position.y), Vector3(at.end.x, y, at.position.y),
		Vector3(at.end.x, y, at.end.y), Vector3(at.position.x, y, at.end.y)], Vector3.UP, colour)

## Two triangles, wound so the front (clockwise in Godot) faces along `normal`.
static func _quad(into: SurfaceTool, corners: Array[Vector3], normal: Vector3, colour: Color) -> void:
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		into.set_normal(normal)
		into.set_color(colour)
		into.add_vertex(corners[i])
