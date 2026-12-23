extends SceneTree
## Builds the house and the lot from HOUSE_LAYOUT.md.
##
##   godot --headless --path godot --script res://tools/build_house.gd
##
## THE SPEC IS THE SOURCE. Every dimension, opening and coordinate below is
## quoted from HOUSE_LAYOUT.md - §2 dimensions, §3 stacking, §4-6 the floors,
## §7 the opening schedule, §9 the lot. Where a number here disagrees with that
## document the document wins and this file is wrong.
##
## PHASE 1 ONLY: two floors, four quadrants, six rooms (Front Hall, Kitchen,
## Back Hall, Jail / Landing A, Master Bedroom, Landing B, Study - eight room
## instances across two floors), two straight staircases each hugging an
## exterior wall in the corner of the room it serves. No basement - §0 is
## explicit that Phase 1 reserves no space for Phase 2, so nothing below tries
## to.
##
## The house is drawn ONCE in house-local coordinates and stamped twice, the
## second copy rotated 180 degrees about the middle of the lot (§9). Two
## hand-written copies would drift, and a difference between the two houses is a
## balance bug nobody can see.

# ---- §2 dimensions ----
const STEP: float = 30.0
const RUN: float = 48.0 ## 30 rise / 48 run = 32 degrees, a real stair angle -
                        ## see HOUSE_LAYOUT.md §2 "48 run, not 64". Stays 8
                        ## units clear of the fill's 40-unit sampling cell
                        ## (WORLD_AUTHORING §11) so a column centre cannot miss
                        ## a tread.
## §2. A storey is a whole number of steps, and generous rather than economical.
##
## 360 is TWELVE steps of 30, which is the first constraint: the walkable fill
## quantises height at layer_height (= STEP), so a tread is only found when a
## layer centre falls inside it, and a storey that is not a whole number of
## steps silently drops treads nobody can climb (WORLD_AUTHORING §12).
##
## It was 300 - ten steps, 260 of clear height - and that was too MEAN for the
## room it sits in, not too tall. A 1000-unit room with a 260 ceiling is 3.85
## wide for every 1 tall, where a real domestic room is about 1.67; the house
## read as a wide flat box. At 360 the clear height is 320 and the ratio is
## 3.12, which is still generously wide but no longer a corridor with a lid.
##
## It also buys the headroom the verbs need. A standing body is 180 tall, so
## 260 of clear height left 80 above the head - not enough to jump ONTO
## anything, because landing on a vault-height (120) ledge needs the head to
## reach 300. 320 of clear height gives 140 of headroom and makes every
## waist-high surface in the house something a player can get on top of.
##
## The flight still fits the room, which is the second constraint: twelve
## treads at 48 is 576, plus a 120 landing, is 696 of a 1000 room - leaving 304
## of floor to walk onto. Eleven steps in a 755 room was what made the earlier
## house "difficult to get onto the stairs".
const STOREY: float = 360.0 ## 12 steps exactly
const QUAD: float = 1000.0 ## §2: room is 1000 square, holds a corner stair
const WALL: float = 30.0
const DOOR: float = 240.0
const SLAB: float = 40.0
const HEAD: float = 240.0 ## §7 drafting note: doorway head +240
const BODY: float = 20.0 ## TuningDef.actor_radius
const BODY_HEIGHT: float = 180.0 ## how tall the thing walking it LOOKS

## Window openings. Sills from §7.
const WINDOW: float = 240.0 ## passable ground-window climb, and escape windows
const SILL_UPPER: float = 80.0 ## escape window sill
const SILL_GROUND: float = 90.0 ## ground window sill

# ---- §3 heights ----
const GROUND: float = 300.0 ## garden / terrain surface sits here
## DERIVED, not restated. These were hardcoded at 600 and 900 while STOREY said
## 300, which is three numbers that have to agree by hand - exactly the shape of
## drift that let carry_speed_scale sit wrong for months. Change STOREY and the
## floors follow.
const UPPER: float = GROUND + STOREY
const ROOF: float = UPPER + STOREY

# ---- §3 house-local grid ----
#
#    Z=2090 +--------------+--------------+
#           |      NW      |      NE      |
#           |   30-1030    | 1060-2060    |
#    Z=1060 +--------------+--------------+
#    Z=1030 |      SW      |      SE      |
#           |   30-1030    | 1060-2060    |
#    Z=  30 +--------------+--------------+
#         X=30           1030 1060      2060
const LOW: float = WALL ## 30 - inner face of the outer wall
const MID_LOW: float = LOW + QUAD ## 1030 - near face of the internal wall
const MID_HIGH: float = MID_LOW + WALL ## 1060 - far face
const HIGH: float = MID_HIGH + QUAD ## 2060
const HOUSE: float = HIGH + WALL ## 2090 square (§2)

## Centre of an internal wall, for _wall_x / _wall_z which take a centreline.
const SPLIT: float = MID_LOW + WALL * 0.5 ## 1045

## Quadrant centres, for openings that sit in the middle of a room's face.
const NEAR_MID: float = LOW + QUAD * 0.5 ## 530
const FAR_MID: float = MID_HIGH + QUAD * 0.5 ## 1560

# ---- §2 straight stairs, hugging an exterior wall ----
#
# One flight per storey, no switchback and no mid-landing, run shortened from
# 64 to 48 so the flight reads as a stair rather than a ramp - 25 degrees was
# too shallow. 30 rise over 48 run is 32 degrees, still comfortably above the
# fill's 40-unit sampling cell (8 units of slack; below ~40 a column centre can
# miss a tread's centre entirely and the fill silently drops a stance, the same
# class of bug the lot-alignment guard exists to catch elsewhere in this file).
#
# Twelve treads at 48 is 576 plus a 120 landing, which is 696 of the 1000-unit
# room the flight stands in - it fits with 304 of floor to spare, and that
# margin is the point. An eleven-tread flight in a 755 room was what made
# "getting onto the stairs is difficult" a real complaint.
## Steps in one flight, derived from the storey rather than counted by hand.
## STOREY is a whole number of STEPs by construction (see above), so this is
## exact - and a flight that did not match its storey would either stop short of
## the floor or punch through it.
const FLIGHT_STEPS: int = int(STOREY / STEP)
const FLIGHT_RUN: float = RUN * float(FLIGHT_STEPS) ## full climb in one run
const FLIGHT_W: float = 280.0

## Flat clearance before the first riser, so the flight does not start flush
## against the doorway you just walked through. Purely a gap in front of the
## bottom step; the stair's own footprint (and therefore the floor cut above
## it) still starts at the base coordinate below.
const STAIR_LANDING: float = 120.0

## §7 G3: main stair, Front Hall (SE), against the EAST wall, running NORTH.
## Base at Z 60, beside the front door, so you enter and turn right to climb.
## The first riser sits STAIR_LANDING past the base; the schedule's Z 60-700
## footprint shrinks accordingly (see _stairs).
const STAIR_A_X: float = 1780.0
const STAIR_A_Z: float = 60.0
## §7 G7: second stair, Back Hall (NW), against the WEST wall, running SOUTH.
## Base at Z 2030, beside the back door, so you enter and turn left to climb.
## The flight climbs from its base (high Z) toward low Z, the mirror direction
## of stair A, so _straight_flight takes an explicit direction rather than
## assuming +z.
const STAIR_B_X: float = 30.0
const STAIR_B_Z: float = 2030.0

# ---- §9 the lot ----
## §9 gives 5380 x 3690 with 350 margins and a 500 corridor. Neither dimension
## is a whole number of 40-unit sampling cells (5380/40 = 134.5, 3690/40 =
## 92.25), and a lot that isn't costs the same bug it cost before: a 180-degree
## turn samples the fill grid at a different phase, so identical geometry
## produces a different surface for the two teams (WORLD_AUTHORING §11).
## Rounded UP to the next whole cell - 5400 x 3720 - keeping House A's origin
## exactly at the spec's (350, 350) and deriving House B's from the rounded
## lot so point symmetry stays exact. The corridor grows from 500 to 520 and
## the far margins land at exactly 350, matching House A's - the "keep the
## buildings close" intent survives a 4% corridor change untouched.
##
## P3-8 (the user's rules): the gap between the houses, wall to wall, went from
## 520 to 2400 - 4.4 s at walking speed (540 a second) - so the lot is 1880
## wider. Depth, margins and both houses' insides are unchanged.
const LOT_W: float = 7280.0 # 182 cells
const LOT_D: float = 3720.0 # 93 cells
const HOUSE_A_X: float = 350.0
const HOUSE_A_Z: float = 350.0
const HOUSE_B_X: float = LOT_W - HOUSE_A_X - HOUSE ## 4840
const HOUSE_B_Z: float = LOT_D - HOUSE_A_Z - HOUSE ## 1280
const LOT_H: float = ROOF + SLAB
## PT20-4: the lot reaches this much further out on each garden side (House A's
## west, House B's east), for the patio under the study window and open lawn
## beyond it. Added at BOTH ends, so the lot's middle - the point the houses are
## turned about - and every coordinate inside the old lot stay as they were;
## the lot runs from -GARDEN_EXTRA to LOT_W + GARDEN_EXTRA. A whole number of
## cells, so the fill keeps its phase (WORLD_AUTHORING §11).
const GARDEN_EXTRA: float = 320.0

# ---- P3-8 the boundary fence: the territory line ----
## The fence stands on the lot's x midline, the full depth of the lot. Each
## family owns everything on its side of it (no neutral ground). Tall-blocker
## height, so it looks and is unclimbable (WORLD_AUTHORING §12).
const FENCE_THICK: float = 30.0
const FENCE_HEIGHT: float = 230.0
## One main gate in the middle, and two small crossings near the ends. The
## houses sit a half turn apart, so one off-centre crossing could not be
## symmetric: each crossing is the "back" one for one family (its twin is the
## other family's).
const GATE: float = 400.0
const CROSSING: float = 160.0
const CROSSING_IN: float = 300.0 ## crossing centre from each end of the fence

# ---- P3-8 the outside back staircase ----
## One straight flight against the house's north (back) face, climbing west to
## a platform in front of a door into Landing B (never the master bedroom).
## The door sits over the back door G5 at NEAR_MID; the platform is a slab, so
## the back door opens underneath it with 320 of headroom.
const BACK_DOOR_X: float = NEAR_MID ## 530: the upper door's centre, over G5
const PLATFORM_X0: float = 380.0
const PLATFORM_X1: float = 680.0 ## the flight's top step starts here
const BACK_STAIR_DEPTH: float = FLIGHT_W ## out from the wall, like the indoor flight's width

## The walkable fill samples at cell centres, so the 180-degree turn maps a
## sampled point to another sampled point only when the lot is a whole number
## of cells across. See WORLD_AUTHORING §11.
const CELL: float = 40.0

## §9: team spawns sit in the team's OWN yard. PT4-2: the whole family starts
## in one row on the front lawn (south, low z, the 350-deep front strip), in
## slot order, 250 apart, so the round-start lineup shows them together. The
## row ends 390 short of the front door's jamb (x ~1440), so no body starts in
## the doorway. House-local, so `_place` mirrors them onto B's own front lawn.
## One per seat at the largest team size, 4v4 (D8): slot N spawns on marker N.
const SPAWN_LOCAL: Array[Vector2] = [
	Vector2(300.0, -150.0),
	Vector2(550.0, -150.0),
	Vector2(800.0, -150.0),
	Vector2(1050.0, -150.0),
]

