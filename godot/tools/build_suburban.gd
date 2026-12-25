extends "res://tools/build_house.gd"
## PT26-2: writes the "Suburban (grey)" blockout, game/blockout/suburban.tscn.
##
##   godot --headless --path godot --script res://tools/build_suburban.gd
##   godot --headless --path godot --script res://tools/bake_blockout_headless.gd -- \
##       --scene=res://game/blockout/suburban.tscn --out=res://content/levels/suburban.tres --id=suburban
##
## Shares the house's lot, fence, zones and scene primitives by extending
## build_house.gd, whose own output it never touches. Two differences matter:
## coordinates here are LOT coordinates for House A (PLAN PT26-2's own numbers), so
## `_place` adds no offset; and the lot's ground has holes, for the basement and the
## cellar pit. House B is the same half turn about the middle of the lot.

const BASEMENT: float = GROUND - STOREY ## -60, the basement floor
## The shell's bottom. A whole number of 30-high layers under every floor, so the
## walkable grid meets each floor at the same phase as the house's.
const BOTTOM: float = -120.0
const CEILING: float = STOREY - SLAB ## 320
const HALF: float = WALL * 0.5

## Wall centre lines.
const X0: float = 1045.0
const X1: float = 1735.0
const X2: float = 2425.0
const Z_GARAGE: float = 440.0
const Z0: float = 680.0
const Z1: float = 1530.0
const Z2: float = 2380.0
const JAIL_X: float = 2045.0

const STAIR_W: float = 240.0
const FRONT_STAIR: Vector2 = Vector2(2170.0, 815.0) ## low corner; climbs +z
const BACK_STAIR: Vector2 = Vector2(1060.0, 1665.0) ## low corner; climbs -z, jail stairs under it
const OUTSIDE_STAIR: Vector2 = Vector2(464.0, 2395.0) ## low corner; climbs +x
const PLATFORM_END: float = 1320.0
const PIT: Rect2 = Rect2(1450.0, 2395.0, 240.0, 676.0)
const PIT_FLAT: float = 100.0
## A back-stair tread is a floating box this thick, leaving 300 over the jail stairs.
const TREAD_THICK: float = 60.0
const LOW_RAIL: float = 100.0
## The wall beside the jail stairs: a body's radius, so it fills the back stairs'
## hole upstairs exactly and stops short of the rail there.
const STAIR_WALL: float = BODY

const SPAWNS: Array[Vector2] = [
	Vector2(50.0, 200.0), Vector2(300.0, 200.0), Vector2(550.0, 200.0), Vector2(800.0, 200.0)]
## Two in the bedroom, then two in the study, as in the house.
const CASH: Array[Vector2] = [
	Vector2(1960.0, 2200.0), Vector2(2280.0, 2140.0), Vector2(1200.0, 1260.0), Vector2(1540.0, 900.0)]

func _initialize() -> void:
	_draw_ground_floor()
	_draw_upstairs()
	_draw_basement()
	_draw_stairs()
	_draw_cover()
	if not _doorways_clear():
		quit(1)
		return

	_root = Node3D.new()
	_root.name = "SuburbanBlockout"
	_root.set_meta(&"plain", true)
	_box("shell", Vector3(LOT_W * 0.5, (BOTTOM + LOT_H) * 0.5, LOT_D * 0.5),
		Vector3(LOT_W + GARDEN_EXTRA * 2.0, LOT_H - BOTTOM, LOT_D))
	_earth()
	_stamp(false, &"team_a", "a")
	_stamp(true, &"team_b", "b")
	_outdoors()

	var scene: PackedScene = PackedScene.new()
	_own(_root)
	scene.pack(_root)
	var path: String = "res://game/blockout/suburban.tscn"
	var wrote: int = ResourceSaver.save(scene, path)
	print("%s: %s, %d blockers" % [path, "written" if wrote == OK else "FAILED (%d)" % wrote, _count])
	quit(0 if wrote == OK else 1)

## Lot coordinates already: only the half turn is left to do.
func _place(box: AABB, turned: bool) -> AABB:
	if not turned:
		return box
	return AABB(Vector3(LOT_W - box.position.x - box.size.x, box.position.y,
		LOT_D - box.position.z - box.size.z), box.size)

