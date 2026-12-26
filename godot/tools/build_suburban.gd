extends "res://tools/build_house.gd"
## PT26-2, new layout PT27-1: writes the "Suburban (grey)" blockout, game/blockout/suburban.tscn.
##
##   godot --headless --path godot --script res://tools/build_suburban.gd
##   godot --headless --path godot --script res://tools/bake_blockout_headless.gd -- \
##       --scene=res://game/blockout/suburban.tscn --out=res://content/levels/suburban.tres --id=suburban
##
## Shares the house's lot, fence, zones and scene primitives by extending
## build_house.gd, whose own output it never touches. Two differences matter:
## coordinates here are LOT coordinates for House A (PLAN PT27-1's own numbers), so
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
const JAIL_X: float = 2145.0

## Both inner stairs are an L: three steps along x, a corner platform 120 up, then
## eight steps along z. The basement stairs lie under the back stairs' long flight.
const FRONT_STAIR: Rect2 = Rect2(2046.0, 695.0, 364.0, 584.0)
const BACK_STAIR: Rect2 = Rect2(1060.0, 1781.0, 364.0, 584.0)
const SHORT_W: float = 200.0 ## the short flights and the platforms' depth
const LONG_W: float = 220.0 ## the long flights and the platforms' width
const LOW_STEPS: int = 3
const HIGH_STEPS: int = 8
const LOW_RUN: float = RUN * float(LOW_STEPS) ## 144
const HIGH_RUN: float = RUN * float(HIGH_STEPS) ## 384
const PLATFORM: float = STEP * float(LOW_STEPS + 1) ## 120
## Upstairs the hole reaches this far over the corner platform.
const HOLE_FOOT: float = 60.0
## The wall that closes the basement stairs in, under the back stairs' own edge.
const STAIR_WALL: float = 20.0
const STAIR_DOOR: Vector2 = Vector2(1563.0, 1763.0) ## the basement doorway, along z
const PIT: Rect2 = Rect2(1880.0, 2395.0, 240.0, 676.0)
const PIT_FLAT: float = 100.0
## A back-stair tread is a floating box this thick, leaving 330 over the basement stairs.
const TREAD_THICK: float = 60.0
const LOW_RAIL: float = 100.0
## The rails stop this short of the top step's far edge.
const RAIL_STOP: float = 96.0
## Kept free of furniture in front of every door and at each end of every stair.
const STAND_CLEAR: float = 200.0
## Two pieces closer than this but not touching show as a slit.
const SLIVER: float = 25.0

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
	if not _doorways_clear() or not _ways_clear() or not _joins_tight():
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
	_wall(true, Z0, X1 + HALF, X2 + HALF, GROUND, top, [_door(1910.0)])
	_wall(true, Z1, X0 + HALF, X1 - HALF, GROUND, top, [_door(1480.0)])
	_wall(true, Z1, X1 + HALF, X2 - HALF, GROUND, top, [_door(1950.0)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, GROUND, top, [_door(1565.0)])
	_wall(false, X0, Z_GARAGE + HALF, Z2 - HALF, GROUND, top)
	_wall(false, X1, Z_GARAGE + HALF, Z2 - HALF, GROUND, top, [_door(1150.0), _door(1900.0)])
	_wall(false, X2, Z0 + HALF, Z2 - HALF, GROUND, top, [_door(1900.0)])
	_doorway(&"front", true, 1910.0, Z0, GROUND, DOOR)
	_doorway(&"outer", true, 1565.0, Z2, GROUND, DOOR)
	_doorway(&"outer", false, 1900.0, X2, GROUND, DOOR)
	_doorway(&"interior", false, 1150.0, X1, GROUND, DOOR)
	_doorway(&"interior", true, 1480.0, Z1, GROUND, DOOR)
	_doorway(&"interior", true, 1950.0, Z1, GROUND, DOOR)
	_doorway(&"interior", false, 1900.0, X1, GROUND, DOOR)
	# The garage's flat roof, from its front to the study's outer wall.
	_slab(UPPER, Rect2(X0 - HALF, Z_GARAGE - HALF - 3.0, X1 - X0 + WALL, Z0 - Z_GARAGE + 3.0), [])

func _draw_upstairs() -> void:
	var top: float = UPPER + CEILING
	_slab(UPPER, _outline(), [_front_hole(), _back_hole()])
	_wall(true, Z0, X0 - HALF, X2 + HALF, UPPER, top, [Vector4(1390.0, WINDOW, 60.0, 280.0)])
	_wall(true, Z1, X0 + HALF, X1 - HALF, UPPER, top, [_door(1200.0)])
	_wall(true, Z1, X1 + HALF, X2 - HALF, UPPER, top, [_door(2270.0)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, UPPER, top)
	_wall(false, X0, Z0 + HALF, Z2 - HALF, UPPER, top)
	_wall(false, X1, Z0 + HALF, Z2 - HALF, UPPER, top, [_door(1150.0), _door(1900.0)])
	_wall(false, X2, Z0 + HALF, Z2 - HALF, UPPER, top)
	_slab(ROOF, _outline(), [])
	_doorway(&"interior", false, 1150.0, X1, UPPER, DOOR)
	_doorway(&"interior", true, 1200.0, Z1, UPPER, DOOR)
	_doorway(&"interior", true, 2270.0, Z1, UPPER, DOOR)
	_doorway(&"interior", false, 1900.0, X1, UPPER, DOOR)
	# The only way up here from outside: the garage climb's window.
	_doorways.append(AABB(Vector3(1390.0 - WINDOW * 0.5, UPPER + 60.0, Z0 - HALF), Vector3(WINDOW, 220.0, WALL)))
	_doorway_kinds.append(&"window")

	# Low rails tight to the stair holes: the open flank, short of the top, and the
	# low end.
	var front: Rect2 = _front_hole()
	_rail(Rect2(front.position.x - RAIL_THICK, front.position.y - RAIL_THICK,
		RAIL_THICK, front.size.y + RAIL_THICK - RAIL_STOP))
	_rail(Rect2(front.position.x, front.position.y - RAIL_THICK, front.size.x, RAIL_THICK))
	var back: Rect2 = _back_hole()
	_rail(Rect2(back.end.x, back.position.y + RAIL_STOP, RAIL_THICK, back.size.y + RAIL_THICK - RAIL_STOP))
	_rail(Rect2(back.position.x, back.end.y, back.size.x, RAIL_THICK))

func _outline() -> Rect2:
	return Rect2(X0 - HALF, Z0 - HALF, X2 - X0 + WALL, Z2 - Z0 + WALL)

## The holes upstairs: the long flight's footprint and HOLE_FOOT of the platform.
func _front_hole() -> Rect2:
	return Rect2(FRONT_STAIR.end.x - LONG_W, FRONT_STAIR.position.y + SHORT_W - HOLE_FOOT,
		LONG_W, HIGH_RUN + HOLE_FOOT)

func _back_hole() -> Rect2:
	return Rect2(BACK_STAIR.position, Vector2(LONG_W, HIGH_RUN + HOLE_FOOT))

func _rail(at: Rect2) -> void:
	_solid(AABB(Vector3(at.position.x, UPPER, at.position.y), Vector3(at.size.x, LOW_RAIL, at.size.y)))

func _draw_basement() -> void:
	var out: Rect2 = _basement_outside()
	var ceiling: float = GROUND - SLAB
	_slab(BASEMENT, out, [], BASEMENT - BOTTOM)
	_slab(BASEMENT, PIT, [], BASEMENT - BOTTOM)
	_wall(true, Z1, out.position.x, out.end.x, BASEMENT, ceiling)
	_wall(true, Z2, out.position.x, out.end.x, BASEMENT, ceiling, [_door(2000.0)])
	_wall(false, X0, Z1 + HALF, Z2 - HALF, BASEMENT, ceiling)
	_wall(false, JAIL_X, Z1 + HALF, Z2 - HALF, BASEMENT, ceiling)
	_doorway(&"outer", true, 2000.0, Z2, BASEMENT, DOOR)
	# The ground floor over it, open over the basement stairs' flight only.
	_slab(GROUND, out, [Rect2(BACK_STAIR.position, Vector2(LONG_W - STAIR_WALL, HIGH_RUN))])

func _draw_stairs() -> void:
	_draw_front_stairs()
	_draw_back_stairs()
	_draw_basement_stairs()
	# Cellar steps, solid to the pit's floor.
	for i: int in FLIGHT_STEPS:
		_column(Rect2(PIT.position.x, PIT.position.y + PIT_FLAT + RUN * float(i), PIT.size.x, RUN),
			BASEMENT, BASEMENT + STEP * float(i + 1))

## A box standing on `base` up to `top`.
func _column(at: Rect2, base: float, top: float) -> void:
	_solid(AABB(Vector3(at.position.x, base, at.position.y), Vector3(at.size.x, top - base, at.size.y)))

## Solid to the floor; behind the long flight a closed box up to the ceiling.
func _draw_front_stairs() -> void:
	var low: Vector2 = FRONT_STAIR.position
	var long_x: float = low.x + LOW_RUN
	var long_z: float = low.y + SHORT_W
	for i: int in LOW_STEPS:
		_column(Rect2(low.x + RUN * float(i), low.y, RUN, SHORT_W), GROUND, GROUND + STEP * float(i + 1))
	_column(Rect2(long_x, low.y, LONG_W, SHORT_W), GROUND, GROUND + PLATFORM)
	for i: int in HIGH_STEPS:
		_column(Rect2(long_x, long_z + RUN * float(i), LONG_W, RUN), GROUND,
			GROUND + PLATFORM + STEP * float(i + 1))
	_column(Rect2(long_x, FRONT_STAIR.end.y, LONG_W, Z1 - HALF - FRONT_STAIR.end.y), GROUND, GROUND + CEILING)

## The front stairs turned half round, but the long flight is floating treads over
## the basement stairs. Its first steps and platform are solid: a slot under them
## would show from below.
func _draw_back_stairs() -> void:
	var near: float = BACK_STAIR.position.x
	var foot_z: float = BACK_STAIR.end.y - SHORT_W
	var wall_x: float = near + LONG_W - STAIR_WALL
	for i: int in LOW_STEPS:
		_column(Rect2(BACK_STAIR.end.x - RUN * float(i + 1), foot_z, RUN, SHORT_W),
			GROUND, GROUND + STEP * float(i + 1))
	_column(Rect2(near, foot_z, LONG_W, SHORT_W), GROUND, GROUND + PLATFORM)
	for i: int in HIGH_STEPS:
		var z: float = foot_z - RUN * float(i + 1)
		var top: float = GROUND + PLATFORM + STEP * float(i + 1)
		_column(Rect2(near, z, LONG_W, RUN), top - TREAD_THICK, top)
		# The side wall stops at each tread's underside: any higher and it is a
		# second, hidden flight beside them.
		_column(Rect2(wall_x, z, STAIR_WALL, RUN), GROUND, top - TREAD_THICK)
	# The rest of the side wall goes to the ceiling, with the basement doorway in it.
	_column(Rect2(wall_x, Z1 + HALF, STAIR_WALL, STAIR_DOOR.x - Z1 - HALF), GROUND, GROUND + CEILING)
	_column(Rect2(wall_x, STAIR_DOOR.x, STAIR_WALL, STAIR_DOOR.y - STAIR_DOOR.x), GROUND + HEAD, GROUND + CEILING)
	_column(Rect2(wall_x, STAIR_DOOR.y, STAIR_WALL, BACK_STAIR.position.y - STAIR_DOOR.y), GROUND, GROUND + CEILING)

## Down +z from the flat floor behind the basement doorway, a corner platform, and
## two steps +x into the jail. A wall floor to ceiling hides them from the jail.
func _draw_basement_stairs() -> void:
	var near: float = BACK_STAIR.position.x
	var wide: float = LONG_W - STAIR_WALL
	var foot_z: float = BACK_STAIR.end.y - SHORT_W
	var corner: float = GROUND - STEP * float(HIGH_STEPS + 1)
	_column(Rect2(near, Z1 + HALF, wide, BACK_STAIR.position.y - Z1 - HALF), BASEMENT, GROUND - SLAB)
	for i: int in HIGH_STEPS:
		_column(Rect2(near, BACK_STAIR.position.y + RUN * float(i), wide, RUN), BASEMENT, GROUND - STEP * float(i + 1))
	_column(Rect2(near, foot_z, wide, SHORT_W), BASEMENT, corner)
	for i: int in 2:
		_column(Rect2(near + wide + RUN * float(i), foot_z, RUN, SHORT_W), BASEMENT, corner - STEP * float(i + 1))
	_column(Rect2(near + wide, Z1 + HALF, STAIR_WALL, foot_z - Z1 - HALF), BASEMENT, GROUND - SLAB)

## Cover: 120 you can get onto, 230 stops you. Plus the garage climb's bin and shed.
func _draw_cover() -> void:
	_cover(Rect2(892.0, 320.0, 120.0, 120.0), GROUND, TOP) # bin
	_cover(Rect2(867.0, 450.0, 150.0, 240.0), GROUND, 240.0) # shed
	_cover(Rect2(1300.0, 655.0, 180.0, 420.0), GROUND, TOP) # garage: the car
	_cover(Rect2(1750.0, 1290.0, 80.0, 200.0), GROUND, TOP) # living room: the sofa
	_cover(Rect2(1640.0, 1610.0, 80.0, 80.0), GROUND, TOP) # laundry: two washers
	_cover(Rect2(1640.0, 1690.0, 80.0, 80.0), GROUND, TOP)
	# kitchen: the island. Routes between the two doors run along z 1820 and 1980; at
	# 120 deep a body on them just touched it, and carriers jammed on its corners.
	_cover(Rect2(1980.0, 1860.0, 200.0, 80.0), GROUND, TOP)
	_cover(Rect2(2330.0, 2265.0, 80.0, 100.0), GROUND, TALL) # kitchen: the fridge
	_cover(Rect2(1240.0, 1000.0, 140.0, 100.0), UPPER, TOP) # study: the desk
	_cover(Rect2(2170.0, 1760.0, 200.0, 160.0), UPPER, TOP) # bedroom: the bed
	_cover(Rect2(1800.0, 695.0, 240.0, 40.0), UPPER, TALL) # playroom: the shelf
	_cover(Rect2(1520.0, 2205.0, 200.0, 160.0), UPPER, TOP) # kids' room: the bed

func _cover(at: Rect2, base: float, height: float) -> void:
	_furniture.append(AABB(Vector3(at.position.x, base, at.position.y), Vector3(at.size.x, height, at.size.y)))

# ---- checks ----

## PLAN: 200 clear in front of every door and at the foot and top of every stair.
## (LevelDef's own rule, checked by `_doorways_clear`, asks 125 and only of doors.)
func _ways_clear() -> bool:
	var tall: float = BODY_HEIGHT
	var foot_z: float = BACK_STAIR.end.y - SHORT_W
	var wall_x: float = BACK_STAIR.position.x + LONG_W
	var clear: Array[AABB] = [
		# The garage front and the basement doorway have no doorway marker.
		AABB(Vector3(1150.0, GROUND, Z_GARAGE - HALF - STAND_CLEAR), Vector3(480.0, tall, WALL + STAND_CLEAR * 2.0)),
		AABB(Vector3(wall_x, GROUND, STAIR_DOOR.x), Vector3(STAND_CLEAR, tall, STAIR_DOOR.y - STAIR_DOOR.x)),
		# Foot and top of the front stairs, then the back stairs.
		AABB(Vector3(FRONT_STAIR.position.x - STAND_CLEAR, GROUND, FRONT_STAIR.position.y), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(FRONT_STAIR.end.x - LONG_W, UPPER, FRONT_STAIR.end.y), Vector3(LONG_W, tall, STAND_CLEAR)),
		AABB(Vector3(BACK_STAIR.end.x, GROUND, foot_z), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(BACK_STAIR.position.x, UPPER, BACK_STAIR.position.y - STAND_CLEAR), Vector3(LONG_W, tall, STAND_CLEAR)),
		# Foot of the basement stairs, top of the cellar steps.
		AABB(Vector3(wall_x - STAIR_WALL + RUN * 2.0, BASEMENT, foot_z), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(PIT.position.x, GROUND, PIT.end.y), Vector3(PIT.size.x, tall, STAND_CLEAR)),
	]
	for i: int in _doorways.size():
		if _doorway_kinds[i] != &"window":
			var area: AABB = _doorways[i]
			var thin: int = 0 if area.size.x < area.size.z else 2
			area.position[thin] -= STAND_CLEAR
			area.size[thin] += STAND_CLEAR * 2.0
			clear.append(area)
	var clashes: int = 0
	for box: AABB in _furniture:
		for area: AABB in clear:
			if _shared(box, area):
				clashes += 1
				push_error("clear: %s stands in %s" % [box, area])
	print("ways: %d areas kept %d clear, %d pieces in one" % [clear.size(), int(STAND_CLEAR), clashes])
	return clashes == 0

## No two pieces of the building share a volume, and none stop just short of each
## other: a slit narrower than SLIVER, with nothing in it, fails the build.
func _joins_tight() -> bool:
	var faults: int = 0
	for i: int in _solids.size():
		for j: int in range(i + 1, _solids.size()):
			var a: AABB = _solids[i]
			var b: AABB = _solids[j]
			if _shared(a, b):
				faults += 1
				push_error("joins: %s and %s overlap" % [a, b])
				continue
			var slit: AABB = _slit(a, b)
			if slit.size == Vector3.ZERO:
				continue
			var filled: bool = false
			for box: AABB in _solids:
				if box.grow(0.5).encloses(slit):
					filled = true
					break
			if not filled:
				faults += 1
				push_error("joins: slit %s between %s and %s" % [slit, a, b])
	print("joins: %d pieces, %d overlaps or slits" % [_solids.size(), faults])
	return faults == 0

## True when the two share more than 1 along every axis.
func _shared(a: AABB, b: AABB) -> bool:
	for axis: int in 3:
		if minf(a.end[axis], b.end[axis]) - maxf(a.position[axis], b.position[axis]) <= 1.0:
			return false
	return true

## The narrow space between two boxes that face each other, or an empty box.
func _slit(a: AABB, b: AABB) -> AABB:
	var narrow: bool = false
	var space: AABB = AABB()
	for axis: int in 3:
		var from: float = maxf(a.position[axis], b.position[axis])
		var to: float = minf(a.end[axis], b.end[axis])
		if to - from > 1.0:
			space.position[axis] = from
			space.size[axis] = to - from
		elif not narrow and from - to > 0.01 and from - to < SLIVER:
			narrow = true
			space.position[axis] = to
			space.size[axis] = from - to
		else:
			return AABB()
	return space if narrow else AABB()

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
		[&"living_room", ZoneDef.Role.HOME, X1, Z0, X2, Z1, GROUND],
		[&"kitchen", ZoneDef.Role.HOME, X1, Z1, X2, Z2, GROUND],
		[&"laundry", ZoneDef.Role.HOME, X0, Z1, X1, Z2, GROUND],
		[&"study", ZoneDef.Role.CASH_ROOM, X0, Z0, X1, Z1, UPPER],
		[&"playroom", ZoneDef.Role.HOME, X1, Z0, X2, Z1, UPPER],
		[&"bedroom", ZoneDef.Role.CASH_ROOM, X1, Z1, X2, Z2, UPPER],
		[&"kids_room", ZoneDef.Role.HOME, X0, Z1, X1, Z2, UPPER],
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

	for i: int in SPAWNS.size():
		_marker("spawn_%s_%d" % [team, i],
			_place_point(Vector3(SPAWNS[i].x, GROUND + BODY, SPAWNS[i].y), turned))
	for i: int in CASH.size():
		_marker("cash_%s_%d" % [team, i],
			_place_point(Vector3(CASH[i].x, UPPER + BODY, CASH[i].y), turned))