var _solids: Array[AABB] = []
## P3-3 furniture: house-local collision boxes (stamped as
## `blocker_furniture_*`, so the shell knows not to draw them as walls) and the
## pieces drawn on them (stamped as `prop_*` markers). Both come from
## `_furnish`, so a drawn piece and its collision are one entry, never two.
var _furniture: Array[AABB] = []
var _props: Array[Dictionary] = []
## PT19-3: every walk-through opening (house-local, the gap x the wall's
## thickness, floor to HEAD) and its kind (LevelDef.doorways): stamped as
## `doorway_*` markers, and the clear zone nothing may stand in.
var _doorways: Array[AABB] = []
var _doorway_kinds: Array[StringName] = []
## While true, _solid writes lot-space blockers directly instead of house-local
## geometry awaiting the stamp.
var _terrain_slab: bool = false
var _root: Node3D = null
var _count: int = 0

func _initialize() -> void:
	if not is_equal_approx(fmod(LOT_W, CELL), 0.0) \
		or not is_equal_approx(fmod(LOT_D, CELL), 0.0) \
		or not is_equal_approx(fmod(GARDEN_EXTRA, CELL), 0.0):
		printerr("lot %d x %d is not a whole number of %d-unit cells: the turned "
			% [int(LOT_W), int(LOT_D), int(CELL)]
			+ "house will be sampled at a different phase and will not match")
		quit(1)
		return

	_draw_house()
	if not _doorways_clear():
		quit(1)
		return

	_root = Node3D.new()
	_root.name = "HouseBlockout"
	_box("shell", Vector3(LOT_W, LOT_H, LOT_D) * 0.5,
		Vector3(LOT_W + GARDEN_EXTRA * 2.0, LOT_H, LOT_D))
	_terrain()

	_stamp(false, &"team_a", "a")
	_stamp(true, &"team_b", "b")
	_outdoors()

	var scene: PackedScene = PackedScene.new()
	_own(_root)
	scene.pack(_root)
	var path: String = "res://game/blockout/house.tscn"
	var wrote: int = ResourceSaver.save(scene, path)
	print("%s: %s" % [path, "written" if wrote == OK else "FAILED (%d)" % wrote])
	print("lot %d x %d x %d, %d blockers, 4 rooms x 2 floors per house" % [
		int(LOT_W + GARDEN_EXTRA * 2.0), int(LOT_D), int(LOT_H), _count])
	quit(0)

# ---- the ground the lot sits on ----

## Garden at y=300, flat everywhere. Phase 1 has no basement, so unlike the
## retired three-storey plan this is a plain slab with no holes at all. PT20-4:
## one box straight to _solid (it now starts at a negative x, which _slab_at's
## run sentinel cannot carry).
func _terrain() -> void:
	_terrain_slab = true
	_solid(AABB(Vector3(-GARDEN_EXTRA, 0.0, 0.0), Vector3(LOT_W + GARDEN_EXTRA * 2.0, GROUND, LOT_D)))
	_terrain_slab = false

## A house-local footprint in lot coordinates, ignoring height.
func _flat(local: Rect2, turned: bool) -> Rect2:
	var box: AABB = _place(AABB(
		Vector3(local.position.x, 0.0, local.position.y),
		Vector3(local.size.x, 1.0, local.size.y)), turned)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)

# ---- one house, in local coordinates ----

func _draw_house() -> void:
	_ground()
	_upper()
	_stairs()
	_back_stair()
	_furnish()
	_yard()
	_patio()

## PT19-3: an opening a body walks through, `width` across centred on `centre`
## along a wall whose middle line is at `wall_at`; `along_x` when the wall runs
## along x (a z-wall). Recorded for LevelDef.doorways; the wall itself is cut by
## the `_wall_*` call beside it, as before.
func _doorway(kind: StringName, along_x: bool, centre: float, wall_at: float, base: float,
		width: float) -> void:
	if along_x:
		_doorways.append(AABB(Vector3(centre - width * 0.5, base, wall_at - WALL * 0.5),
			Vector3(width, HEAD, WALL)))
	else:
		_doorways.append(AABB(Vector3(wall_at - WALL * 0.5, base, centre - width * 0.5),
			Vector3(WALL, HEAD, width)))
	_doorway_kinds.append(kind)

## PT19-3: no blocker and no drawn piece stands in any opening's clear zone
## (LevelDef.doorway_zone, DOORWAY_CLEAR each side). Every clash is printed with
## the piece and the opening; false fails the build before anything is written.
func _doorways_clear() -> bool:
	var zones: Array[AABB] = []
	for opening: AABB in _doorways:
		zones.append(LevelDef.doorway_zone(opening))
	var clashes: int = 0
	for box: AABB in _furniture:
		var hit: int = LevelDef.doorway_clash(&"blocker", box, zones)
		if hit >= 0:
			clashes += 1
			push_error("doorway: blocker %s stands in the clear zone of %s %s" % [box,
				_doorway_kinds[hit], _doorways[hit]])
	for prop: Dictionary in _props:
		var model: StringName = prop["model"]
		var hit_prop: int = LevelDef.doorway_clash(model, prop["box"], zones)
		if hit_prop >= 0:
			clashes += 1
			push_error("doorway: %s %s stands in the clear zone of %s %s" % [model, prop["box"],
				_doorway_kinds[hit_prop], _doorways[hit_prop]])
	print("doorways: %d openings, %d pieces in a clear zone" % [_doorways.size(), clashes])
	# PT20-1: nor in the wall strips a window's open leaves rest against
	# (LevelDef.doorway_rest_zones; `owner` is each strip's opening).
	# PT21-4: a window's panels lie on its INSIDE face only (PT21-3), so only
	# that face's strips (every window is in an outer wall: inside is toward the
	# house's middle); the balcony's railings stand against the outside face.
	var rests: Array[AABB] = []
	var owner: Array[int] = []
	for i: int in _doorways.size():
		var inside: float = 0.0
		if _doorway_kinds[i] == &"window":
			var across: int = 0 if _doorways[i].size.x < _doorways[i].size.z else 2
			inside = 1.0 if _doorways[i].get_center()[across] < HOUSE * 0.5 else -1.0
		for strip: AABB in LevelDef.doorway_rest_zones(_doorways[i], _doorway_kinds[i], inside):
			rests.append(strip)
			owner.append(i)
	var rest_clashes: int = 0
	for box: AABB in _furniture:
		var hit_rest: int = LevelDef.doorway_clash(&"blocker", box, rests)
		if hit_rest >= 0:
			rest_clashes += 1
			push_error("doorway: blocker %s stands in a leaf's rest strip %s of %s %s" % [box,
				rests[hit_rest], _doorway_kinds[owner[hit_rest]], _doorways[owner[hit_rest]]])
	for prop: Dictionary in _props:
		var rest_model: StringName = prop["model"]
		var hit_prop_rest: int = LevelDef.doorway_clash(rest_model, prop["box"], rests)
		if hit_prop_rest >= 0:
			rest_clashes += 1
			push_error("doorway: %s %s stands in a leaf's rest strip %s of %s %s" % [rest_model,
				prop["box"], rests[hit_prop_rest], _doorway_kinds[owner[hit_prop_rest]],
				_doorways[owner[hit_prop_rest]]])
	print("doorways: %d leaf rest strips, %d pieces in one" % [rests.size(), rest_clashes])
	# PT20-4: nor where a body dropping out of an upstairs window lands
	# (LevelDef.landing_zone, on the wall's outer side: away from the house's
	# middle, house-local).
	var landings: Array[AABB] = []
	for i: int in _doorways.size():
		var opening: AABB = _doorways[i]
		if not LevelDef.is_drop(opening, _doorway_kinds[i], GROUND):
			continue
		var thin: int = 0 if opening.size.x < opening.size.z else 2
		landings.append(LevelDef.landing_zone(opening, GROUND,
			-1.0 if opening.get_center()[thin] < HOUSE * 0.5 else 1.0))
	var landing_clashes: int = 0
	for box: AABB in _furniture:
		var hit_landing: int = LevelDef.doorway_clash(&"blocker", box, landings)
		if hit_landing >= 0:
			landing_clashes += 1
			push_error("doorway: blocker %s stands in the landing zone %s" % [box, landings[hit_landing]])
	for prop: Dictionary in _props:
		var landing_model: StringName = prop["model"]
		var hit_prop_landing: int = LevelDef.doorway_clash(landing_model, prop["box"], landings)
		if hit_prop_landing >= 0:
			landing_clashes += 1
			push_error("doorway: %s %s stands in the landing zone %s" % [landing_model, prop["box"],
				landings[hit_prop_landing]])
	print("doorways: %d landing zones, %d pieces in one" % [landings.size(), landing_clashes])
	return clashes == 0 and rest_clashes == 0 and landing_clashes == 0

## P3-8. Outside the north wall: a platform at upper-floor height in front of
## the Landing B door, and twelve steps down from it running east along the
## wall, each solid to the ground like the indoor flights. The house wall is
## its inner side; the outer side is open (no blocker, so no banister).
func _back_stair() -> void:
	var z0: float = HOUSE
	# The platform: a slab, not solid, so the back door below stays open.
	_solid(AABB(Vector3(PLATFORM_X0, UPPER - SLAB, z0),
		Vector3(PLATFORM_X1 - PLATFORM_X0, SLAB, BACK_STAIR_DEPTH)))
	# Step i's top is GROUND + STEP * (i + 1); the top step is level with the
	# platform. Step 0 is the far (east) end, at the ground.
	var bottom: float = PLATFORM_X1 + RUN * float(FLIGHT_STEPS)
	for i: int in FLIGHT_STEPS:
		var top: float = GROUND + STEP * float(i + 1)
		var x: float = bottom - RUN * float(i + 1)
		_solid(AABB(Vector3(x, top - STEP, z0), Vector3(RUN, STEP, BACK_STAIR_DEPTH)))
		_solid(AABB(Vector3(x, GROUND, z0), Vector3(RUN, top - STEP - GROUND, BACK_STAIR_DEPTH)))

# ---- P3-8 yard props ----
#
# The same collision box at the turned spot in both yards, so the two lots stay
# exact twins; the drawn model differs by family (ArtTheme.yard_models: slot +
# team -> what is drawn). Heights follow the furniture thresholds: a 120 top
# you can get onto, or 230 that stops you. Each stands at least 120 clear of
# walls, doors, the back stair and the spawns.
func _yard() -> void:
	var g: float = GROUND
	# East of the house, toward the fence, a little short of the side door's
	# line to the gate.
	_yard_piece(&"yard_table", Rect2(2500.0, 1100.0, 200.0, 120.0), g, TOP, FACE_W)
	# The back yard's far west corner, well clear of the back door and stair.
	_yard_piece(&"yard_shed", Rect2(100.0, 2900.0, 240.0, 180.0), g, TALL, FACE_E)
	# The front garden's east corner, by the street railings.
	_yard_piece(&"yard_bin", Rect2(2300.0, -230.0, 120.0, 120.0), g, TOP, FACE_N)

# ---- PT20-4 the back patio, under the study's window (U4) ----
#
# PT21-4: the user replaced PT20-4's "no balcony" (2026-12-20). The study's
# escape window opens onto a balcony (`_balcony`), and the drop starts at a gap
# in its front railing; the patio lies on the lawn under and round it,
# PATIO_RISE proud of the lawn, which is its one step down. House-local: west of
# the west wall (x < 0), in the strip the lot gained (GARDEN_EXTRA). The
# window's landing zone (LevelDef.landing_zone, z 350-710, x -150 out to -350)
# stays clear; the patio's seat (a bench, not the balcony's table set) stands
# flush on the wall south of the balcony, PATIO_BENCH_CLEAR from it.
const PATIO_DEPTH: float = 400.0
const PATIO_Z0: float = 40.0
const PATIO_Z1: float = 990.0
## The patio's slabs over the lawn (drawn only; the sim's ground stays flat).
const PATIO_RISE: float = 6.0
## The bench (Poly Haven painted_wooden_bench, drawn at its theme decor scale
## 1.3, 151 x 116 x 65): its back on the wall, facing out; one TOP blocker (a
## seat is not a threshold height, §12, so the box is the 120 you get onto, as
## the tables' are).
const PATIO_BENCH: Rect2 = Rect2(-66.0, 63.0, 66.0, 152.0)
## The lantern's bottom over the balcony floor, beside the window.
const LANTERN_UP: float = 190.0
## Half the model's 25.2 depth at its theme scale (furniture_decor_scale 1.4):
## its back on the wall.
const LANTERN_OUT: float = 17.7

