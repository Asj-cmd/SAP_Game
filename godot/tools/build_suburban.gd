extends "res://tools/build_house.gd"
## PT26-2, new layout PT27-1, final rooms PT28-1: writes the "Suburban (grey)" blockout, game/blockout/suburban.tscn.
##
##   godot --headless --path godot --script res://tools/build_suburban.gd
##   godot --headless --path godot --script res://tools/bake_blockout_headless.gd -- \
##       --scene=res://game/blockout/suburban.tscn --out=res://content/levels/suburban.tres --id=suburban
##
## Shares the house's lot, fence, zones and scene primitives by extending
## build_house.gd, whose own output it never touches. Two differences matter:
## coordinates here are LOT coordinates for House A (PLAN's own numbers), so
## `_place` adds no offset; and the lot's ground has holes, for the basement and the
## cellar pit. House B is the same half turn about the middle of the lot.

const BASEMENT: float = GROUND - STOREY ## -60, the basement floor
## The shell's bottom. A whole number of 30-high layers under every floor, so the
## walkable grid meets each floor at the same phase as the house's.
const BOTTOM: float = -120.0
const CEILING: float = STOREY - SLAB ## 320
const HALF: float = WALL * 0.5

## Wall centre lines. X1 is the middle wall, except upstairs between the study and
## the playroom (X1_UP): the two floors are split differently.
const X0: float = 1045.0
const X1: float = 1655.0
const X1_UP: float = 1815.0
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
const WIDE_DOOR: float = 400.0 ## between the living room and the kitchen
const GARAGE_FRONT: float = 1350.0 ## its middle, and that of the study window over it
const GARAGE_DOOR: float = 480.0
## The cellar pit lies along the back wall: flat at its +x end, then steps up -x.
const PIT: Rect2 = Rect2(1304.0, 2395.0, 816.0, 240.0)
const PIT_FLAT: float = 240.0
## The pit is covered at lawn level from here to its +x end.
const COVER_EDGE: float = 1740.0
## A back-stair tread is a floating box this thick, leaving 330 over the basement stairs.
const TREAD_THICK: float = 60.0
const LOW_RAIL: float = 100.0
## The front stairs' banister (PT29-1): on the steps' open edge, this wide, this high
## over each step, so a hop clears it from the stairs but not from the floor.
const BANISTER: float = 10.0
const BANISTER_HIGH: float = 92.0
## Kept out of the 200 clear in front of the 400-wide opening, at each side: what is
## left (310) is still wider than any door.
const WIDE_TRIM: float = 45.0
## The rails stop this short of the top step's far edge.
const RAIL_STOP: float = 96.0
## Kept free of furniture in front of every door and at each end of every stair.
const STAND_CLEAR: float = 200.0
## Two pieces closer than this but not touching show as a slit.
const SLIVER: float = 25.0
## A dead-end strip of floor narrower than this is a nook.
const NOOK: float = 100.0

## On the lawn between the house and the main gate, centred on it (PT28-2).
const SPAWNS: Array[Vector2] = [
	Vector2(3000.0, 1485.0), Vector2(3000.0, 1735.0), Vector2(3000.0, 1985.0), Vector2(3000.0, 2235.0)]
## What the end scenes are measured from (LevelDef.end_points), with the street in
## front of it. The spawn row stood here, at z 200; at 350 the winners' set, which
## reaches 456 towards the house, stands clear of the cellar pit.
const END_POINT: Vector2 = Vector2(425.0, 350.0)
## Two in the bedroom, then two in the study, as in the house.
const CASH: Array[Vector2] = [
	Vector2(1960.0, 2200.0), Vector2(2280.0, 2140.0), Vector2(1200.0, 1260.0), Vector2(1540.0, 900.0)]