# ---- the ground ----

## The lot from the shell's bottom to y 300, in pieces round each house's basement
## and cellar pit.
func _earth() -> void:
	var holes: Array[Rect2] = []
	for turned: bool in [false, true]:
		holes.append(_flat(_basement_outside(), turned))
		holes.append(_flat(PIT, turned))
	for piece: Rect2 in _cut(Rect2(-GARDEN_EXTRA, 0.0, LOT_W + GARDEN_EXTRA * 2.0, LOT_D), holes):
		_blocker(AABB(Vector3(piece.position.x, BOTTOM, piece.position.y),
			Vector3(piece.size.x, GROUND - BOTTOM, piece.size.y)))

func _basement_outside() -> Rect2:
	return Rect2(X0 - HALF, Z1 - HALF, JAIL_X - X0 + WALL, Z2 - Z1 + WALL)

## `area` without `holes`, cut on the holes' own edges and merged along x. (The
## house's `_slab_at` cannot carry a negative x.)
func _cut(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var xs: Array[float] = [area.position.x, area.end.x]
	var zs: Array[float] = [area.position.y, area.end.y]
	for hole: Rect2 in holes:
		xs.append_array([hole.position.x, hole.end.x])
		zs.append_array([hole.position.y, hole.end.y])
	xs.sort()
	zs.sort()
	var pieces: Array[Rect2] = []
	for zi: int in zs.size() - 1:
		if zs[zi + 1] - zs[zi] < 0.5:
			continue
		var open_run: bool = false
		for xi: int in xs.size() - 1:
			if xs[xi + 1] - xs[xi] < 0.5:
				continue
			var cell: Rect2 = Rect2(xs[xi], zs[zi], xs[xi + 1] - xs[xi], zs[zi + 1] - zs[zi])
			var hollow: bool = false
			for hole: Rect2 in holes:
				if hole.has_point(cell.get_center()):
					hollow = true
			if hollow:
				open_run = false
			elif open_run:
				pieces[-1] = pieces[-1].merge(cell)
			else:
				pieces.append(cell)
				open_run = true
	return pieces

func _slab(top: float, area: Rect2, holes: Array[Rect2], thick: float = SLAB) -> void:
	for piece: Rect2 in _cut(area, holes):
		_solid(AABB(Vector3(piece.position.x, top - thick, piece.position.y),
			Vector3(piece.size.x, thick, piece.size.y)))

# ---- walls ----

## A wall centred on `at`, running from `from` to `to` along x or z. Each gap is
## (centre, width, sill, head), heights over `base`.
func _wall(along_x: bool, at: float, from: float, to: float, base: float, top: float,
		gaps: Array[Vector4] = []) -> void:
	var cursor: float = from
	for gap: Vector4 in gaps:
		var lo: float = gap.x - gap.y * 0.5
		var hi: float = gap.x + gap.y * 0.5
		_wall_piece(along_x, at, cursor, lo, base, top)
		_wall_piece(along_x, at, lo, hi, base, base + gap.z)
		_wall_piece(along_x, at, lo, hi, base + gap.w, top)
		cursor = hi
	_wall_piece(along_x, at, cursor, to, base, top)

func _wall_piece(along_x: bool, at: float, from: float, to: float, base: float, top: float) -> void:
	if to - from < 0.5 or top - base < 0.5:
		return
	if along_x:
		_solid(AABB(Vector3(from, base, at - HALF), Vector3(to - from, top - base, WALL)))
	else:
		_solid(AABB(Vector3(at - HALF, base, from), Vector3(WALL, top - base, to - from)))

func _door(centre: float) -> Vector4:
	return Vector4(centre, DOOR, 0.0, HEAD)

## Walls along x own the corners, except that the middle wall (X1) runs through,
## so no two walls share a volume.
func _draw_ground_floor() -> void:
	var top: float = GROUND + CEILING
	_wall(true, Z_GARAGE, X0 - HALF, X1 + HALF, GROUND, top, [Vector4(1390.0, 480.0, 0.0, 260.0)])
	_wall(true, Z0, X1 + HALF, X2 + HALF, GROUND, top, [_door(1950.0)])
	_wall(true, Z1, X0 + HALF, X1 - HALF, GROUND, top, [_door(1480.0)])
	_wall(true, Z1, X1 + HALF, X2 - HALF, GROUND, top, [_door(1950.0)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, GROUND, top, [_door(1180.0)])
	_wall(false, X0, Z_GARAGE + HALF, Z2 - HALF, GROUND, top)
	_wall(false, X1, Z_GARAGE + HALF, Z2 - HALF, GROUND, top, [_door(1150.0), _door(1900.0)])
	_wall(false, X2, Z0 + HALF, Z2 - HALF, GROUND, top, [_door(1900.0)])
	_doorway(&"front", true, 1950.0, Z0, GROUND, DOOR)
	_doorway(&"outer", true, 1180.0, Z2, GROUND, DOOR)
	_doorway(&"outer", false, 1900.0, X2, GROUND, DOOR)
	_inner_doorways(GROUND)
	# The garage's flat roof, from its front to the study's outer wall.
	_slab(UPPER, Rect2(X0 - HALF, Z_GARAGE - HALF - 3.0, X1 - X0 + WALL, Z0 - Z_GARAGE + 3.0), [])

func _inner_doorways(base: float) -> void:
	_doorway(&"interior", false, 1150.0, X1, base, DOOR)
	_doorway(&"interior", true, 1480.0, Z1, base, DOOR)
	_doorway(&"interior", true, 1950.0, Z1, base, DOOR)
	_doorway(&"interior", false, 1900.0, X1, base, DOOR)

func _draw_upstairs() -> void:
	var top: float = UPPER + CEILING
	_slab(UPPER, _outline(), [_front_hole(), _back_hole()])
	_wall(true, Z0, X0 - HALF, X2 + HALF, UPPER, top, [Vector4(1390.0, WINDOW, 60.0, 280.0)])
	_wall(true, Z1, X0 + HALF, X1 - HALF, UPPER, top, [_door(1480.0)])
	_wall(true, Z1, X1 + HALF, X2 - HALF, UPPER, top, [_door(1950.0)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, UPPER, top, [_door(1180.0)])
	_wall(false, X0, Z0 + HALF, Z2 - HALF, UPPER, top)
	_wall(false, X1, Z0 + HALF, Z2 - HALF, UPPER, top, [_door(1150.0), _door(1900.0)])
	_wall(false, X2, Z0 + HALF, Z2 - HALF, UPPER, top)
	_slab(ROOF, _outline(), [])
	_doorway(&"outer", true, 1180.0, Z2, UPPER, DOOR)
	_inner_doorways(UPPER)
	_doorways.append(AABB(Vector3(1390.0 - WINDOW * 0.5, UPPER + 60.0, Z0 - HALF), Vector3(WINDOW, 220.0, WALL)))
	_doorway_kinds.append(&"window")

	# Low rails tight to the stair holes: the open flank and the foot end.
	var front: Rect2 = _front_hole()
	_rail(Rect2(front.position.x - RAIL_THICK, front.position.y - RAIL_THICK, RAIL_THICK, front.size.y + RAIL_THICK))
	_rail(Rect2(front.position.x, front.position.y - RAIL_THICK, front.size.x, RAIL_THICK))
	var back: Rect2 = _back_hole()
	_rail(Rect2(back.end.x, back.position.y, RAIL_THICK, back.size.y + RAIL_THICK))
	_rail(Rect2(back.position.x, back.end.y, back.size.x, RAIL_THICK))

func _outline() -> Rect2:
	return Rect2(X0 - HALF, Z0 - HALF, X2 - X0 + WALL, Z2 - Z0 + WALL)

## The holes upstairs: the flight's footprint, grown by a body's radius on its open
## flank and at its foot (build_house `_stairwell`).
func _front_hole() -> Rect2:
	return Rect2(FRONT_STAIR.x - BODY, FRONT_STAIR.y - BODY, STAIR_W + BODY, FLIGHT_RUN + BODY)

func _back_hole() -> Rect2:
	return Rect2(BACK_STAIR.x, BACK_STAIR.y, STAIR_W + BODY, FLIGHT_RUN + BODY)

func _rail(at: Rect2) -> void:
	_solid(AABB(Vector3(at.position.x, UPPER, at.position.y), Vector3(at.size.x, LOW_RAIL, at.size.y)))

func _draw_basement() -> void:
	var out: Rect2 = _basement_outside()
	var ceiling: float = GROUND - SLAB
	_slab(BASEMENT, out, [], BASEMENT - BOTTOM)
	_slab(BASEMENT, PIT, [], BASEMENT - BOTTOM)
	_wall(true, Z1, out.position.x, out.end.x, BASEMENT, ceiling)
	_wall(true, Z2, out.position.x, out.end.x, BASEMENT, ceiling, [_door(1570.0)])
	_wall(false, X0, Z1 + HALF, Z2 - HALF, BASEMENT, ceiling)
	_wall(false, JAIL_X, Z1 + HALF, Z2 - HALF, BASEMENT, ceiling)
	_doorway(&"outer", true, 1570.0, Z2, BASEMENT, DOOR)
	# The ground floor over it, open over the jail stairs and their side wall. Not
	# grown: the wall stops a body overhanging the flank, and at the foot a head is
	# 180 under this slab.
	_slab(GROUND, out, [Rect2(BACK_STAIR.x, BACK_STAIR.y, STAIR_W + STAIR_WALL, FLIGHT_RUN)])

func _draw_stairs() -> void:
	for i: int in FLIGHT_STEPS:
		var rise: float = STEP * float(i + 1)
		var along: float = RUN * float(i)
		var up_z: float = FRONT_STAIR.y + along
		var down_z: float = BACK_STAIR.y + FLIGHT_RUN - along - RUN
		# Front stairs, solid to the floor.
		_solid(AABB(Vector3(FRONT_STAIR.x, GROUND, up_z), Vector3(STAIR_W, rise, RUN)))
		# Back stairs: floating treads, open to the jail stairs below.
		var under: float = GROUND + rise - TREAD_THICK
		_solid(AABB(Vector3(BACK_STAIR.x, under, down_z), Vector3(STAIR_W, TREAD_THICK, RUN)))
		# Jail stairs, solid to the basement floor, and the wall along their open
		# side, so nobody falls in from the back hall. Its top is level with the back
		# stairs' treads: any lower and it is a second, hidden flight beside them.
		_solid(AABB(Vector3(BACK_STAIR.x, BASEMENT, down_z), Vector3(STAIR_W, rise, RUN)))
		_solid(AABB(Vector3(BACK_STAIR.x + STAIR_W, BASEMENT, down_z),
			Vector3(STAIR_WALL, GROUND + rise - BASEMENT, RUN)))
		# Outside stairs, solid to the lawn.
		_solid(AABB(Vector3(OUTSIDE_STAIR.x + along, GROUND, OUTSIDE_STAIR.y), Vector3(RUN, rise, STAIR_W)))
		# Cellar steps, solid to the pit's floor.
		_solid(AABB(Vector3(PIT.position.x, BASEMENT, PIT.position.y + PIT_FLAT + along),
			Vector3(PIT.size.x, rise, RUN)))
	var platform_x: float = OUTSIDE_STAIR.x + FLIGHT_RUN
	_solid(AABB(Vector3(platform_x, UPPER - SLAB, OUTSIDE_STAIR.y), Vector3(PLATFORM_END - platform_x, SLAB, STAIR_W)))
	_solid(AABB(Vector3(PLATFORM_END - 20.0, GROUND, OUTSIDE_STAIR.y + STAIR_W - 20.0), Vector3(20.0, STOREY - SLAB, 20.0)))

## Cover: 120 you can get onto, 230 stops you. Plus the garage climb's bin and shed.
func _draw_cover() -> void:
	_cover(Rect2(892.0, 320.0, 120.0, 120.0), GROUND, TOP) # bin
	_cover(Rect2(867.0, 450.0, 150.0, 240.0), GROUND, 240.0) # shed
	_cover(Rect2(1290.0, 720.0, 180.0, 300.0), GROUND, TOP) # garage: the car
	_cover(Rect2(1980.0, 1840.0, 200.0, 120.0), GROUND, TOP) # kitchen: the island
	_cover(Rect2(2330.0, 2265.0, 80.0, 100.0), GROUND, TALL) # kitchen: the fridge
	_cover(Rect2(1240.0, 1000.0, 140.0, 100.0), UPPER, TOP) # study: the desk
	_cover(Rect2(2170.0, 1720.0, 200.0, 160.0), UPPER, TOP) # bedroom: the bed

func _cover(at: Rect2, base: float, height: float) -> void:
	_furniture.append(AABB(Vector3(at.position.x, base, at.position.y), Vector3(at.size.x, height, at.size.y)))

# ---- placing it twice ----

func _stamp(turned: bool, team: StringName, side: String) -> void:
	for box: AABB in _solids:
		_blocker(_place(box, turned))
	for box: AABB in _furniture:
		_blocker(_place(box, turned), "blocker_furniture")
	for i: int in _doorways.size():
		var opening: Marker3D = Marker3D.new()
		var placed: AABB = _place(_doorways[i], turned)
		opening.name = "doorway_%s_%d" % [side, i]
		opening.position = placed.get_center()
		opening.set_meta(&"box", placed)
		opening.set_meta(&"kind", _doorway_kinds[i])
		_root.add_child(opening)

	var rooms: Array[Array] = [
		# id, role, wall lines x0, z0, x1, z1, floor
		[&"garage", ZoneDef.Role.HOME, X0, Z_GARAGE, X1, Z1, GROUND],
		[&"front_hall", ZoneDef.Role.HOME, X1, Z0, X2, Z1, GROUND],
		[&"kitchen", ZoneDef.Role.HOME, X1, Z1, X2, Z2, GROUND],
		[&"back_hall", ZoneDef.Role.HOME, X0, Z1, X1, Z2, GROUND],
		[&"study", ZoneDef.Role.CASH_ROOM, X0, Z0, X1, Z1, UPPER],
		[&"landing_a", ZoneDef.Role.HOME, X1, Z0, X2, Z1, UPPER],
		[&"bedroom", ZoneDef.Role.CASH_ROOM, X1, Z1, X2, Z2, UPPER],
		[&"landing_b", ZoneDef.Role.HOME, X0, Z1, X1, Z2, UPPER],
		[&"jail", ZoneDef.Role.JAIL, X0, Z1, JAIL_X, Z2, BASEMENT],
	]
	for room: Array in rooms:
		_zone(StringName("%s_%s" % [room[0], side]), room[1], team, 1, _place(AABB(
			Vector3(room[2] + HALF, room[6], room[3] + HALF),
			Vector3(room[4] - room[2] - WALL, STOREY, room[5] - room[3] - WALL)), turned), false)
	# The open cellar pit, with the doorway into the jail. Without it the pit would
	# belong to nobody, and nobody could be seized there.
	_zone(StringName("cellar_%s" % side), ZoneDef.Role.HOME, team, 1, _place(AABB(
		Vector3(PIT.position.x, BASEMENT, PIT.position.y - WALL),
		Vector3(PIT.size.x, STOREY, PIT.size.y + WALL)), turned), true)
	# The lower nine treads of the outside stairs. The bots go by way of zones, and
	# these stairs are never the shortest way: as part of the yard no bot ever used
	# them, and with the zone on the platform they only stepped out onto it from the
	# landing. From its middle the way down to the yard is the shorter one.
	_zone(StringName("outside_stairs_%s" % side), ZoneDef.Role.HOME, team, 1, _place(AABB(
		Vector3(OUTSIDE_STAIR.x, GROUND + 30.0, OUTSIDE_STAIR.y),
		Vector3(432.0, STOREY, STAIR_W)), turned), true)
	(_root.get_child(-1) as BlockoutZone).raid_way = true

	for i: int in SPAWNS.size():
		_marker("spawn_%s_%d" % [team, i],
			_place_point(Vector3(SPAWNS[i].x, GROUND + BODY, SPAWNS[i].y), turned))
	for i: int in CASH.size():
		_marker("cash_%s_%d" % [team, i],
			_place_point(Vector3(CASH[i].x, UPPER + BODY, CASH[i].y), turned))