func _patio() -> void:
	var g: float = GROUND
	# The floor: flat, drawn by ExteriorBuilder from this box (no collision).
	_lay(&"patio", Vector3(-PATIO_DEPTH * 0.5, g, (PATIO_Z0 + PATIO_Z1) * 0.5),
		Vector2(PATIO_DEPTH, PATIO_Z1 - PATIO_Z0), PATIO_RISE, FACE_W)
	# The bench: its blocker from the lawn, its drawing from the slabs' top.
	_furniture.append(AABB(Vector3(PATIO_BENCH.position.x, g, PATIO_BENCH.position.y),
		Vector3(PATIO_BENCH.size.x, TOP, PATIO_BENCH.size.y)))
	_decor(&"patio_bench", Vector3(PATIO_BENCH.get_center().x, g + PATIO_RISE,
		PATIO_BENCH.get_center().y), FACE_W)
	_balcony()

# ---- PT21-4 the study's balcony (REVIEW) ----
#
# Outside U4, BALCONY_DEPTH deep (LevelDef.DROP_BALCONY_DEPTH: the drop's edge),
# from the window's south jamb - BALCONY_SOUTH to its north jamb + BALCONY_NORTH
# (the extra length takes the table set). Collision, all level blockers:
# - the balcony is a full column from the lawn up to the study floor, so the
#   sim has no overhang to walk under; it is drawn as a slab on brackets over a
#   raised planting bed (ExteriorBuilder `_balconies`), which is why nobody walks
#   under it;
# - a thin railing on both sides and the front, RAIL_TALL over the balcony floor
#   (§12: what stops you), drawn RAIL_DRAWN high; the front railing has a gap of
#   the window's width + LANDING_SIDE each side, where the escape drop goes.
#   RAIL_TALL is TALL + TOP, not TALL: from the table set's top a body could jump
#   onto a 230 rail, and the walkable fill finds a stance on a 230 rail's top
#   that puts the wall lantern at a body's head (the clip audit);
# - the table set, TOP, flush on the house wall, the north railing and the front
#   railing, north of the gap.
# The balcony floor is 360 over the lawn: from the lawn, or the bench (TOP), a
# body cannot get onto it (no jump reaches 240), so the drop stays one-way.
const BALCONY_DEPTH: float = LevelDef.DROP_BALCONY_DEPTH
const BALCONY_SOUTH: float = 60.0
const BALCONY_NORTH: float = 240.0
const BALCONY_Z0: float = NEAR_MID - WINDOW * 0.5 - BALCONY_SOUTH ## 350
const BALCONY_Z1: float = NEAR_MID + WINDOW * 0.5 + BALCONY_NORTH ## 890
## The gap in the front railing: the landing zone's width along the wall.
const BALCONY_GAP_Z1: float = NEAR_MID + WINDOW * 0.5 + LevelDef.LANDING_SIDE ## 710
const RAIL_THICK: float = 4.0
const RAIL_TALL: float = TALL + TOP
const RAIL_DRAWN: float = 105.0
## The table set's drawing inside its blocker (the model at its own 2:1 shape;
## the blocker fills the corner to the railings, so no strip a body wedges in).
const BALCONY_SET_DRAWN: Rect2 = Rect2(-112.0, 714.0, 96.0, 168.0)

func _balcony() -> void:
	var g: float = GROUND
	var u: float = UPPER
	var x0: float = -BALCONY_DEPTH
	_furniture.append(AABB(Vector3(x0, g, BALCONY_Z0), Vector3(BALCONY_DEPTH, u - g, BALCONY_Z1 - BALCONY_Z0)))
	_props.append({"model": &"balcony", "face": FACE_W, "fit": true,
		"box": AABB(Vector3(x0, g, BALCONY_Z0), Vector3(BALCONY_DEPTH, u - g, BALCONY_Z1 - BALCONY_Z0))})
	# The railing: south side, the front north of the gap, north side.
	var runs: Array[Array] = [
		[Rect2(x0, BALCONY_Z0, BALCONY_DEPTH, RAIL_THICK), RAIL_TALL],
		[Rect2(x0, BALCONY_GAP_Z1, RAIL_THICK, BALCONY_Z1 - RAIL_THICK - BALCONY_GAP_Z1), RAIL_TALL],
		[Rect2(x0, BALCONY_Z1 - RAIL_THICK, BALCONY_DEPTH, RAIL_THICK), RAIL_TALL],
	]
	for run: Array in runs:
		var rect: Rect2 = run[0]
		_furniture.append(AABB(Vector3(rect.position.x, u, rect.position.y),
			Vector3(rect.size.x, float(run[1]), rect.size.y)))
		_props.append({"model": &"railing", "face": FACE_W, "fit": true,
			"box": AABB(Vector3(rect.position.x, u, rect.position.y), Vector3(rect.size.x, RAIL_DRAWN, rect.size.y))})
	# The table set: north of the gap, in the corner of the wall and the railings.
	var set_from: float = x0 + RAIL_THICK
	_furniture.append(AABB(Vector3(set_from, u, BALCONY_GAP_Z1),
		Vector3(-set_from, TOP, BALCONY_Z1 - RAIL_THICK - BALCONY_GAP_Z1)))
	_props.append({"model": &"patio_set", "face": FACE_N, "fit": true,
		"box": AABB(Vector3(BALCONY_SET_DRAWN.position.x, u, BALCONY_SET_DRAWN.position.y),
			Vector3(BALCONY_SET_DRAWN.size.x, TOP, BALCONY_SET_DRAWN.size.y))})
	# Beside the window, between its north jamb and the table: a potted plant
	# (not the bed's shrub model: the copy rule); the lantern on the wall south of
	# the window (over the table a body standing on it reached it).
	var beside: float = (NEAR_MID + WINDOW * 0.5 + BALCONY_GAP_Z1) * 0.5
	_decor(&"balcony_plant", Vector3(-34.0, u, beside), FACE_W)
	_decor(&"wall_lantern", Vector3(-LANTERN_OUT, u + LANTERN_UP,
		NEAR_MID - WINDOW * 0.5 - LevelDef.DOORWAY_POINT_REACH - 3.0), FACE_W, true)
	# The planting bed under it (its kerb and soil are ExteriorBuilder's): shrubs
	# and sorrel, each model 100+ apart (the copy rule).
	var plants: Array[Array] = [[&"bed_shrub", 420.0], [&"bed_sorrel", 560.0], [&"bed_shrub", 690.0],
		[&"bed_sorrel", 800.0]]
	for plant: Array in plants:
		_decor(plant[0], Vector3(x0 * 0.5, g + ExteriorBuilder.BED_SOIL, float(plant[1])), FACE_W)

func _yard_piece(slot: StringName, rect: Rect2, base: float, height: float, face: float) -> void:
	var box: AABB = AABB(Vector3(rect.position.x, base, rect.position.y),
		Vector3(rect.size.x, height, rect.size.y))
	_furniture.append(box)
	_props.append({"model": slot, "box": box, "face": face, "fit": true, "yard": true})

# ---- furniture (P3-3) ----
#
# WORLD_AUTHORING §12 binds furniture as much as walls: every piece that stands
# on a floor BLOCKS, and its top is exactly at a threshold - 120 (you jump onto
# it: counters, tables, desks, beds, chests, the safes) or at least 210 (it
# stops you: fridges, wardrobes, bookcases, the pen's bars). Nothing between.
# That rules out seating for now: a sofa's seat or a chair's would sit between
# 30 and 120, a ledge at a height the rules do not have.
#
# Pieces stand FLUSH against walls or at least 120 clear of them (three body
# widths), never in between: a gap a body barely fits is where a bot wedges.
# Doorways, the stair approaches, the cash markers and the pen's middle (the
# prisoners' holding spot) are left clear.
#
# House-local, like everything here; `_stamp` places both houses' copies.
# Faces: which way a piece's front looks, in degrees about +y (0 = +z, north).
const FACE_N: float = 0.0
const FACE_E: float = 90.0
const FACE_S: float = 180.0
const FACE_W: float = 270.0
const TOP: float = 120.0 ## vault_height: every surface you can get onto
const TALL: float = 230.0 ## above 210: every piece that stops you
## PT19-2: decor sizes (the imported models, cm): the nightstand, the wall
## mirror (front +z, 10 deep), the floor lamp's square base, and how high a
## mirror's bottom hangs over the 120 top it is over.
const NIGHTSTAND: Vector3 = Vector3(45.0, 54.0, 32.0)
const MIRROR: Vector2 = Vector2(80.0, 150.0)
const MIRROR_DEPTH: float = 10.0
const MIRROR_OVER_TOP: float = 10.0
const FLOOR_LAMP: float = 43.0
const PEN_HEIGHT: float = 220.0
## PT19-4: drawn space between two units of a run (a pair of wardrobes).
const UNIT_GAP: float = 3.0
## PT21-2: model sizes (cm): a dining chair's footprint (x by z), how far the
## chairs stand off the table's box, the hook rack's and the arm desk lamp's
## depth, and the bedroom wardrobe at TALL (along the wall, deep): the model
## (177.5 x 209 x 59) scaled to 230 tall, its blocker this size.
const DINING_CHAIR: Vector2 = Vector2(43.2, 57.6)
const CHAIR_CLEAR: float = 3.0
const HOOK_RACK_DEPTH: float = 12.0
const DESK_LAMP_DEPTH: float = 61.1
const WARDROBE: Vector2 = Vector2(195.0, 70.0)
## Where the sorrel stands in the clay pot (the pot at 1.6x is 35.5 tall, 42
## across). The sorrel is a flat clump (35 x 6 x 15 at 1x): at 1.1x its lowest
## leaves stay inside the pot (at 1.6x they hung 31 cm out over the rim; clip audit).
const CLAY_POT_RIM: float = 32.0