func _initialize() -> void:
	_draw_ground_floor()
	_draw_upstairs()
	_draw_basement()
	_draw_stairs()
	_draw_cover()
	var sound: Array[bool] = [_doorways_clear(), _ways_clear(), _joins_tight(), _openings_lead(), _no_nooks()]
	if sound.has(false):
		quit(1)
		return

	_root = Node3D.new()
	_root.name = "SuburbanBlockout"
	_root.set_meta(&"plain", true)
	_root.set_meta(&"centre_spawns", true)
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

func _door(centre: float, width: float = DOOR) -> Vector4:
	return Vector4(centre, width, 0.0, HEAD)

## Walls along x own the corners, except that the middle wall (X1) runs through,
## so no two walls share a volume.
func _draw_ground_floor() -> void:
	var top: float = GROUND + CEILING
	_wall(true, Z_GARAGE, X0 - HALF, X1 + HALF, GROUND, top, [Vector4(GARAGE_FRONT, GARAGE_DOOR, 0.0, 260.0)])
	_wall(true, Z0, X1 + HALF, X2 + HALF, GROUND, top, [_door(1860.0)])
	_wall(true, Z1, X0 + HALF, X1 - HALF, GROUND, top, [_door(1500.0)])
	_wall(true, Z1, X1 + HALF, X2 - HALF, GROUND, top, [_door(1930.0, WIDE_DOOR)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, GROUND, top, [_door(2280.0)])
	_wall(false, X0, Z_GARAGE + HALF, Z2 - HALF, GROUND, top)
	_wall(false, X1, Z_GARAGE + HALF, Z2 - HALF, GROUND, top, [_door(1150.0), _door(1900.0)])
	# The wall that faces the other family has no opening on either floor;
	# PlainBoxBuilder paints its windows on.
	_wall(false, X2, Z0 + HALF, Z2 - HALF, GROUND, top)
	_doorway(&"front", true, 1860.0, Z0, GROUND, DOOR)
	_doorway(&"outer", true, 2280.0, Z2, GROUND, DOOR)
	_doorway(&"interior", false, 1150.0, X1, GROUND, DOOR)
	_doorway(&"interior", true, 1500.0, Z1, GROUND, DOOR)
	_doorway(&"interior", true, 1930.0, Z1, GROUND, WIDE_DOOR)
	_doorway(&"interior", false, 1900.0, X1, GROUND, DOOR)
	# The garage's flat roof, from its front to the study's outer wall.
	# Flush with the garage's side wall (PLAN has x 1018): past it, whoever jumps from
	# the shed hits their head on the roof's edge.
	_slab(UPPER, Rect2(X0 - HALF, 422.0, 1672.0 - X0 + HALF, Z0 - HALF - 422.0), [])

func _draw_upstairs() -> void:
	var top: float = UPPER + CEILING
	_slab(UPPER, _outline(), [_front_hole(), _back_hole()])
	_wall(true, Z0, X0 - HALF, X2 + HALF, UPPER, top, [Vector4(GARAGE_FRONT, WINDOW, 60.0, 280.0)])
	# In one piece: the two x walls that meet it stand on different lines.
	_wall(true, Z1, X0 + HALF, X2 - HALF, UPPER, top, [_door(1200.0), _door(2270.0)])
	_wall(true, Z2, X0 - HALF, X2 + HALF, UPPER, top)
	_wall(false, X0, Z0 + HALF, Z2 - HALF, UPPER, top)
	_wall(false, X1_UP, Z0 + HALF, Z1 - HALF, UPPER, top, [_door(1150.0)])
	_wall(false, X1, Z1 + HALF, Z2 - HALF, UPPER, top, [_door(1900.0)])
	_wall(false, X2, Z0 + HALF, Z2 - HALF, UPPER, top)
	_slab(ROOF, _outline(), [])
	_doorway(&"interior", false, 1150.0, X1_UP, UPPER, DOOR)
	_doorway(&"interior", true, 1200.0, Z1, UPPER, DOOR)
	_doorway(&"interior", true, 2270.0, Z1, UPPER, DOOR)
	_doorway(&"interior", false, 1900.0, X1, UPPER, DOOR)
	# The only way up here from outside: the garage climb's window.
	_doorways.append(AABB(Vector3(GARAGE_FRONT - WINDOW * 0.5, UPPER + 60.0, Z0 - HALF), Vector3(WINDOW, 220.0, WALL)))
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
	# Cellar steps up -x, solid to the pit's floor. The last is level with the lawn.
	for i: int in FLIGHT_STEPS:
		_column(Rect2(PIT.end.x - PIT_FLAT - RUN * float(i + 1), PIT.position.y, RUN, PIT.size.y),
			BASEMENT, BASEMENT + STEP * float(i + 1))
	_column(Rect2(COVER_EDGE, PIT.position.y, PIT.end.x - COVER_EDGE, PIT.size.y), GROUND - SLAB, GROUND)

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
	# The banister. Its line is one no bot walks (20 mod 40, a body 20 wide each side).
	for i: int in LOW_STEPS:
		var step_top: float = GROUND + STEP * float(i + 1)
		_column(Rect2(low.x + RUN * float(i), long_z - BANISTER, RUN, BANISTER), step_top, step_top + BANISTER_HIGH)
	for i: int in HIGH_STEPS - 1:
		var step_top: float = GROUND + PLATFORM + STEP * float(i + 1)
		_column(Rect2(long_x, long_z + RUN * float(i), BANISTER, RUN), step_top, minf(step_top + BANISTER_HIGH, UPPER))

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
	# The banister, as on the front stairs.
	for i: int in LOW_STEPS:
		var step_top: float = GROUND + STEP * float(i + 1)
		_column(Rect2(BACK_STAIR.end.x - RUN * float(i + 1), foot_z, RUN, BANISTER), step_top, step_top + BANISTER_HIGH)
	for i: int in HIGH_STEPS - 1:
		var step_top: float = GROUND + PLATFORM + STEP * float(i + 1)
		_column(Rect2(near + LONG_W - BANISTER, foot_z - RUN * float(i + 1), BANISTER, RUN),
			step_top, minf(step_top + BANISTER_HIGH, UPPER))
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
	_cover(Rect2(1260.0, 660.0, 180.0, 420.0), GROUND, TOP) # garage: the car
	# Bots walk on lines at 20 mod 40 with a radius of 20, so a face on a multiple of
	# 40 just touches them (the PT27-2 island jam); faces avoid that where they can.
	# A tree in the front garden and one in the back (RoomArt.TREES), to run round.
	_cover(Rect2(502.0, 1682.0, 36.0, 36.0), GROUND, TALL)
	_cover(Rect2(2432.0, 3232.0, 36.0, 36.0), GROUND, TALL)
	# The living room (PT29-1), the finished one: these are the sizes of the pieces
	# tools/rooms/living_room.py draws, so move both together.
	_cover(Rect2(1670.0, 1284.0, 30.0, 231.0), GROUND, 96.0) # the sofa's back
	_cover(Rect2(1700.0, 1284.0, 72.0, 231.0), GROUND, 56.0) # its seat
	_cover(Rect2(1815.0, 1335.0, 90.0, 125.0), GROUND, STEP) # the coffee table: a step, never in the way
	_cover(Rect2(2132.0, 1338.0, 58.0, 177.0), GROUND, TOP) # the chest under the TV, a plant beside it
	_cover(Rect2(2066.0, 1052.0, 124.0, 116.0), GROUND, 78.0) # the armchair
	_cover(Rect2(2132.0, 1168.0, 58.0, 68.0), GROUND, TOP) # the lamp table
	# PT29-2, the other rooms: the pieces tools/rooms/rooms.py draws.
	_cover(Rect2(1060.0, 1110.0, 62.0, 190.0), GROUND, 108.0) # garage: the workbench
	_cover(Rect2(1060.0, 700.0, 52.0, 220.0), GROUND, TALL) # its shelves
	_cover(Rect2(1570.0, 2025.0, 70.0, 70.0), GROUND, TOP) # laundry: washer and dryer
	_cover(Rect2(1570.0, 2095.0, 70.0, 70.0), GROUND, TOP)
	_cover(Rect2(1990.0, 1860.0, 160.0, 80.0), GROUND, TOP) # kitchen: the island
	_cover(Rect2(2330.0, 1545.0, 80.0, 100.0), GROUND, TALL) # the fridge
	_cover(Rect2(2330.0, 1645.0, 80.0, 360.0), GROUND, TOP) # the counter
	_cover(Rect2(1670.0, 2313.0, 390.0, 52.0), GROUND, 54.0) # the breakfast bench
	_cover(Rect2(1770.0, 2163.0, 220.0, 150.0), GROUND, 90.0) # its table and chairs
	_cover(Rect2(1240.0, 1000.0, 140.0, 100.0), UPPER, TOP) # study: the desk
	_cover(Rect2(1275.0, 1100.0, 70.0, 62.0), UPPER, 110.0) # its chair
	_cover(Rect2(1610.0, 695.0, 190.0, 40.0), UPPER, TALL) # bookcases
	_cover(Rect2(1060.0, 760.0, 40.0, 194.0), UPPER, TOP) # low bookcases
	_cover(Rect2(1716.0, 1431.0, 84.0, 84.0), UPPER, 108.0) # the safe
	_cover(Rect2(2200.0, 1752.0, 210.0, 176.0), UPPER, 62.0) # bedroom: the bed
	_cover(Rect2(2362.0, 1928.0, 48.0, 52.0), UPPER, 66.0) # the nightstand
	_cover(Rect2(1670.0, 2313.0, 170.0, 52.0), UPPER, 108.0) # the dresser
	_cover(Rect2(2326.0, 2281.0, 84.0, 84.0), UPPER, 108.0) # the safe
	_cover(Rect2(1830.0, 695.0, 240.0, 40.0), UPPER, TALL) # playroom: the shelf
	_cover(Rect2(1960.0, 902.0, 78.0, 78.0), UPPER, 50.0) # the play table
	_cover(Rect2(1830.0, 1405.0, 110.0, 110.0), UPPER, 60.0) # the bean bag
	_cover(Rect2(1450.0, 2210.0, 190.0, 155.0), UPPER, 62.0) # kids' room: the bed
	_cover(Rect2(1456.0, 1545.0, 184.0, 44.0), UPPER, 90.0) # the toy shelf
	_cover(Rect2(2080.0, 1600.0, 50.0, 180.0), BASEMENT, TALL) # jail: shelves
	_cover(Rect2(1390.0, 1545.0, 80.0, 80.0), BASEMENT, TALL) # the water heater
	_cover(Rect2(1580.0, 1545.0, 190.0, 95.0), BASEMENT, 20.0) # a mattress, stepped over

func _cover(at: Rect2, base: float, height: float) -> void:
	_furniture.append(AABB(Vector3(at.position.x, base, at.position.y), Vector3(at.size.x, height, at.size.y)))

# ---- checks ----

## LevelDef's own rule is about doors. The 400-wide opening has none and is wider than
## any; `_ways_clear` keeps its middle 310 clear for 200, further than this rule asks.
func _doorways_clear() -> bool:
	var all: Array[AABB] = _doorways.duplicate()
	var kinds: Array[StringName] = _doorway_kinds.duplicate()
	for i: int in range(all.size() - 1, -1, -1):
		if maxf(all[i].size.x, all[i].size.z) > DOOR + 1.0:
			_doorways.remove_at(i)
			_doorway_kinds.remove_at(i)
	var clear: bool = super._doorways_clear()
	_doorways = all
	_doorway_kinds = kinds
	return clear

## PLAN: 200 clear in front of every door and at the foot and top of every stair.
## (LevelDef's own rule, checked by `_doorways_clear`, asks 125 and only of doors.)
func _ways_clear() -> bool:
	var tall: float = BODY_HEIGHT
	var foot_z: float = BACK_STAIR.end.y - SHORT_W
	var wall_x: float = BACK_STAIR.position.x + LONG_W
	var clear: Array[AABB] = [
		# The garage front and the basement doorway have no doorway marker.
		AABB(Vector3(GARAGE_FRONT - GARAGE_DOOR * 0.5, GROUND, Z_GARAGE - HALF - STAND_CLEAR), Vector3(GARAGE_DOOR, tall, WALL + STAND_CLEAR * 2.0)),
		AABB(Vector3(wall_x, GROUND, STAIR_DOOR.x), Vector3(STAND_CLEAR, tall, STAIR_DOOR.y - STAIR_DOOR.x)),
		# Foot and top of the front stairs, then the back stairs.
		AABB(Vector3(FRONT_STAIR.position.x - STAND_CLEAR, GROUND, FRONT_STAIR.position.y), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(FRONT_STAIR.end.x - LONG_W, UPPER, FRONT_STAIR.end.y), Vector3(LONG_W, tall, STAND_CLEAR)),
		AABB(Vector3(BACK_STAIR.end.x, GROUND, foot_z), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(BACK_STAIR.position.x, UPPER, BACK_STAIR.position.y - STAND_CLEAR), Vector3(LONG_W, tall, STAND_CLEAR)),
		# Foot of the basement stairs, top of the cellar steps.
		AABB(Vector3(wall_x - STAIR_WALL + RUN * 2.0, BASEMENT, foot_z), Vector3(STAND_CLEAR, tall, SHORT_W)),
		AABB(Vector3(PIT.position.x - STAND_CLEAR, GROUND, PIT.position.y), Vector3(STAND_CLEAR, tall, PIT.size.y)),
	]
	for i: int in _doorways.size():
		if _doorway_kinds[i] != &"window":
			var area: AABB = _doorways[i]
			var thin: int = 0 if area.size.x < area.size.z else 2
			area.position[thin] -= STAND_CLEAR
			area.size[thin] += STAND_CLEAR * 2.0
			if area.size[2 - thin] > DOOR + 1.0:
				area.position[2 - thin] += WIDE_TRIM
				area.size[2 - thin] -= WIDE_TRIM * 2.0
			clear.append(area)
	var clashes: int = 0
	for box: AABB in _furniture:
		if box.size.y <= STEP: # walked over like a stair
			continue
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

## Every opening leads somewhere: 60 out from each side, a body's height is free over
## a floor that belongs to a room or to the yard.
func _openings_lead() -> bool:
	var ways: Array[AABB] = _doorways.duplicate()
	# The two without a marker: the garage front and the basement doorway.
	ways.append(AABB(Vector3(GARAGE_FRONT - GARAGE_DOOR * 0.5, GROUND, Z_GARAGE - HALF), Vector3(GARAGE_DOOR, HEAD, WALL)))
	ways.append(AABB(Vector3(BACK_STAIR.position.x + LONG_W - STAIR_WALL, GROUND, STAIR_DOOR.x),
		Vector3(STAIR_WALL, HEAD, STAIR_DOOR.y - STAIR_DOOR.x)))
	var faults: int = 0
	for way: AABB in ways:
		var thin: int = 0 if way.size.x < way.size.z else 2
		for out: float in [-60.0, 60.0]:
			var at: Vector3 = way.get_center()
			at[thin] = way.position[thin] + out if out < 0.0 else way.end[thin] + out
			# A window's sill is over the floor it leads to.
			at.y = BASEMENT if way.position.y < GROUND else (GROUND if way.position.y < UPPER else UPPER)
			if not _is_floor(at):
				faults += 1
				push_error("openings: %s leads nowhere at %s" % [way, at])
	print("openings: %d, %d sides lead nowhere" % [ways.size(), faults])
	return faults == 0

func _is_floor(at: Vector3) -> bool:
	var body: AABB = AABB(at + Vector3(-1.0, 1.0, -1.0), Vector3(2.0, BODY_HEIGHT, 2.0))
	var under: AABB = AABB(at + Vector3(-1.0, -5.0, -1.0), Vector3(2.0, 5.0, 2.0))
	# The lawn is not one of the house's pieces.
	var held: bool = at.y == GROUND and not PIT.has_point(Vector2(at.x, at.z))
	for box: AABB in _solids + _furniture:
		if box.intersects(body):
			return false
		held = held or (box.encloses(under) and absf(box.end.y - at.y) < 1.0)
	var in_room: bool = _rooms().any(func(room: Array) -> bool: return _inside(room).has_point(at + Vector3.UP))
	var in_house: bool = at.x > X0 - HALF and at.x < X2 + HALF and at.z > Z0 - HALF and at.z < Z2 + HALF
	return held and (in_room or not in_house)

## No dead-end strip of floor in any room: narrower than NOOK, longer than it is
## wide, and shut at one end or both. Each storey is cut into cells on the edges of
## everything standing on it, so no size is missed; runs are measured both ways.
func _no_nooks() -> bool:
	var faults: int = 0
	for base: float in [BASEMENT, GROUND, UPPER]:
		var shut: Array[Rect2] = []
		for box: AABB in _solids + _furniture:
			# A first step is floor; what a head passes under is not in the way.
			if box.end.y > base + STEP + 1.0 and box.position.y < base + BODY_HEIGHT:
				shut.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		if base == UPPER:
			shut.append_array([_front_hole(), _back_hole()])
		for room: Array in _rooms():
			if room[6] != base:
				continue
			var inside: AABB = _inside(room)
			var area: Rect2 = Rect2(inside.position.x, inside.position.z, inside.size.x, inside.size.z)
			for along_x: bool in [false, true]:
				for nook: Rect2 in _nooks(area, shut, along_x):
					faults += 1
					push_error("nook: %s in the %s" % [nook, room[0]])
	print("nooks: %d" % faults)
	return faults == 0

## The nooks in `area` that run along x, or along z.
func _nooks(area: Rect2, shut: Array[Rect2], along_x: bool) -> Array[Rect2]:
	var along: int = 0 if along_x else 1
	var across: int = 1 - along
	var cuts: Array[float] = [area.position[along], area.end[along]]
	for box: Rect2 in shut:
		for edge: float in [box.position[along], box.end[along]]:
			if edge > area.position[along] and edge < area.end[along]:
				cuts.append(edge)
	cuts.sort()
	var found: Array[Rect2] = []
	var open: Array[Rect2] = [] # narrow strips that reach the current cut
	for i: int in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 0.5:
			continue
		var middle: float = (cuts[i] + cuts[i + 1]) * 0.5
		var next: Array[Rect2] = []
		for gap: Vector2 in _gaps(area, shut, along, middle):
			if gap.y - gap.x >= NOOK:
				continue
			var strip: Rect2 = Rect2()
			strip.position[along] = cuts[i]
			strip.position[across] = gap.x
			strip.size[along] = cuts[i + 1] - cuts[i]
			strip.size[across] = gap.y - gap.x
			for before: Rect2 in open:
				if minf(before.end[across], strip.end[across]) - maxf(before.position[across], strip.position[across]) > 1.0:
					strip = strip.merge(before)
			next.append(strip)
		for before: Rect2 in open:
			if not next.any(func(strip: Rect2) -> bool: return strip.encloses(before)):
				found.append(before)
		open = next
	found.append_array(open)
	return found.filter(func(strip: Rect2) -> bool:
		if strip.size[along] <= strip.size[across]:
			return false
		var ends: Array[float] = [strip.position[along] - 1.0, strip.end[along] + 1.0]
		return ends.any(func(end: float) -> bool:
			var at: Vector2 = strip.get_center()
			at[along] = end
			return shut.any(func(box: Rect2) -> bool: return box.has_point(at))))

## The free runs across `area` at `middle`, as (from, to). One that ends on the
## room's edge with no wall there (a doorway) is not shut in, so it is left out.
func _gaps(area: Rect2, shut: Array[Rect2], along: int, middle: float) -> Array[Vector2]:
	var across: int = 1 - along
	var spans: Array[Vector2] = []
	for box: Rect2 in shut:
		if box.position[along] < middle and box.end[along] > middle:
			spans.append(Vector2(box.position[across], box.end[across]))
	spans.sort()
	var gaps: Array[Vector2] = []
	var from: float = -INF
	for span: Vector2 in spans:
		if span.x - from > 1.0 and from >= area.position[across] - 1.0 and span.x <= area.end[across] + 1.0:
			gaps.append(Vector2(from, span.x))
		from = maxf(from, span.y)
	return gaps

# ---- placing it twice ----

## id, role, wall lines x0, z0, x1, z1, floor.
func _rooms() -> Array[Array]:
	return [
		[&"garage", ZoneDef.Role.HOME, X0, Z_GARAGE, X1, Z1, GROUND],
		[&"living_room", ZoneDef.Role.HOME, X1, Z0, X2, Z1, GROUND],
		[&"kitchen", ZoneDef.Role.HOME, X1, Z1, X2, Z2, GROUND],
		[&"laundry", ZoneDef.Role.HOME, X0, Z1, X1, Z2, GROUND],
		[&"study", ZoneDef.Role.CASH_ROOM, X0, Z0, X1_UP, Z1, UPPER],
		[&"playroom", ZoneDef.Role.HOME, X1_UP, Z0, X2, Z1, UPPER],
		[&"bedroom", ZoneDef.Role.CASH_ROOM, X1, Z1, X2, Z2, UPPER],
		[&"kids_room", ZoneDef.Role.HOME, X0, Z1, X1, Z2, UPPER],
		[&"jail", ZoneDef.Role.JAIL, X0, Z1, JAIL_X, Z2, BASEMENT],
	]

## A room between its walls, one storey high.
func _inside(room: Array) -> AABB:
	return AABB(Vector3(room[2] + HALF, room[6], room[3] + HALF),
		Vector3(room[4] - room[2] - WALL, STOREY, room[5] - room[3] - WALL))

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

	for room: Array in _rooms():
		_zone(StringName("%s_%s" % [room[0], side]), room[1], team, 1, _place(_inside(room), turned), false)
	# The open cellar pit, with the doorway into the jail. Without it the pit would
	# belong to nobody, and nobody could be seized there.
	_zone(StringName("cellar_%s" % side), ZoneDef.Role.HOME, team, 1, _place(AABB(
		Vector3(PIT.position.x, BASEMENT, PIT.position.y - WALL),
		Vector3(PIT.size.x, STOREY, PIT.size.y + WALL)), turned), true)

	for i: int in SPAWNS.size():
		_marker("spawn_%s_%d" % [team, i],
			_place_point(Vector3(SPAWNS[i].x, GROUND + BODY, SPAWNS[i].y), turned))
	var end_point: Marker3D = Marker3D.new()
	end_point.name = "endpoint_%s" % team
	end_point.position = _place_point(Vector3(END_POINT.x, GROUND, END_POINT.y), turned)
	end_point.set_meta(&"front", Vector3.BACK if turned else Vector3.FORWARD)
	_root.add_child(end_point)
	for i: int in CASH.size():
		_marker("cash_%s_%d" % [team, i],
			_place_point(Vector3(CASH[i].x, UPPER + BODY, CASH[i].y), turned))