func _furnish() -> void:
	var g: float = GROUND
	var u: float = UPPER

	# Kitchen (NE). Units along the blank north wall, a short run down the east
	# wall to the side door, the fridge in the corner by the back-hall door, an
	# island north of the west-east doorway line and a table you can get onto.
	_piece(&"fridge", Rect2(MID_HIGH, 1940.0, 120.0, 120.0), g, TALL, FACE_S)
	_run([&"kitchen_counter", &"kitchen_sink", &"kitchen_counter", &"kitchen_stove",
		&"kitchen_counter", &"kitchen_drawers"] as Array[StringName],
		Rect2(1180.0, 1960.0, HIGH - 1180.0, 100.0), g, TOP, FACE_S)
	_run([&"kitchen_drawers", &"kitchen_counter"] as Array[StringName],
		Rect2(1960.0, 1720.0, 100.0, 240.0), g, TOP, FACE_W)
	# PT22-8: the island's east half, toward the table, is its seating end, with
	# an oak top (drawn only; the same box).
	_run([&"kitchen_drawers", &"kitchen_drawers_oak"] as Array[StringName],
		Rect2(1420.0, 1700.0, 280.0, 120.0), g, TOP, FACE_S)
	_piece(&"dining_table", Rect2(1740.0, 1180.0, 200.0, 140.0), g, TOP, FACE_S)
	# PT21-2 (REVIEW): four dining chairs round the table, two on each long side,
	# CHAIR_CLEAR off its box. Decor: they block nothing.
	for x: float in [1790.0, 1890.0]:
		_decor(&"dining_chair", Vector3(x, g, 1180.0 - CHAIR_CLEAR - DINING_CHAIR.y * 0.5), FACE_N)
		_decor(&"dining_chair", Vector3(x, g, 1320.0 + CHAIR_CLEAR + DINING_CHAIR.y * 0.5), FACE_S)
	_decor(&"microwave", Vector3(1850.0, g + TOP, 2010.0), FACE_S)
	_decor(&"toaster", Vector3(1260.0, g + TOP, 2010.0), FACE_S)
	_decor(&"plant_pot", Vector3(1640.0, g + TOP, 1760.0), FACE_S)

	# Front Hall (SE). A console beside the front door, a coat stand in the
	# corner by the kitchen door, a mat and a runner.
	_piece(&"console", Rect2(MID_HIGH, LOW, 280.0, 70.0), g, TOP, FACE_N)
	_piece(&"coat_stand", Rect2(MID_HIGH, MID_LOW - 60.0, 60.0, 60.0), g, 210.0, FACE_E)
	_decor(&"doormat", Vector3(FAR_MID, g, LOW + 50.0), FACE_N)
	_decor(&"table_lamp", Vector3(1130.0, g + TOP, 65.0), FACE_N)

	# Back Hall (NW). A sideboard by the back door, a bookcase on the jail wall,
	# coats on the kitchen wall.
	# PT21-2 (REVIEW): a snug: the reclaimed TV stand in the sideboard's box with
	# the flat TV (from the study) on it, the cube display shelves in the tall box,
	# the wooden hook rack for coats.
	_piece(&"tv_stand", Rect2(730.0, HIGH - 70.0, MID_LOW - 730.0, 70.0), g, TOP, FACE_S)
	_decor(&"screen", Vector3(880.0, g + TOP, HIGH - 35.0), FACE_S)
	_piece(&"display_shelves", Rect2(790.0, MID_HIGH, MID_LOW - 790.0, 70.0), g, TALL, FACE_N)
	_decor(&"doormat", Vector3(NEAR_MID, g, HIGH - 50.0), FACE_S)
	# PT18-2: the old rack sat 16.7 off the wall (a body beside it brushed its
	# pegs at 18). PT21-2: the hook rack is HOOK_RACK_DEPTH deep, its back 0.3 off
	# the wall. Its hooks' tips at g + 185, over the tallest head (at g + 160 a
	# body standing beside it brushed them by 2.6 cm; clip audit).
	_decor(&"coat_rack", Vector3(MID_LOW - HOOK_RACK_DEPTH * 0.5 - 0.3, g + 185.0, 1860.0), FACE_W, true)
	# PT19-2: the sideboard's plant is gone (the monstera that replaces it is 876
	# triangles at its coarsest; the render gate).

	# Jail (SW): a laundry. Washer and dryer on the west wall, open shelving in
	# the corner, and the pen round the holding spot with its gate toward the
	# front-hall door.
	# PT18-8: two steel shelf units in the old open shelf's box.
	# PT20-2 (REVIEW): not two of one: steel shelving and a tall utility cupboard.
	# PT19-4 (REVIEW): one washer and the dryer side by side (it was four slim
	# front-loaders) under a worktop with an end panel, in the same blocker box.
	# Each machine keeps its own width-to-height (stretched to half the run they
	# were twice as wide as tall); the washer is nearer the doors, the bay at the
	# corner end is open under the worktop.
	_laundry(Rect2(LOW, 60.0, 110.0, 240.0), g)
	# PT21-2: the steel shelving and the grey plastic storage cabinet.
	_run([&"shelf_open", &"storage_cabinet"] as Array[StringName],
		Rect2(790.0, LOW, MID_LOW - 790.0, 70.0), g, TALL, FACE_N, UNIT_GAP)
	_pen(Rect2(400.0, 400.0, 260.0, 260.0), g, FACE_E)

	# Landing A (SE, upstairs): a bookcase on the study wall, a runner.
	# PT21-2: the pack's low bookcase (its proportions suit the 240 box).
	_piece(&"bookcase_low", Rect2(MID_HIGH, LOW, 240.0, 70.0), u, TALL, FACE_N)

	# Master Bedroom (NE, cash). Bed on the north wall, wardrobes on the east,
	# a chest of drawers on the landing-B wall, the safe in the corner.
	_piece(&"bed_double", Rect2(1440.0, HIGH - 300.0, 240.0, 300.0), u, TOP, FACE_S)
	# PT19-4: a UNIT_GAP between the two wardrobes and between the two cabinets
	# (butted, one read as overlapping the other).
	# PT20-2 (REVIEW): a wardrobe and a tall display shelf, not two wardrobes.
	# PT21-2 (REVIEW): ONE walnut wardrobe centred on the wall (it was 1100-1400),
	# its blocker shrunk to the model at TALL (WARDROBE, width along the wall).
	_piece(&"wardrobe", Rect2(HIGH - WARDROBE.y, 1250.0 - WARDROBE.x * 0.5, WARDROBE.y, WARDROBE.x),
		u, TALL, FACE_W)
	# PT18-8: the chest is two drawer cabinets in the old box.
	# PT20-2 (REVIEW): one long low chest over the same box (the sideboard: the
	# drawer cabinet showed a dark wedge between its top and drawers).
	# PT21-2: the walnut chest of drawers (Sifonyer).
	_piece(&"chest_sifonyer", Rect2(MID_HIGH, 1100.0, 80.0, 260.0), u, TOP, FACE_E)
	_piece(&"safe", Rect2(HIGH - 140.0, HIGH - 110.0, 140.0, 110.0), u, TOP, FACE_S)
	# PT19-2 (REVIEW): a nightstand either side of the bed, flush on the north
	# wall, 1 cm off the bed's box, a table lamp on each (the chest's lamp moved
	# to them). Decor: they block nothing, a body can stand in them.
	for x: float in [1440.0 - NIGHTSTAND.x * 0.5 - 1.0, 1680.0 + NIGHTSTAND.x * 0.5 + 1.0]:
		_decor(&"nightstand", Vector3(x, u, HIGH - NIGHTSTAND.z * 0.5 - 0.5), FACE_S)
		_decor(&"table_lamp", Vector3(x, u + NIGHTSTAND.y, HIGH - NIGHTSTAND.z * 0.5 - 2.0), FACE_S)

	# Study (SW, cash). Desk on the south wall, bookcases on the north, the
	# safe in the corner by the landing-A door.
	# PT18-8: two office desks side by side in the old desk's box; the screen
	# and an office chair (inside the box, under the top) at the east one, the
	# lamp on the west one.
	# PT20-2 (REVIEW): a low cabinet (west, the lamp on it; the drawer cabinet
	# showed a dark wedge, the kitchen drawers read as a kitchen) and the desk
	# (east, the screen and chair), and a bookcase beside open steel shelving.
	# PT21-2 (REVIEW): back to two metal office desks as one long workstation (a
	# deliberate pair): the computer and the office chair at the east one, the
	# arm desk lamp and papers at the west one; a bookcase wall of the pack's two
	# different bookcases.
	_run([&"desk", &"desk"] as Array[StringName], Rect2(300.0, LOW, 460.0, 110.0), u, TOP, FACE_N)
	_run([&"bookcase_tall", &"bookcase_low"] as Array[StringName],
		Rect2(LOW, MID_LOW - 70.0, 320.0, 70.0), u, TALL, FACE_S, UNIT_GAP)
	_piece(&"safe", Rect2(MID_LOW - 140.0, LOW, 140.0, 110.0), u, TOP, FACE_N)
	_decor(&"computer", Vector3(645.0, u + TOP, LOW + 40.0), FACE_N)
	_decor(&"office_chair", Vector3(645.0, u, LOW + 72.0), FACE_S)
	_decor(&"desk_lamp", Vector3(360.0, u + TOP, LOW + DESK_LAMP_DEPTH * 0.5 + 2.0), FACE_N)
	_lay(&"papers", Vector3(470.0, u + TOP, LOW + 62.0), Vector2(48.0, 44.0), 1.0, FACE_N)

	# Landing B (NW, upstairs): a sideboard on the north wall (PT19-2: its plant
	# is gone, as in the back hall).
	# PT21-2: the white Dakota chest, a table lamp and a plant on it (clear of
	# the picture over its middle).
	_piece(&"chest_dakota", Rect2(730.0, HIGH - 70.0, MID_LOW - 730.0, 70.0), u, TOP, FACE_S)
	_decor(&"table_lamp", Vector3(780.0, u + TOP, HIGH - 35.0), FACE_S)
	_decor(&"plant_pot", Vector3(975.0, u + TOP, HIGH - 35.0), FACE_S)

	_dress_rooms()

# ---- PT6-13 dressing: wall art, curtains, shelves, rugs, plants, clutter ----
#
# Presentation only, like `_decor`: none of it blocks, none of it is a zone, and
# it never stands in a doorway, in front of a safe, on a cash marker or in the
# pen. Wall pieces hang flush on a wall face; the rest stands on a floor or a
# furniture top. Everything except the plants is built in code
# (FurnitureDresser._dress) from the model id "<kind>/<variant>".
#
# Each room gets a picture or a shelf on the walls its room view looks at, a rug
# or mat, and a plant or a clutter group; every window has curtains. The two
# cash rooms get a "family vault" in the family's colours (`family` = true:
# the stamp says whose house it is): a family rug in front of the safe and, over
# it, the family portrait (bedroom) or a certificate (study) (PT17-3), plus the
# study's window curtains and trophy shelf.

## PT18-2: every window with curtains is one a body walks through (G2, G6, U4,
## full-height openings to HEAD), and floor-length panels hung in the opening
## were walked through (51-57 cm). Each is a valance on the wall over the
## opening's head instead, above any standing body (180) and under the ceiling
## (320 clear); FurnitureDresser draws a curtain under VALANCE_UNDER tall as one.
const VALANCE_BOTTOM: float = HEAD + 4.0
const VALANCE: float = 62.0

func _dress_rooms() -> void:
	var g: float = GROUND
	var u: float = UPPER

	# Jail (SW): a laundry. A shelf of bottles and towels on the west wall past
	# the washers, a basket on the dryer, boxes on the open shelving, a mat, a
	# picture and a clock.
	# PT18-2: the shelf was over the washers, whose tops a body stands on (26 cm
	# into it); it swapped places with the striped picture.
	_hang(&"shelf/laundry", FACE_E, Vector2(LOW, 760.0), g + 200.0, 220.0, 40.0, 28.0)
	# PT19-4 (REVIEW): the imported laundry basket (it was a code-built box) on
	# the worktop over the dryer's middle.
	_decor(&"laundry_basket", Vector3(LOW + 55.0, g + TOP, 300.0 - LAUNDRY_END - LAUNDRY_WIDTHS[&"washer"]
		- LAUNDRY_GAP - LAUNDRY_WIDTHS[&"dryer"] * 0.5), FACE_E)
	_lay(&"boxes", Vector3(910.0, g + TALL, 65.0), Vector2(120.0, 60.0), 60.0, FACE_N)
	_lay(&"rug/4", Vector3(185.0, g, 180.0), Vector2(70.0, 150.0), 2.0, FACE_E)
	_hang(&"art/4", FACE_E, Vector2(LOW, 180.0), g + 150.0, 90.0, 110.0, 4.0)
	_hang(&"clock", FACE_N, Vector2(450.0, LOW), g + 200.0, 44.0, 44.0, 5.0)
	# PT6-14 REDO: a worn centre mat clear of the pen (400-660 square), a big
	# picture on the west wall between the dryer and the striped one, and one
	# on the south wall between the washer's corner and the clock.
	_lay(&"rug/4", Vector3(790.0, g, 760.0), Vector2(200.0, 140.0), 2.0, FACE_N)
	_hang(&"art/0", FACE_E, Vector2(LOW, 480.0), g + 70.0, 135.0, 165.0, 4.0)
	_hang(&"art/2", FACE_N, Vector2(290.0, LOW), g + 80.0, 150.0, 140.0, 4.0)

	# Front Hall (SE): a picture over the console, curtains at the east window
	# (G2; the panels stay inside the opening, the stair's top tread is just
	# south of it), a floor plant between the console and the front door, shoes
	# by the door.
	# PT19-2 (REVIEW): a wall mirror over the console instead of the picture (the
	# house has no bathroom), its bottom MIRROR_OVER_TOP over the console's top.
	_hang(&"wall_mirror", FACE_N, Vector2(MID_HIGH + 140.0, LOW), g + TOP + MIRROR_OVER_TOP,
		MIRROR.x, MIRROR.y, MIRROR_DEPTH)
	# PT18-2: 250 -> 196 wide, its ends were 13 cm into the side walls; a
	# valance over the opening (VALANCE_BOTTOM).
	_hang(&"curtains/sage", FACE_W, Vector2(HIGH, 865.0), g + VALANCE_BOTTOM, 196.0, VALANCE, 14.0)
	_decor(&"potted_plant", Vector3(1390.0, g, 80.0), FACE_N)
	# PT22-1 (REVIEW): a pair of ankle boots where the box shoes were.
	_shoe_pair(&"boot", Vector3(1730.0, g, 60.0), FACE_N)
	# The runner where the Kenney rug was (it drew too small to see).
	_lay(&"rug/3", Vector3(1420.0, g, 560.0), Vector2(140.0, 300.0), 2.0, FACE_E)

	# Kitchen (NE): a shelf of jars over the table, a picture over the side
	# run, a clock by the table, a runner in front of the sink, fruit.
	# PT18-2: the jars were over the counters, whose tops a body stands on (21-23
	# cm into them): they swapped places with the big picture over the table
	# (120 off the wall, out of reach from its top), and the book shelf over the
	# counters is gone.
	# PT21-4 REDO: 1290 -> 1213 and 220 -> 180 wide, between the east window's
	# rest strip (to z 1115) and the side door's south one (from z 1310), so the
	# side door's sliding panels stack there; the clock moved to the south wall
	# over the table to make room.
	_hang(&"shelf/jars", FACE_W, Vector2(HIGH, 1213.0), g + 200.0, 180.0, 32.0, 24.0)
	_hang(&"art/1", FACE_W, Vector2(HIGH, 1840.0), g + 180.0, 90.0, 100.0, 4.0)
	_hang(&"clock", FACE_N, Vector2(1900.0, MID_HIGH), g + 200.0, 44.0, 44.0, 5.0)
	# PT22-8: both kitchen rugs are the neutral oatmeal hessian (rug/6).
	_lay(&"rug/6", Vector3(1560.0, g, 1890.0), Vector2(240.0, 60.0), 2.0, FACE_S)
	_lay(&"fruit", Vector3(1840.0, g + TOP, 1250.0), Vector2(36.0, 36.0), 12.0, FACE_S)
	# PT6-14 REDO: a centre rug between the island and the table, and a big
	# picture (over the counters since PT18-2).
	_lay(&"rug/6", Vector3(1520.0, g, 1440.0), Vector2(240.0, 160.0), 2.0, FACE_S)
	_hang(&"art/5", FACE_S, Vector2(1560.0, HIGH), g + 180.0, 160.0, 120.0, 4.0)

	# Back Hall (NW): curtains at the west window (G6; stair B starts just north
	# of it), a picture over the sideboard, a runner, shoes by the back door.
	# PT18-2: 230 -> 205 wide, its ends were 10 cm into the side walls; a
	# valance over the opening (VALANCE_BOTTOM).
	_hang(&"curtains/teal", FACE_E, Vector2(LOW, 1220.0), g + VALANCE_BOTTOM, 205.0, VALANCE, 14.0)
	# PT21-2: over the TV's top (186), not behind it.
	_hang(&"art/3", FACE_S, Vector2(880.0, HIGH), g + 205.0, 110.0, 80.0, 4.0)
	_lay(&"rug/0", Vector3(650.0, g, 1560.0), Vector2(300.0, 140.0), 2.0, FACE_E)
	# PT19-2 (REVIEW): a floor lamp in the corner west of the sideboard, flush on
	# the north wall, clear of the back door (410-650).
	_decor(&"floor_lamp", Vector3(730.0 - FLOOR_LAMP * 0.5 - 2.0, g, HIGH - FLOOR_LAMP * 0.5 - 1.0), FACE_S)
	# PT22-1 (REVIEW): a pair of house slippers where the box shoes were, 12 cm
	# further from the wall: a point-placed piece counts LevelDef.DOORWAY_POINT_REACH
	# round its point, and at 2020 that reached the back door's west panel rest
	# strip (z 2040-2060), which then went unused (both panels stacked east).
	_shoe_pair(&"slipper", Vector3(360.0, g, 2008.0), FACE_S)

	# Landing A (SE, upstairs): two pictures on the south wall, one on the east
	# wall past the stairwell, a floor plant in the corner by the bedroom.
	# PT21-2: one picture on the south wall (it was two): six pictures a floor.
	_hang(&"art/0", FACE_N, Vector2(1515.0, LOW), u + 145.0, 100.0, 120.0, 4.0)
	_hang(&"art/1", FACE_W, Vector2(HIGH, 890.0), u + 150.0, 90.0, 110.0, 4.0)
	_decor(&"potted_plant", Vector3(2005.0, u, 985.0), FACE_W)
	_lay(&"rug/2", Vector3(1420.0, u, 560.0), Vector2(140.0, 300.0), 2.0, FACE_E)
	# PT6-14 REDO: a centre rug in the open floor south of the runner.
	_lay(&"rug/0", Vector3(1580.0, u, 270.0), Vector2(260.0, 170.0), 2.0, FACE_N)

	# Landing B (NW, upstairs): a picture over the sideboard and one on the west
	# wall, a floor plant in the corner between the two doorways.
	_hang(&"art/5", FACE_S, Vector2(880.0, HIGH), u + 180.0, 110.0, 90.0, 4.0)
	# PT21-2: the clay pot with the sorrel in it (the monstera is twice upstairs).
	_decor(&"plant_clay_pot", Vector3(985.0, u, 1105.0), FACE_W)
	_decor(&"sorrel", Vector3(985.0, u + CLAY_POT_RIM, 1105.0), FACE_W)
	_lay(&"rug/5", Vector3(700.0, u, 1300.0), Vector2(300.0, 140.0), 2.0, FACE_N)
	# PT6-14 REDO: a centre rug in the open floor, and a big picture on the
	# west wall over the stairwell (the blank wall right of the french door).
	_lay(&"rug/1", Vector3(620.0, u, 1700.0), Vector2(260.0, 170.0), 2.0, FACE_N)
	_hang(&"art/4", FACE_E, Vector2(LOW, 1650.0), u + 75.0, 130.0, 150.0, 4.0)

	# Study (SW, cash): a framed certificate over the safe in the south-east
	# corner, a shelf of trophies on the west wall (PT17-3), the family rug,
	# family curtains at the escape window (U4), a picture over the desk, a
	# floor plant in the corner by the desk.
	_vault(&"certificate", Vector2(MID_LOW - 70.0, LOW), FACE_N, Vector3(900.0, u, 255.0),
		Vector2(230.0, 210.0), u)
	# PT18-2: the trophies were over the desk, whose top a body stands on (23 cm
	# into them): they swapped places with the picture on the west wall.
	# PT20-1: off U4's leaf (its rest strip runs to z 780), between it and the
	# bookcase run (z 960).
	_hang(&"shelf/trophies", FACE_E, Vector2(LOW, 872.0), u + 200.0, 170.0, 42.0, 24.0, true)
	_hang(&"curtains/main", FACE_E, Vector2(LOW, NEAR_MID), u + VALANCE_BOTTOM, 250.0, VALANCE, 14.0, true)
	_hang(&"art/3", FACE_N, Vector2(560.0, LOW), u + 170.0, 80.0, 100.0, 4.0)
	_decor(&"potted_plant", Vector3(85.0, u, 85.0), FACE_E)

	# Master Bedroom (cash, NE): the family portrait over its safe in the
	# north-east corner (PT17-3), the family rug, a picture over the bed and one
	# on the east wall, a plant and books on the dresser. It has no window (U2
	# was removed), so no curtains.
	_vault(&"portrait", Vector2(HIGH - 70.0, HIGH), FACE_S, Vector3(1880.0, u, 1830.0),
		Vector2(320.0, 220.0), u)
	_hang(&"art/2", FACE_S, Vector2(1560.0, HIGH), u + 200.0, 140.0, 80.0, 4.0)
	# PT21-2: a clock, not a seventh picture upstairs.
	_hang(&"clock", FACE_W, Vector2(HIGH, 1680.0), u + 190.0, 44.0, 44.0, 5.0)
	_decor(&"plant_pot", Vector3(1100.0, u + TOP, 1320.0), FACE_E)
	# PT19-4: on the first cabinet (at 1240 they lay across the gap between them).
	_lay(&"books", Vector3(1100.0, u + TOP, 1190.0), Vector2(22.0, 30.0), 10.0, FACE_E)
	# PT19-2 (REVIEW): a wall mirror over the chest's middle (no bathroom).
	_hang(&"wall_mirror", FACE_E, Vector2(MID_HIGH, 1230.0), u + TOP + MIRROR_OVER_TOP,
		MIRROR.x, MIRROR.y, MIRROR_DEPTH)

	# PT19-2 (REVIEW): the front garden. A clay pot with a shrub each side of the
	# front door (1440-1680), and a few shrubs along the front wall, 120 short of
	# the spawn row (z -150). Decor on the lawn: none blocks.
	for x: float in [1440.0 - 45.0, 1680.0 + 45.0]:
		_decor(&"planter_pot", Vector3(x, g, -22.0), FACE_S)
		_decor(&"shrub_potted", Vector3(x, g + 18.0, -22.0), FACE_S)
	for x: float in [350.0, 800.0, 1250.0, 1900.0]:
		_decor(&"shrub", Vector3(x, g, -28.0), FACE_S)

## A cash room's vault wall (PT17-3, replacing PT6-13's banner, drapes and
## wall band): `what` (the family portrait or the framed certificate) centred
## `over` the safe (a point on the wall face) above its 120 top, and a family
## rug at `rug_at` (`rug_size` x by z). Both houses' pieces are drawn in their
## own style (FurnitureDresser.house_of).
func _vault(what: StringName, over: Vector2, face: float, rug_at: Vector3, rug_size: Vector2,
		floor_y: float) -> void:
	# PT19-4: a body standing ON the safe, drawn off the wall by the wall nudge,
	# still reached 3.6 to 6.6 cm into the 6 cm deep frame (it reaches the wall's
	# face, so a frame's depth is how far it goes in). The frame is 2 cm deep now
	# (a canvas-print depth), its bottom 145 -> 170 and 140 -> 130 tall (top 300
	# of the 320 room), out of the shins' band.
	if what == &"portrait":
		_hang(what, face, over, floor_y + 170.0, 112.0, 130.0, 2.0, true)
	else:
		_hang(what, face, over, floor_y + 165.0, 124.0, 94.0, 3.0, true)
	_lay(&"rug/family", rug_at, rug_size, 2.0, face, true)

## Dressing hung flush on a wall face: `on` is the point (x, z) on the face
## where the piece's back is centred along the wall, `bottom` its lowest point,
## `face` which way its front looks (into the room). Blocks nothing.
func _hang(model: StringName, face: float, on: Vector2, bottom: float, width: float,
		height: float, depth: float, family: bool = false) -> void:
	var box: AABB
	match face:
		FACE_N: box = AABB(Vector3(on.x - width * 0.5, bottom, on.y), Vector3(width, height, depth))
		FACE_S: box = AABB(Vector3(on.x - width * 0.5, bottom, on.y - depth), Vector3(width, height, depth))
		FACE_E: box = AABB(Vector3(on.x, bottom, on.y - width * 0.5), Vector3(depth, height, width))
		_: box = AABB(Vector3(on.x - depth, bottom, on.y - width * 0.5), Vector3(depth, height, width))
	_props.append({"model": model, "box": box, "face": face, "fit": true, "family": family, "wall": true})

## Dressing standing on a floor or a furniture top at `at` (its bottom centre),
## `size` x by z in house space, `height` tall. Blocks nothing.
func _lay(model: StringName, at: Vector3, size: Vector2, height: float, face: float,
		family: bool = false) -> void:
	_props.append({"model": model, "face": face, "fit": true, "family": family,
		"box": AABB(Vector3(at.x - size.x * 0.5, at.y, at.z - size.y * 0.5), Vector3(size.x, height, size.y))})

## PT22-1: a left and a right shoe (`<kind>_left` / `<kind>_right`, each its own
## model at real size, toes toward its front) side by side, centred on `at`,
## toes toward `face`, SHOE_GAP apart at the widest. Facing that way, the
## wearer's right is to the left of the toe line. Dressing: blocks nothing.
const SHOE_GAP: float = 3.0
const SHOE_WIDTH: Dictionary[StringName, float] = {&"boot": 9.8, &"slipper": 11.6}

func _shoe_pair(kind: StringName, at: Vector3, face: float) -> void:
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(face))
	var right: Vector3 = turn * Vector3.LEFT
	var apart: float = (float(SHOE_WIDTH[kind]) + SHOE_GAP) * 0.5
	_decor(StringName("%s_right" % kind), at + right * apart, face)
	_decor(StringName("%s_left" % kind), at - right * apart, face)

## One blocking piece filling `rect` (x, z, width, depth) from `base` up to
## `base + height`; its model is fitted to that box.
func _piece(model: StringName, rect: Rect2, base: float, height: float, face: float) -> void:
	var box: AABB = AABB(Vector3(rect.position.x, base, rect.position.y),
		Vector3(rect.size.x, height, rect.size.y))
	_furniture.append(box)
	_props.append({"model": model, "box": box, "face": face, "fit": true})

## A run of units side by side: ONE collision box for the whole run (fewer
## blockers, no seams to catch on) and one fitted model per equal share of it,
## along the run's long side, in order from low x / low z.
## `gap` (PT19-4): drawn space between neighbouring units, taken half from each
## (the box stays whole): two cabinets butted edge to edge read as one piece
## overlapping the other.
func _run(models: Array[StringName], rect: Rect2, base: float, height: float,
		face: float, gap: float = 0.0) -> void:
	var box: AABB = AABB(Vector3(rect.position.x, base, rect.position.y),
		Vector3(rect.size.x, height, rect.size.y))
	_furniture.append(box)
	var along_x: bool = rect.size.x >= rect.size.y
	var axis: int = 0 if along_x else 2
	var share: float = (rect.size.x if along_x else rect.size.y) / float(models.size())
	for i: int in models.size():
		var part: AABB = box
		part.position[axis] += share * float(i)
		part.size[axis] = share
		if i > 0:
			part.position[axis] += gap * 0.5
			part.size[axis] -= gap * 0.5
		if i < models.size() - 1:
			part.size[axis] -= gap * 0.5
		_props.append({"model": models[i], "box": part, "face": face, "fit": true})

## PT19-4: the laundry run (on a west wall, fronts east): ONE blocker box over
## `rect` to TOP; the worktop (dressing, WORKTOP thick, on an end panel at
## each end) fills its top, and under it from the high-z end the washer and
## the dryer, each fitted to its own box at its model's width for the height
## (LAUNDRY_WIDTHS), LAUNDRY_GAP apart.
const WORKTOP: float = 3.0
const LAUNDRY_GAP: float = 3.0
## The washer stands this far in from the high-z end: the end panel and 1 cm.
const LAUNDRY_END: float = FurnitureDresser.WORKTOP_PANEL + 1.0
## Under the worktop (1 cm clear of it): the washer's model is 58.8 wide and
## the dryer's 66 for 85 tall, so at 116 tall about 80 and 90.
const LAUNDRY_UNDER: float = TOP - WORKTOP - 1.0
const LAUNDRY_WIDTHS: Dictionary[StringName, float] = {&"washer": 80.0, &"dryer": 90.0}

func _laundry(rect: Rect2, base: float) -> void:
	_furniture.append(AABB(Vector3(rect.position.x, base, rect.position.y), Vector3(rect.size.x, TOP, rect.size.y)))
	var z: float = rect.end.y - LAUNDRY_END
	for model: StringName in [&"washer", &"dryer"]:
		var wide: float = LAUNDRY_WIDTHS[model]
		z -= wide
		_props.append({"model": model, "face": FACE_E, "fit": true,
			"box": AABB(Vector3(rect.position.x, base, z), Vector3(rect.size.x, LAUNDRY_UNDER, wide))})
		z -= LAUNDRY_GAP
	# The whole box: FurnitureDresser._worktop draws the top WORKTOP of it and
	# its two end panels.
	_lay(&"worktop", Vector3(rect.get_center().x, base, rect.get_center().y),
		Vector2(rect.size.x, rect.size.y), TOP, FACE_E)

## Dressing that blocks nothing: a rug, a mat, a lamp on a counter, coats on a
## wall. Kept at its own size, standing on `at`.
## `wall` (PT19-4): it hangs on a wall (the coat rack) rather than standing.
func _decor(model: StringName, at: Vector3, face: float, wall: bool = false) -> void:
	_props.append({"model": model, "box": AABB(at, Vector3.ZERO), "face": face, "fit": false, "wall": wall})

## The jail pen: bars on four sides, PropPlacement.PEN_BAR thick, PEN_HEIGHT
## tall (it stops you), with a PEN_GATE-wide gap in the middle of the side
## `face` looks toward. Several boxes of collision, one drawn piece.
func _pen(rect: Rect2, base: float, face: float) -> void:
	var bar: float = PropPlacement.PEN_BAR
	var gate: float = PropPlacement.PEN_GATE
	var x0: float = rect.position.x
	var z0: float = rect.position.y
	var x1: float = rect.end.x
	var z1: float = rect.end.y
	var sides: Array[Rect2] = []
	# West and east sides run the full depth; south and north fit between them.
	for at_x: float in [x0, x1 - bar]:
		var open: bool = (face == FACE_W and at_x == x0) or (face == FACE_E and at_x != x0)
		if open:
			var mid: float = (z0 + z1) * 0.5
			sides.append(Rect2(at_x, z0, bar, mid - gate * 0.5 - z0))
			sides.append(Rect2(at_x, mid + gate * 0.5, bar, z1 - mid - gate * 0.5))
		else:
			sides.append(Rect2(at_x, z0, bar, z1 - z0))
	for at_z: float in [z0, z1 - bar]:
		var open_z: bool = (face == FACE_S and at_z == z0) or (face == FACE_N and at_z != z0)
		if open_z:
			var mid_x: float = (x0 + x1) * 0.5
			sides.append(Rect2(x0 + bar, at_z, mid_x - gate * 0.5 - x0 - bar, bar))
			sides.append(Rect2(mid_x + gate * 0.5, at_z, x1 - bar - mid_x - gate * 0.5, bar))
		else:
			sides.append(Rect2(x0 + bar, at_z, x1 - x0 - bar * 2.0, bar))
	for side: Rect2 in sides:
		_furniture.append(AABB(Vector3(side.position.x, base, side.position.y),
			Vector3(side.size.x, PEN_HEIGHT, side.size.y)))
	_props.append({"model": &"jail_pen", "face": face, "fit": true,
		"box": AABB(Vector3(x0, base, z0), Vector3(rect.size.x, PEN_HEIGHT, rect.size.y))})

## §4. Front Hall (SE, front door + main stair), Kitchen (NE, side door),
## Back Hall (NW, back door + second stair), Jail (SW, no exterior opening).
## Five ways onto this floor: front door, back door, side door, and the two
## ground windows (Back Hall west, Front Hall east), both slow two-way climbs.
func _ground() -> void:
	var top: float = GROUND + STOREY - SLAB
	# West outer: Back Hall window (G6), moved south of the second stair's top.
	_wall_x(WALL * 0.5, 0.0, HOUSE, GROUND, top, [
		Vector2(1105.0, 1345.0), # G6 Back Hall (NW) west window, south of stair top
	] as Array[Vector2])
	# East outer: Kitchen side door (G4), Front Hall window (G2, north of the
	# main stair's top).
	_wall_x(HOUSE - WALL * 0.5, 0.0, HOUSE, GROUND, top, [
		_at(FAR_MID, DOOR), # G4 SIDE DOOR, Kitchen (NE) east
		Vector2(745.0, 985.0), # G2 Front Hall (SE) east window, north of stair top
	] as Array[Vector2])
	# South outer: Front Hall front door (G1).
	_wall_z(WALL * 0.5, WALL, HOUSE - WALL, GROUND, top, [
		_at(FAR_MID, DOOR), # G1 FRONT DOOR, Front Hall (SE) south
	] as Array[Vector2])
	# North outer: Back Hall back door (G5).
	_wall_z(HOUSE - WALL * 0.5, WALL, HOUSE - WALL, GROUND, top, [
		_at(NEAR_MID, DOOR), # G5 BACK DOOR, Back Hall (NW) north
	] as Array[Vector2])
	_doorway(&"window", false, 1225.0, WALL * 0.5, GROUND, 240.0) # G6
	_doorway(&"outer", false, FAR_MID, HOUSE - WALL * 0.5, GROUND, DOOR) # G4
	_doorway(&"window", false, 865.0, HOUSE - WALL * 0.5, GROUND, 240.0) # G2
	_doorway(&"front", true, FAR_MID, WALL * 0.5, GROUND, DOOR) # G1
	_doorway(&"outer", true, NEAR_MID, HOUSE - WALL * 0.5, GROUND, DOOR) # G5
	_ring(GROUND, top, [
		&"D1", # Front Hall <-> Kitchen
		&"D2", # Kitchen <-> Back Hall
		&"D3", # Back Hall <-> Jail
		&"D4", # Jail <-> Front Hall
	])

	# No basement in Phase 1: the ground floor's own slab has nothing below it
	# to hole for. Only the stairwells punch through to the storey ABOVE, and
	# that hole lives in _upper()'s slab, not this one.


## §5. Landing A (SE, head of main stair), Master Bedroom (NE, cash), Landing B
## (NW, head of second stair), Study (SW, cash). Both cash rooms open onto
## both landings - two independent approaches, neither holdable alone.
func _upper() -> void:
	var top: float = UPPER + STOREY - SLAB
	# West outer: Study escape window (U4), toward the front of the house so it
	# clears stair B - the second flight runs up the inside of this wall from
	# z 1334 to 2030, and a window over it opens onto the staircase rather than
	# onto air. NEAR_MID puts it at z 530, well clear.
	_wall_x(WALL * 0.5, 0.0, HOUSE, UPPER, top, [
		_at(NEAR_MID, WINDOW), # U4 Study (SW) escape, one-way down
	] as Array[Vector2])
	# East outer: nothing passable. This face looks straight across the 500-unit
	# corridor at the other house - the closest, most exposed wall either house
	# has - so no escape route opens onto it (see U2 below).
	_wall_x(HOUSE - WALL * 0.5, 0.0, HOUSE, UPPER, top, [] as Array[Vector2])
	# South outer: nothing. The Study now escapes west (above), and giving one
	# room two exits would hand it the cheapest route twice over.
	_wall_z(WALL * 0.5, WALL, HOUSE - WALL, UPPER, top, [] as Array[Vector2])
	# North outer: Landing B's door onto the outside back staircase (P3-8),
	# over the back door. The Master Bedroom side of this wall stays blank.
	#
	# Master Bedroom escape window (U2), and this is the honest
	# answer rather than the one that sounded best.
	#
	# U2 HAS MOVED THREE TIMES and is back where the second move put it. The
	# history is worth keeping because two of the three were reasoned rather
	# than measured:
	#
	#   EAST, originally. Faces straight across the corridor; a raider was over
	#   the sill and home in seconds.
	#
	#   NORTH, on the reasoning that the houses sit diagonally. Better, but the
	#   run home was still only 5 legs against 20-23 out, which a player found
	#   and described as "the same easy monotonous route".
	#
	#   WEST, to put it on the furthest face. WRONG TWICE OVER, and the frame
	#   showed it: the west wall does not border the Master Bedroom at all - the
	#   bedroom is the NE quadrant and the west wall serves NW and SW - so the
	#   window opened out of the wrong room, over stair B's flight, which runs
	#   up the inside of that wall from z 1334 to 2030. It read as broken
	#   geometry because it was.
	#
	# THE BEDROOM HAS ONLY TWO EXTERIOR FACES, east and north, and both are
	# near: 1648 and 2097 from the other house's centre, against the study's
	# 3902 and 3681. There is no far wall to move the window to, so it is gone.
	#
	# THE NEAR CASH ROOM HAS NO DROP. Take its cash and you carry it back down
	# the stairs and out of a door, which is the long way and is the point - the
	# quick exit now belongs to the STUDY, the far room, so crossing the house
	# to reach it is a real decision rather than a formality. A one-way drop
	# that lands a raider nearly home was the whole complaint, and on this
	# quadrant every wall does that.
	#
	# The room still has TWO WAYS IN, which is what routes_required actually
	# checks: both landings open onto it. The window was never one of them - it
	# is a one-way drop and cannot be entered through - so removing it costs the
	# gate nothing, and the gate agrees.
	_wall_z(HOUSE - WALL * 0.5, WALL, HOUSE - WALL, UPPER, top, [
		_at(BACK_DOOR_X, DOOR), # U5 Landing B (NW) north, to the back staircase
	] as Array[Vector2])
	_doorway(&"window", false, NEAR_MID, WALL * 0.5, UPPER, WINDOW) # U4
	_doorway(&"outer", true, BACK_DOOR_X, HOUSE - WALL * 0.5, UPPER, DOOR) # U5
	_ring(UPPER, top, [
		&"D5", # Landing A <-> Master Bedroom
		&"D6", # Master Bedroom <-> Landing B
		&"D7", # Landing B <-> Study
		&"D8", # Study <-> Landing A
	])

	_slab_at(UPPER, Rect2(0.0, 0.0, HOUSE, HOUSE),
		[_stairwell(STAIR_A_X, STAIR_A_Z, 1.0, -1.0),
		_stairwell(STAIR_B_X, STAIR_B_Z, -1.0, 1.0)] as Array[Rect2], SLAB)
	# The roof. No holes: nothing goes up from the top floor.
	_slab_at(ROOF, Rect2(0.0, 0.0, HOUSE, HOUSE), [] as Array[Rect2], SLAB)

## The four internal doorways that make each floor a ring (§4, §5, §7 D1-D8).
##
## A ring rather than a chain is the whole reason a chase can circulate instead
## of ending in a corner. `tags` is unused by the geometry - it exists so the
## call site can read which D-number each doorway is, matching §7's schedule.
func _ring(level: float, top: float, _tags: Array[StringName]) -> void:
	_wall_x(SPLIT, WALL, HOUSE - WALL, level, top, [
		_at(FAR_MID, DOOR), # NW <-> NE / Landing B <-> Master Bedroom
		_at(NEAR_MID, DOOR), # SW <-> SE / Study <-> Landing A
	] as Array[Vector2])
	_wall_z(SPLIT, WALL, HOUSE - WALL, level, top, [
		_at(NEAR_MID, DOOR), # NW <-> SW / Back Hall <-> Jail, Landing B <-> Study
		_at(FAR_MID, DOOR), # NE <-> SE / Kitchen <-> Front Hall, Bedroom <-> Landing A
	] as Array[Vector2])
	for centre: float in [FAR_MID, NEAR_MID]:
		_doorway(&"interior", false, centre, SPLIT, level, DOOR)
		_doorway(&"interior", true, centre, SPLIT, level, DOOR)

## §2. One straight flight per stair, ten steps, no switchback. Both stairs
## climb ONE storey (ground -> upper) since Phase 1 has no basement.
##
## Stair A runs +z (north) from its base at the front door. Stair B runs -z
## (south) from its base at the back door - the mirror direction, so the base
## sits beside its own door rather than both stairs climbing the same way.
##
## Stair A hugs the EAST wall, so its open flank faces -x. Stair B hugs the
## WEST wall, so its open flank faces +x. That is a mirror, not a rotation,
## so it cannot be derived from `dir` and is passed as `open_side` for the
## stairwell void to grow the correct way (see _stairwell).
func _stairs() -> void:
	_straight_flight(STAIR_A_X, STAIR_A_Z, GROUND, 1.0) # main stair, +z
	_straight_flight(STAIR_B_X, STAIR_B_Z, GROUND, -1.0) # second stair, -z

## One storey of stairs: ten steps in a single flight, hugging a wall.
##
## `dir` is +1.0 or -1.0: the flight climbs from (x, z) toward increasing or
## decreasing z. The first riser sits STAIR_LANDING past `z` so the flight does
## not start flush against the doorway; step i's near edge is at
## z + dir * (STAIR_LANDING + RUN * i), so both stairs share one function
## despite climbing opposite ways.
##
## TREADS ARE TREADS, NOT COLUMNS. Each step is a slab one riser thick at its
## own height, not a solid block from floor level up - a solid block would
## make the flight a ceiling over whatever is beneath it. Phase 1 only stacks
## one storey per stair, so that failure mode (the three-storey build's
## stacked-stair collision) cannot recur here, but the shape stays correct
## regardless.
##
## SOLID UNDERNEATH. Floating treads leave walkable floor under the flight, so
## the fill puts stances there, a body walks under the stairs, and its head
## goes into the treads above - which is what "walking through the steps"
## actually is. Measured: 118 mid-flight stances had a standing body's head
## inside geometry, and the overlaps named TREADS, not the slab.
##
## The soffit under each tread removes them. It is the tread's own box
## extended down to the floor - same x, same z, same width, no separate
## object anywhere near a tread.
##
## THAT DISTINCTION WAS THE LESSON of five failed attempts to close this by
## adding a wall as well - every one of them broke the fill's stance
## connectivity, because a solid merely NEAR a tread shrinks the body-radius-
## grown footprint around the neighbouring stance column. There is no wall
## here; the open flank stays open.
##
## SOFFITS TOUCH, EDGE TO EDGE. Do not inset them, and in particular do not
## inset one to "make room" for the body-radius growth of its neighbour.
##
## The temptation is real, because the overlap it addresses is real: a body
## settling onto tread N sweeps straight down at tread N's own z, and tread
## N+1's soffit - immediately adjacent, one riser taller - grows by the body
## radius under any swept test, reaching backward across the seam into tread
## N's airspace. Pulling each soffit's near edge back by BODY does stop that,
## and a targeted probe confirms the specific segment unblocks.
##
## It was still wrong, twice over. Visually it is a comb: tread N's soffit is
## one riser SHORTER than tread N+1's, so it cannot cover the strip N+1 gave
## up, and the flight renders as a row of detached fins with daylight between
## them. And it fixed nothing - a six-minute bot match either side of the
## change produced bit-identical stall counts, same 307 at the same bucket,
## same digest. Whatever the bots are catching on, it is not this.
##
## The stall is a STEERING problem, not a geometry one: mid-climb the bot's
## move_intent flips from (0,0,1) to a pure lateral (-1,0,0) and the body
## wedges against the flank. Start at BotDirector._steer(), not here.
func _straight_flight(x: float, z: float, base: float, dir: float) -> void:
	for i: int in FLIGHT_STEPS:
		var top: float = base + STEP * float(i + 1)
		var near: float = z + dir * (STAIR_LANDING + RUN * float(i))
		var lo: float = minf(near, near + dir * RUN)
		_solid(AABB(Vector3(x, top - STEP, lo), Vector3(FLIGHT_W, STEP, RUN)))
		# Step 0 sits on the floor, so its soffit is zero-height and _blocker
		# drops it. Every other step gets the void beneath it filled.
		_solid(AABB(Vector3(x, base, lo), Vector3(FLIGHT_W, top - STEP - base, RUN)))

## The opening a flight needs in the floor above it.
##
## An earlier version cut only the top of the run - the theory being a
## climbing body's head only reaches the slab once it is far enough up the
## flight - and it produced exactly the failure a partial cut invites: the
## visible ceiling did not line up with where a body's head actually was,
## because the cut was derived from a per-step head-height calculation rather
## than from the flight's own geometry, and the two drifted. A player watching
## from outside saw the character clip through solid floor.
##
## The stair already owns its whole corner of the room - nothing else needs
## that ceiling - so the fix is to stop being clever and cut the WHOLE
## footprint, landing included, base to top. A void that is larger than
## strictly necessary is invisible; a void that is wrong by even one cell is
## not.
##
## GROWN BY A BODY RADIUS on every side a body can overhang. The fill puts a
## stance at a body's CENTRE, so a body standing on the outermost sliver of a
## tread has 20 units of itself hanging past the tread's edge. Cut the void to
## the flight's exact footprint and that overhang is inside the slab - which is
## precisely the "walking through the steps" a player sees, with the capsule
## sunk waist-deep at the top of the run.
##
## Grown on THREE sides, not four. The flight hugs an exterior wall along one
## long side, and a body cannot overhang into a wall that is already stopping
## it - growing there would push the void into the wall's own footprint and
## cut a slot through the building (measured: x reaches 2080 against an inner
## face at 2060). `open_side` is -1.0 when the open flank is at low x (stair A,
## hugging the east wall) and +1.0 when it is at high x (stair B, hugging the
## west wall).
##
## `dir` matches _straight_flight: the footprint runs from the base (at `z`)
## to the top of the flight, `STAIR_LANDING + FLIGHT_RUN` further along in
## whichever direction the stair climbs. Only the BASE end is grown along the
## run. PT2-1: the top end used to be grown too, which left a BODY-wide strip
## with no floor between the top tread and the upstairs slab - the gap a player
## saw. The top tread's top IS the slab's top (UPPER), so a body overhanging
## the top tread there stands on floor, not inside it; nothing needs the strip.
func _stairwell(x: float, z: float, dir: float, open_side: float) -> Rect2:
	var far: float = z + dir * (STAIR_LANDING + FLIGHT_RUN)
	var lo: float = minf(z, far) - (BODY if dir > 0.0 else 0.0)
	var hi: float = maxf(z, far) + (BODY if dir < 0.0 else 0.0)
	var from_x: float = x - (BODY if open_side < 0.0 else 0.0)
	var to_x: float = x + FLIGHT_W + (BODY if open_side > 0.0 else 0.0)
	return Rect2(from_x, lo, to_x - from_x, hi - lo)

## An opening centred on `centre`, `width` across.
func _at(centre: float, width: float) -> Vector2:
	return Vector2(centre - width * 0.5, centre + width * 0.5)

# ---- placing it twice (§9) ----

## `turned` rotates the house 180 degrees about the middle of the lot, so the
## two fronts face away from each other and the layout is identical for both
## teams without mirroring - mirroring in x once produced two houses facing
## the same way (§9).
func _stamp(turned: bool, team: StringName, side: String) -> void:
	for box: AABB in _solids:
		_blocker(_place(box, turned))
	for box: AABB in _furniture:
		_blocker(_place(box, turned), "blocker_furniture")
	# Drawn pieces. The half turn turns every piece's facing with it.
	for i: int in _props.size():
		var prop: Dictionary = _props[i]
		var box: AABB = prop["box"]
		var placed: AABB = _place(box, turned)
		var marker: Marker3D = Marker3D.new()
		marker.name = "prop_%s_%d" % [side, i]
		marker.position = placed.position + placed.size * 0.5
		marker.set_meta(&"model", prop["model"])
		marker.set_meta(&"box", placed)
		marker.set_meta(&"yaw_deg", fmod(float(prop["face"]) + (180.0 if turned else 0.0), 360.0))
		marker.set_meta(&"fit", prop["fit"])
		if prop.get("wall", false):
			marker.set_meta(&"wall", true)
		# A yard prop's drawing depends on whose yard it is (P3-8); so does a
		# cash room's family dressing (PT6-13).
		if prop.get("yard", false) or prop.get("family", false):
			marker.set_meta(&"family", team)
		_root.add_child(marker)
	# PT19-3: the openings (LevelDef.doorways), data for the art only.
	for i: int in _doorways.size():
		var opening: Marker3D = Marker3D.new()
		var placed_opening: AABB = _place(_doorways[i], turned)
		opening.name = "doorway_%s_%d" % [side, i]
		opening.position = placed_opening.get_center()
		opening.set_meta(&"box", placed_opening)
		opening.set_meta(&"kind", _doorway_kinds[i])
		_root.add_child(opening)

	# §3 vertical stacking. Both floors share the same four quadrants.
	var rooms: Array[Array] = [
		# id, role, x, z, y
		[&"front_hall", ZoneDef.Role.HOME, MID_HIGH, LOW, GROUND],
		[&"kitchen", ZoneDef.Role.HOME, MID_HIGH, MID_HIGH, GROUND],
		[&"back_hall", ZoneDef.Role.HOME, LOW, MID_HIGH, GROUND],
		[&"jail", ZoneDef.Role.JAIL, LOW, LOW, GROUND],
		[&"landing_a", ZoneDef.Role.HOME, MID_HIGH, LOW, UPPER],
		[&"bedroom", ZoneDef.Role.CASH_ROOM, MID_HIGH, MID_HIGH, UPPER],
		[&"landing_b", ZoneDef.Role.HOME, LOW, MID_HIGH, UPPER],
		[&"study", ZoneDef.Role.CASH_ROOM, LOW, LOW, UPPER],
	]
	for room: Array in rooms:
		_zone(StringName("%s_%s" % [room[0], side]), room[1], team, 1,
			_place(AABB(Vector3(room[2], room[4], room[3]),
				Vector3(QUAD, STOREY, QUAD)), turned), false)

	# §9 / PT4-2: spawns in one row on the team's own front lawn.
	for i: int in SPAWN_LOCAL.size():
		_marker("spawn_%s_%d" % [team, i], _place_point(Vector3(
			SPAWN_LOCAL[i].x, GROUND + BODY, SPAWN_LOCAL[i].y), turned))

	# §5/§9: cash split randomly each round between Master Bedroom and Study.
	# Both rooms carry markers; which ones are live is a spawn rule, not
	# geometry. Two markers per room, spaced across its floor.
	for i: int in 2:
		_marker("cash_%s_%d" % [team, i], _place_point(Vector3(
			MID_HIGH + 250.0 + 400.0 * float(i), UPPER + BODY, FAR_MID), turned))
	for i: int in 2:
		_marker("cash_%s_%d" % [team, i + 2], _place_point(Vector3(
			LOW + 250.0 + 400.0 * float(i), UPPER + BODY, NEAR_MID), turned))

## House-local to lot coordinates.
##
## The turn is ONE rotation about the middle of the lot, so it is applied to
## the unrotated placement rather than to a second origin: `LOT - (A + local) -
## size`. Feeding House B's own origin in and THEN negating applies the offset
## twice. House B's origin is not an input - it falls out of the arithmetic.
func _place(box: AABB, turned: bool) -> AABB:
	var x: float = HOUSE_A_X + box.position.x
	var z: float = HOUSE_A_Z + box.position.z
	if turned:
		x = LOT_W - x - box.size.x
		z = LOT_D - z - box.size.z
	return AABB(Vector3(x, box.position.y, z), box.size)

## A house-local POINT in lot coordinates. Not a one-unit box's corner: that
## turns onto the opposite corner, which put every House B marker one unit off
## its twin (found by tools/symmetry_probe.gd).
func _place_point(local: Vector3, turned: bool) -> Vector3:
	return _place(AABB(local, Vector3.ZERO), turned).position

## §9 territory, as changed by P3-8: the boundary fence on the lot's x midline
## is the line. Each family owns everything on its side of it, house and yard;
## there is no neutral ground (the old 400-unit yards and the NEUTRAL `lot`
## zone under them are gone). A defender may seize an intruder anywhere on its
## own side; nobody is seized on their own side.
func _outdoors() -> void:
	var high: float = LOT_H - GROUND
	var midline: float = LOT_W * 0.5
	for turned: bool in [false, true]:
		var from_x: float = midline if turned else -GARDEN_EXTRA
		# Priority 0: the yard WRAPS the house, so every room overlaps it.
		# Rooms win, and the yard is only what is left over outside them. The
		# two yards touch on the midline and do not overlap. PT20-4: each runs
		# out to its own garden edge.
		_zone(&"yard_b" if turned else &"yard_a", ZoneDef.Role.HOME,
			&"team_b" if turned else &"team_a", 0,
			AABB(Vector3(from_x, GROUND, 0.0), Vector3(midline + GARDEN_EXTRA, high, LOT_D)), true)
	_fence(midline)

## The boundary fence: solid along the midline except the main gate in the
## middle and a small crossing CROSSING_IN from each end. Named as furniture
## (`blocker_furniture_*`) so the shell does not draw it as a brick wall;
## ExteriorBuilder draws it as a timber fence from these boxes.
func _fence(midline: float) -> void:
	var middle: float = LOT_D * 0.5
	var gaps: Array[Vector2] = [
		_at(CROSSING_IN, CROSSING),
		_at(middle, GATE),
		_at(LOT_D - CROSSING_IN, CROSSING),
	]
	var cursor: float = 0.0
	for gap: Vector2 in gaps:
		_fence_panel(midline, cursor, gap.x)
		cursor = gap.y
	_fence_panel(midline, cursor, LOT_D)

func _fence_panel(midline: float, from_z: float, to_z: float) -> void:
	_blocker(AABB(Vector3(midline - FENCE_THICK * 0.5, GROUND, from_z),
		Vector3(FENCE_THICK, FENCE_HEIGHT, to_z - from_z)), "blocker_furniture_fence")

# ---- primitives ----

func _wall_x(x: float, from: float, to: float, base: float, top: float,
		gaps: Array[Vector2]) -> void:
	for piece: Vector4 in _panels(from, to, base, top, gaps):
		_solid(AABB(Vector3(x - WALL * 0.5, piece.z, piece.x),
			Vector3(WALL, piece.w - piece.z, piece.y - piece.x)))

func _wall_z(z: float, from: float, to: float, base: float, top: float,
		gaps: Array[Vector2]) -> void:
	for piece: Vector4 in _panels(from, to, base, top, gaps):
		_solid(AABB(Vector3(piece.x, piece.z, z - WALL * 0.5),
			Vector3(piece.y - piece.x, piece.w - piece.z, WALL)))

## A wall as the parts of it that are still there. A doorway is an ABSENCE (§2).
func _panels(from: float, to: float, base: float, top: float,
		gaps: Array[Vector2]) -> Array[Vector4]:
	var pieces: Array[Vector4] = []
	var ordered: Array[Vector2] = gaps.duplicate()
	ordered.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor: float = from
	for raw: Vector2 in ordered:
		# Clamped to the wall's own extent, so an opening near a corner cannot
		# run its lintel out past the end and into the wall round it.
		var gap: Vector2 = Vector2(maxf(raw.x, from), minf(raw.y, to))
		if gap.y <= gap.x:
			continue
		if gap.x > cursor:
			pieces.append(Vector4(cursor, gap.x, base, top))
		if base + HEAD < top:
			pieces.append(Vector4(gap.x, gap.y, base + HEAD, top))
		cursor = maxf(cursor, gap.y)
	if cursor < to:
		pieces.append(Vector4(cursor, to, base, top))
	return pieces

## A floor with holes in it, cut on the holes' own edges and merged back along x.
func _slab_at(top: float, area: Rect2, holes: Array[Rect2], thick: float) -> void:
	var xs: Array[float] = [area.position.x, area.end.x]
	var zs: Array[float] = [area.position.y, area.end.y]
	for hole: Rect2 in holes:
		xs.append_array([hole.position.x, hole.end.x])
		zs.append_array([hole.position.y, hole.end.y])
	xs.sort()
	zs.sort()
	for zi: int in zs.size() - 1:
		if zs[zi + 1] - zs[zi] < 0.5:
			continue
		var run_from: float = -1.0
		var run_to: float = -1.0
		for xi: int in xs.size() - 1:
			if xs[xi + 1] - xs[xi] < 0.5:
				continue
			var centre: Vector2 = Vector2(
				(xs[xi] + xs[xi + 1]) * 0.5, (zs[zi] + zs[zi + 1]) * 0.5)
			var open: bool = false
			for hole: Rect2 in holes:
				if hole.has_point(centre):
					open = true
					break
			if open:
				_slab_piece(top, run_from, run_to, zs[zi], zs[zi + 1], thick)
				run_from = -1.0
				continue
			if run_from < 0.0:
				run_from = xs[xi]
			run_to = xs[xi + 1]
		_slab_piece(top, run_from, run_to, zs[zi], zs[zi + 1], thick)

## `from` of -1 means "no run is open" - a sentinel, not a coordinate. The lot
## slab legitimately starts at x=0, so the test has to be for the sentinel
## itself rather than for any negative number.
func _slab_piece(top: float, from: float, to: float, z0: float, z1: float,
		thick: float) -> void:
	if from < -0.5 or to - from < 0.5:
		return
	_solid(AABB(Vector3(from, top - thick, z0), Vector3(to - from, thick, z1 - z0)))

func _solid(box: AABB) -> void:
	if _terrain_slab:
		_blocker(box.abs())
		return
	_solids.append(box.abs())

# ---- scene ----

func _own(node: Node) -> void:
	for child: Node in node.get_children():
		child.owner = _root
		_own(child)

func _box(node_name: String, at: Vector3, size: Vector3) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	_root.add_child(node)
	return node

func _blocker(box: AABB, prefix: String = "blocker") -> void:
	if box.size.x < 0.5 or box.size.y < 0.5 or box.size.z < 0.5:
		return
	_count += 1
	_box("%s_%d" % [prefix, _count], box.position + box.size * 0.5, box.size)

func _zone(id: StringName, role: ZoneDef.Role, team: StringName, priority: int,
		bounds: AABB, outdoor: bool) -> void:
	var node: BlockoutZone = BlockoutZone.new()
	node.name = "zone_%s" % id
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = bounds.size
	node.mesh = mesh
	node.position = bounds.position + bounds.size * 0.5
	node.zone_id = id
	node.role = role
	node.owner_team = team
	node.priority = priority
	node.outdoor = outdoor
	_root.add_child(node)

func _marker(node_name: String, at: Vector3) -> void:
	var node: Marker3D = Marker3D.new()
	node.name = node_name
	node.position = at
	_root.add_child(node)
