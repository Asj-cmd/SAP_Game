class_name ExteriorBuilder
extends RefCounted
## What surrounds the two houses (PLAN P3-4, P3-7): the lot's own ground and
## fences, and the hedges and trees that shut it in.
##
## Presentation only. Nothing here has collision or is read by a rule. Inside
## the lot it draws only FLAT things (gravel, paths, soil) a body walks over;
## everything with height stands on or outside the level's bounds, where no
## body can go, so nothing drawn can be walked through or bumped into.
##
## THE PLACE (P3-7: the two houses stand alone, no other house anywhere). The
## lot lies between two short streets. House A fronts the south street, House B
## the north one (it is A turned half a circle), so the exterior is built once
## per side in a FRAME (along the lot edge, up, outward) and the opposite side
## is the same thing in the turned frame: point symmetry holds by construction,
## and neither team gets a landmark the other lacks.
##
## - Street sides (the lot edges the houses' fronts face): black railings on a
##   brick plinth between brick piers, a gate where a front door's path meets
##   it; then pavement, road, far pavement and a tall hedge. Each street is a
##   dead end: shut by the garden hedge at one end, at the other it runs out
##   through a gap in the hedge, down a short hedged lane into the trees.
##   PT9-6: three parked cars (Kenney car kit, CC0) and the street furniture
##   (two lamps, a mailbox, two wheelie bins, a hydrant, a street sign) on each,
##   all outside the lot (`_street_dressing`, the `street` group).
## - Garden sides: a close-board timber fence seen from its rail side, a tall
##   hedge right behind it (cut away for a camera backed out through it, like
##   the fence).
## - Beyond every hedge, a belt of trees whose crowns show over it.
## - Inside the lot: gravel on the neutral ground (the lot outside both yards),
##   a paved edge where gravel meets lawn, stepping stones down the line where
##   the two yards meet, a path from each front door to its gate, a paved apron
##   at every other ground-floor door, a soil border along the timber fences.
##
## Both fences are `fence_height` tall because the bounds stop a body there
## (WORLD_AUTHORING §12: what blocks must look tall). The camera's arm does NOT
## stop there, so the fence uses `fence_cutaway.gdshader`: a side is not drawn
## for a camera standing just outside it.
##
## Merged into three meshes (ground / solids / fence), a surface per material.

const CUTAWAY: Shader = preload("res://game/art/fence_cutaway.gdshader")
const FRINGE: Shader = preload("res://game/art/hedge_fringe.gdshader")

## Box faces, as a mask for `_box`.
const F_ALONG_LO: int = 1
const F_ALONG_HI: int = 2
const F_DOWN: int = 4
const F_UP: int = 8
const F_IN: int = 16
const F_OUT: int = 32
const F_SIDES: int = F_ALONG_LO | F_ALONG_HI | F_IN | F_OUT
const F_ALL: int = F_SIDES | F_UP | F_DOWN
const F_NO_BOTTOM: int = F_SIDES | F_UP

## Flat finishes inside the lot, above the lawn box. The indoor ground floor
## lies at 1.2. A yard's lawn patch on the ground is not drawn over the lot lawn
## (it would be the same lawn 0.3 higher); the ground box's own flat top is
## drawn 3 below and the horizon plane 1.5 below (PT11-3).
const GRAVEL_LIFT: float = 0.6
const LAWN_LIFT: float = 0.3
const PAVING_LIFT: float = 0.9
## How far the open end of a street runs past the lot, down its lane.
const STREET_EXIT: float = 2800.0
const PAVEMENT_WIDTH: float = 220.0
const PAVEMENT_RISE: float = 12.0
const ROAD_WIDTH: float = 700.0
const ROAD_LIFT: float = 2.0
## The enclosing hedges (P3-7): this tall (well over the 210 fence, under the
## tree crowns), this deep, and this far out from the timber fence's line.
const HEDGE_HEIGHT: float = 380.0
const HEDGE_DEPTH: float = 160.0
const HEDGE_IN: float = 30.0
## The tree belts start this far out: past the garden hedge, and past the far
## street hedge. Both clear every camera the views stand outside the lot
## (`ext_a_west` 900 out, `approach_from_south` 2500 out at 700 up).
const BELT_GARDEN: float = 1450.0
const BELT_STREET: float = 2950.0
## Trees are merged per square of this many units (P3-6), not into `solid`.
const TREE_CELL: float = 2400.0

## A lot edge: where it starts, which way it runs, and which way is out.
class Frame:
	var origin: Vector3
	var dir: Vector3
	var out: Vector3
	var length: float
	func at(along: float, up: float, outward: float) -> Vector3:
		return origin + dir * along + Vector3.UP * up + out * outward

var _theme: ArtTheme
var _level: MatchLevel
var _lot: Rect2
var _ground: float
var _yards: Array[Rect2] = []
var _houses: Array[Rect2] = []
var _pits: Array[Rect2] = []
## group -> material key -> SurfaceTool
var _tools: Dictionary[StringName, Dictionary] = {}
var _materials: Dictionary[StringName, Material] = {}
## The outward direction written into UV2 for the fence group.
var _cut: Vector2 = Vector2.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _noise: FastNoiseLite = FastNoiseLite.new()
var _sphere_points: PackedVector3Array = PackedVector3Array()
var _sphere_faces: PackedInt32Array = PackedInt32Array()
## Gates in the south and the north railings, as (centre along the side, width).
var _gates_south: Array[Vector2] = []
var _gates_north: Array[Vector2] = []
## Models drawn as their own instances, not merged (`_add_single`).
var _singles: Array[Node3D] = []

## The exterior for `level`; `ground_y` is the top of the lot's ground box.
static func build(level: MatchLevel, theme: ArtTheme, ground_y: float) -> Array[Node3D]:
	var builder: ExteriorBuilder = ExteriorBuilder.new()
	return builder._build(level, theme, ground_y)

func _build(level: MatchLevel, theme: ArtTheme, ground_y: float) -> Array[Node3D]:
	_level = level
	_theme = theme
	_ground = ground_y
	var bounds: AABB = level.collision.bounds
	_lot = Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_noise.seed = 4
	_find_yards_and_houses()

	# The four sides. South and west are built; north and east are their twins
	# in the frame turned half a circle about the middle of the lot.
	var south: Frame = _frame(Vector3(_lot.position.x, _ground, _lot.position.y),
		Vector3.RIGHT, Vector3.FORWARD, _lot.size.x)
	var north: Frame = _frame(Vector3(_lot.end.x, _ground, _lot.end.y),
		Vector3.LEFT, Vector3.BACK, _lot.size.x)
	var west: Frame = _frame(Vector3(_lot.position.x, _ground, _lot.end.y),
		Vector3.FORWARD, Vector3.LEFT, _lot.size.y)
	var east: Frame = _frame(Vector3(_lot.end.x, _ground, _lot.position.y),
		Vector3.BACK, Vector3.RIGHT, _lot.size.y)

	_lot_ground(south, north)
	_patios()
	_middle_fence()
	_house_beds()
	var streets: Array[Frame] = [south, north]
	for i: int in streets.size():
		_rng.seed = 71
		_railings(streets[i], _gates_south if i == 0 else _gates_north)
		_street(streets[i])
		_street_dressing(streets[i], _gates_south if i == 0 else _gates_north, i)
	var gardens: Array[Frame] = [west, east]
	for garden: Frame in gardens:
		_rng.seed = 72
		_timber_fence(garden)
		_garden_hedge(garden)
	_place_fringe()
	return _commit()

static func _frame(origin: Vector3, dir: Vector3, out: Vector3, length: float) -> Frame:
	var frame: Frame = Frame.new()
	frame.origin = origin
	frame.dir = dir
	frame.out = out
	frame.length = length
	return frame

func _find_yards_and_houses() -> void:
	var by_team: Dictionary[StringName, Rect2] = {}
	for zone: ZoneDef in _level.zones:
		var flat: Rect2 = Rect2(zone.bounds.position.x, zone.bounds.position.z,
			zone.bounds.size.x, zone.bounds.size.z)
		if zone.owner_team == &"":
			continue
		if zone.outdoor and zone.bounds.position.y < _ground - 1.0:
			# PT29-3: an open pit in a yard (the suburban cellar steps): no lawn over it.
			_pits.append(flat)
		elif zone.outdoor:
			_yards.append(flat.intersection(_lot))
		elif by_team.has(zone.owner_team):
			by_team[zone.owner_team] = by_team[zone.owner_team].merge(flat)
		else:
			by_team[zone.owner_team] = flat
	var teams: Array[StringName] = by_team.keys()
	teams.sort()
	for team: StringName in teams:
		# The rooms' union grown by a wall (build_house WALL 30).
		_houses.append(by_team[team].grow(30.0))

# ---- inside the lot: flat finishes only ----

func _lot_ground(south: Frame, north: Frame) -> void:
	# The yards' own lawn under the whole lot, below the yard patches. The
	# patches follow the walkable floor, so they have a hole round everything
	# standing in a yard (yard props, the back stairs, P3-8); without this the
	# plain lawn-coloured ground box showed through as a pale outline.
	var green: Array[Rect2] = [_lot]
	for pit: Rect2 in _pits + RoomArt.ways_down(_level):
		var round: Array[Rect2] = []
		for piece: Rect2 in green:
			round.append_array(_minus(piece, pit))
		green = round
	for piece: Rect2 in green:
		_flat(&"yard", piece, LAWN_LIFT)
	# PT29-3: the suburban map says where its paths run (RoomArt.PAVING).
	var paving: Array[Dictionary] = RoomArt.paving(_level)
	for path: Dictionary in paving:
		var at: Rect2 = path["rect"]
		_flat(path["key"], at, path["lift"])
		if path.get("gate", false):
			var side: Frame = south if at.position.y < _lot.get_center().y else north
			var along: float = (Vector3(at.get_center().x, _ground, 0.0) - side.origin).dot(side.dir)
			(_gates_south if side == south else _gates_north).append(Vector2(along, at.size.x))
	# Gravel on the neutral ground: the lot less both yards (none since P3-8).
	var open: Array[Rect2] = [_lot]
	for yard: Rect2 in _yards:
		var left: Array[Rect2] = []
		for piece: Rect2 in open:
			left.append_array(_minus(piece, yard))
		open = left
	for piece: Rect2 in open:
		_flat(&"gravel", piece, GRAVEL_LIFT)

	# Along every yard edge inside the lot: a paved edge against gravel,
	# stepping stones against the other yard.
	for yard: Rect2 in _yards:
		for edge: int in 4:
			_yard_edge(yard, edge)

	# Doors: a path from each street-facing door to a gate, an apron elsewhere.
	for house: Rect2 in _houses if paving.is_empty() else ([] as Array[Rect2]):
		var to_south: float = house.position.y - _lot.position.y
		var to_north: float = _lot.end.y - house.end.y
		var street_face: int = 0 if to_south <= to_north else 1
		for face: int in 4:
			for opening: Vector2 in _openings(house, face):
				var from: float = opening.x
				var to: float = opening.y
				if face == street_face:
					var z0: float = _lot.position.y if face == 0 else house.end.y
					var z1: float = house.position.y if face == 0 else _lot.end.y
					_flat(&"pavement", Rect2(from, z0, to - from, z1 - z0), PAVING_LIFT)
					var middle: float = (from + to) * 0.5
					var side: Frame = south if face == 0 else north
					var along: float = (Vector3(middle, _ground, 0.0) - side.origin).dot(side.dir)
					if face == 0:
						_gates_south.append(Vector2(along, to - from))
					else:
						_gates_north.append(Vector2(along, to - from))
				else:
					_flat(&"pavement", _apron(house, face, from - 30.0, to + 30.0, 150.0), PAVING_LIFT)

	# A soil border inside each yard along the lot's two garden sides, planted
	# with shrubs (PT21-5: Poly Haven models in the old blobs' spots).
	for yard: Rect2 in _yards:
		for x_edge: float in [_lot.position.x, _lot.end.x]:
			var inward: float = 1.0 if is_equal_approx(x_edge, _lot.position.x) else -1.0
			if not (is_equal_approx(yard.position.x, x_edge) or is_equal_approx(yard.end.x, x_edge)):
				continue
			var x0: float = minf(x_edge, x_edge + inward * 46.0)
			_flat(&"soil", Rect2(x0, yard.position.y, 46.0, yard.size.y), PAVING_LIFT)
			_fence_shrubs(x_edge, inward, yard)

## PT21-5 (REVIEW): the shrubs along a soil border: a shrub_03 (Poly Haven, CC0)
## in every spot the P3-4 blobs stood (40 in from the yard's end, then every
## 55-95), at FENCE_SHRUB_SCALE of its base size, turned any way, and at about
## half of them (UNDERPLANT_SHARE) a shrub_sorrel_01 at its foot, a little along
## and out toward the lawn (the sorrel is a flat 6 cm rosette: alone it read as
## an empty spot). The walk starts at the yard's west-edge end
## for a west border and at the opposite end for an east one, from the same seed,
## and the turn is taken from the inward direction, so the other house's border
## is this one turned half a circle. ~95 shrubs merged whole would be ~90k
## triangles, so a border is merged in SHRUB_CHUNK lengths, each twice: cut to
## FENCE_SHRUBS' near count and drawn to SHRUB_NEAR, and cut to its far count and
## drawn from there to SHRUB_FAR (a group's mesh is built about the chunk's
## middle, `_group_origin`, so its range is measured from there). Without the
## models, the old lumpy blobs.
const FENCE_SHRUBS: Array[Array] = [
	# [path, base scale, near triangles, far triangles]: the shrub, the underplant
	["res://art/props/polyhaven/shrub_03.glb", 2.8, 533, 94],
	["res://art/props/polyhaven/shrub_sorrel_01.glb", 3.6, 625, 160],
]
## PT22-5: sizes 0.6-1.4 (were 0.7-1.3), a lean of up to SHRUB_TILT degrees,
## height 0.82-1.2 of the width, and the spacing 45-105 (was 55-95).
const FENCE_SHRUB_SCALE: Vector2 = Vector2(0.6, 1.4)
const UNDERPLANT_SCALE: Vector2 = Vector2(0.7, 1.3)
const UNDERPLANT_SHARE: float = 0.6
const SHRUB_TILT: float = 8.0
const SHRUB_SPACING: Vector2 = Vector2(45.0, 105.0)
const SHRUB_CLUMP_SHARE: float = 0.5
const SHRUB_CHUNK: float = 400.0
const SHRUB_NEAR: float = 1200.0
const SHRUB_FAR: float = 4500.0
var _shrub_borders: int = 0
var _shrubs_placed: int = 0
var _group_origin: Dictionary[StringName, Vector3] = {}
func _fence_shrubs(x_edge: float, inward: float, yard: Rect2) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 73
	var walked: float = 40.0
	while walked < yard.size.y - 30.0:
		var z: float = yard.position.y + walked if inward > 0.0 else yard.end.y - walked
		var spot: Vector3 = Vector3(x_edge + inward * rng.randf_range(16.0, 30.0), _ground + LAWN_LIFT, z)
		var grow: float = rng.randf_range(FENCE_SHRUB_SCALE.x, FENCE_SHRUB_SCALE.y)
		var yaw: float = rng.randf() * TAU + (0.0 if inward > 0.0 else PI)
		# PT22-5: each shrub also leans a little (any way, up to SHRUB_TILT) and
		# is a little taller or squatter than wide, so no two neighbours match.
		var tilt_axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var tilt: Basis = Basis(tilt_axis, deg_to_rad(rng.randf_range(-SHRUB_TILT, SHRUB_TILT)))
		var stretch: Vector3 = Vector3(1.0, rng.randf_range(0.82, 1.2), 1.0)
		# The underplant's draws are taken whether it is planted or not, so the
		# walk's spacing never depends on the share.
		var under: bool = rng.randf() < UNDERPLANT_SHARE
		var under_grow: float = rng.randf_range(UNDERPLANT_SCALE.x, UNDERPLANT_SCALE.y)
		var under_yaw: float = rng.randf() * TAU + (0.0 if inward > 0.0 else PI)
		var under_along: float = rng.randf_range(12.0, 28.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var under_spot: Vector3 = Vector3(spot.x + inward * rng.randf_range(4.0, 10.0), spot.y, spot.z + under_along * inward)
		# PT22-5: at about half the spots a second, smaller shrub_03 beside the
		# first, turned another way, so the plant reads as a clump; near cut only
		# (beyond SHRUB_NEAR one plant reads the same).
		var twin: bool = rng.randf() < SHRUB_CLUMP_SHARE
		var twin_basis: Basis = Basis(Vector3.UP, rng.randf() * TAU + (0.0 if inward > 0.0 else PI)) \
			* Basis(Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), deg_to_rad(rng.randf_range(-SHRUB_TILT, SHRUB_TILT))) \
			* Basis.from_scale(Vector3.ONE * float(FENCE_SHRUBS[0][1]) * grow * rng.randf_range(0.55, 0.85))
		var twin_spot: Vector3 = Vector3(spot.x + inward * rng.randf_range(-4.0, 6.0), spot.y,
			spot.z + rng.randf_range(14.0, 26.0) * (1.0 if rng.randf() < 0.5 else -1.0) * inward)
		var chunk: int = floori(walked / SHRUB_CHUNK)
		var middle: float = (float(chunk) + 0.5) * SHRUB_CHUNK
		var origin: Vector3 = Vector3(x_edge + inward * 23.0, _ground,
			yard.position.y + middle if inward > 0.0 else yard.end.y - middle)
		var placed: bool = false
		for far: int in 2:
			var group: StringName = StringName("%s_%d_%d" % ["shrubsfar" if far == 1 else "shrubs", _shrub_borders, chunk])
			_group_origin[group] = origin
			var shrub: Array = FENCE_SHRUBS[0]
			var turn: Basis = Basis(Vector3.UP, yaw) * tilt * Basis.from_scale(stretch * float(shrub[1]) * grow)
			placed = _append_textured(group, shrub[0], Transform3D(turn, spot - origin), shrub[2 + far])
			if placed and twin and far == 0:
				_append_textured(group, shrub[0], Transform3D(twin_basis, twin_spot - origin), shrub[2])
			if placed and under:
				var plant: Array = FENCE_SHRUBS[1]
				var low: Basis = Basis(Vector3.UP, under_yaw) * Basis.from_scale(Vector3.ONE * float(plant[1]) * under_grow)
				_append_textured(group, plant[0], Transform3D(low, under_spot - origin), plant[2 + far])
		if not placed:
			var size: float = rng.randf_range(11.0, 19.0)
			_blob(&"solid", &"crown", spot + Vector3.UP * size * 0.25, Vector3(size, size * 0.8, size),
				Vector3.ZERO, 1, rng.randf_range(0.85, 1.05))
		_shrubs_placed += 1
		walked += rng.randf_range(SHRUB_SPACING.x, SHRUB_SPACING.y)
	_shrub_borders += 1

## PT20-4: the back patios under the study windows (build_house `_patio`, one
## flat `patio` prop per house, its box the patio, its height the slabs' rise).
## Paving slabs inset in a border of kerb stones whose outer faces are the one
## step down to the lawn. Drawn only: the sim's ground stays flat.
const PATIO_BORDER: float = 14.0
func _patios() -> void:
	if _level.level == null:
		return
	for placement: PropPlacement in _level.level.props:
		if placement.model != FurnitureDresser.PATIO:
			continue
		var box: AABB = placement.box
		var rise: float = box.size.y
		var f: Frame = _frame(box.position, Vector3.RIGHT, Vector3.BACK, box.size.x)
		var a1: float = box.size.x
		var o1: float = box.size.z
		var b: float = PATIO_BORDER
		# The border: the step's faces all round and a strip of top on each side.
		_box(f, &"ground", &"patio_edge", 0.0, a1, 0.0, rise, 0.0, o1, F_SIDES)
		_box(f, &"ground", &"patio_edge", 0.0, a1, 0.0, rise, 0.0, b, F_UP)
		_box(f, &"ground", &"patio_edge", 0.0, a1, 0.0, rise, o1 - b, o1, F_UP)
		_box(f, &"ground", &"patio_edge", 0.0, b, 0.0, rise, b, o1 - b, F_UP)
		_box(f, &"ground", &"patio_edge", a1 - b, a1, 0.0, rise, b, o1 - b, F_UP)
		# The slabs (warm sandstone, theme `patio`), a hair lower than the border
		# so the two never fight.
		_box(f, &"ground", &"patio", b, a1 - b, 0.0, rise - 0.3, b, o1 - b, F_UP)
	_balconies()

## PT21-4 (REVIEW): the study's balcony (build_house `_balcony`). Its blocker is
## a full column from the lawn to the study floor; drawn, it is a stone slab
## BALCONY_SLAB thick on dark steel brackets, over a raised planting bed (a low
## brick kerb round soil; the shrubs in it are props) that fills the column's
## foot, so the space under the slab reads as a bed nobody walks into. The
## railings (`railing` props, one per run) are slim dark steel: posts, a top and
## a bottom rail, balusters. Everything is in `solid` (it casts shadows).
const BALCONY_SLAB: float = 20.0
const BED_KERB: float = 32.0
const BED_KERB_THICK: float = 12.0
const BED_SOIL: float = 24.0
const BRACKET_DROP: float = 110.0
const RAIL_POST: float = 2.6
const RAIL_BAR: float = 0.9
const RAIL_EVERY: float = 11.0
func _balconies() -> void:
	for placement: PropPlacement in _level.level.props:
		if placement.model == FurnitureDresser.RAILING:
			_railing(placement.box)
			continue
		if placement.model != FurnitureDresser.BALCONY:
			continue
		var box: AABB = placement.box
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(placement.yaw_deg)).round()
		var thin: int = 0 if absf(out.x) > 0.5 else 2
		var along: int = 2 - thin
		# A frame from the wall's face at the low end of the run, outward.
		var origin: Vector3 = Vector3.ZERO
		origin[thin] = box.end[thin] if out[thin] < 0.0 else box.position[thin]
		origin[along] = box.position[along]
		var dir: Vector3 = Vector3.ZERO
		dir[along] = 1.0
		var f: Frame = _frame(origin, dir, out, box.size[along])
		var length: float = box.size[along]
		var depth: float = box.size[thin]
		var floor_y: float = box.end.y
		var g: float = box.position.y
		# The slab: stone on top, its edges a darker stone.
		_box(f, &"solid", &"patio", 0.0, length, floor_y - BALCONY_SLAB, floor_y, 0.0, depth, F_UP)
		_box(f, &"solid", &"patio_edge", 0.0, length, floor_y - BALCONY_SLAB, floor_y, 0.0, depth,
			F_DOWN | F_OUT | F_ALONG_LO | F_ALONG_HI)
		# Brackets: a plate on the wall, an arm under the slab, a strut between.
		var steel: Color = street_colour(_theme, &"street_metal")
		for at: float in [55.0, length * 0.5, length - 55.0]:
			_box(f, &"solid", &"fence_steel", at - 4.0, at + 4.0, floor_y - BALCONY_SLAB - BRACKET_DROP,
				floor_y - BALCONY_SLAB, 0.0, 2.0, F_SIDES | F_DOWN)
			_box(f, &"solid", &"fence_steel", at - 3.0, at + 3.0, floor_y - BALCONY_SLAB - 8.0,
				floor_y - BALCONY_SLAB, 0.0, depth - 12.0, F_SIDES | F_DOWN)
			_strut(f.at(at, floor_y - BALCONY_SLAB - BRACKET_DROP + 10.0, 2.0),
				f.at(at, floor_y - BALCONY_SLAB - 6.0, depth - 30.0), 2.4, steel)
		# The bed: a brick kerb on three sides (the wall is the fourth), soil in it.
		_box(f, &"solid", &"brick", 0.0, length, g, g + BED_KERB, depth - BED_KERB_THICK, depth,
			F_OUT | F_IN | F_ALONG_LO | F_ALONG_HI)
		_box(f, &"solid", &"brick", 0.0, BED_KERB_THICK, g, g + BED_KERB, 0.0, depth - BED_KERB_THICK,
			F_ALONG_LO | F_ALONG_HI)
		_box(f, &"solid", &"brick", length - BED_KERB_THICK, length, g, g + BED_KERB, 0.0,
			depth - BED_KERB_THICK, F_ALONG_LO | F_ALONG_HI)
		_box(f, &"solid", &"cap", -1.0, length + 1.0, g + BED_KERB, g + BED_KERB + 3.0, depth - BED_KERB_THICK - 1.0,
			depth + 1.0, F_ALL)
		_box(f, &"solid", &"cap", -1.0, BED_KERB_THICK + 1.0, g + BED_KERB, g + BED_KERB + 3.0, 0.0,
			depth - BED_KERB_THICK - 1.0, F_UP | F_ALONG_LO | F_ALONG_HI)
		_box(f, &"solid", &"cap", length - BED_KERB_THICK - 1.0, length + 1.0, g + BED_KERB, g + BED_KERB + 3.0,
			0.0, depth - BED_KERB_THICK - 1.0, F_UP | F_ALONG_LO | F_ALONG_HI)
		_box(f, &"solid", &"soil", BED_KERB_THICK, length - BED_KERB_THICK, g, g + BED_SOIL, 0.0,
			depth - BED_KERB_THICK, F_UP)

## One run of balcony railing filling `box` (its long side along the run, its
## height the drawn height): a post at each end and about every metre, a top and
## a bottom rail, balusters RAIL_EVERY apart.
func _railing(box: AABB) -> void:
	var along: int = 0 if box.size.x >= box.size.z else 2
	var thin: int = 2 - along
	var dir: Vector3 = Vector3.ZERO
	dir[along] = 1.0
	var side: Vector3 = Vector3.ZERO
	side[thin] = 1.0
	var length: float = box.size[along]
	var mid: Vector3 = box.get_center()
	var start: Vector3 = mid - dir * length * 0.5
	var steel: Color = street_colour(_theme, &"street_metal")
	var h: float = box.size.y
	var y0: float = box.position.y
	var posts: int = maxi(1, int(round(length / 100.0)))
	for i: int in posts + 1:
		var at: float = clampf(length * float(i) / float(posts), RAIL_POST, length - RAIL_POST)
		var c: Vector3 = start + dir * at
		c.y = y0 + h * 0.5
		_paint_box(c, dir, side, Vector3(RAIL_POST, h * 0.5, RAIL_POST), steel)
	for rail: Array in [[h - 2.0, 2.0, 3.0], [9.0, 1.2, 1.6]]:
		var r: Vector3 = mid
		r.y = y0 + float(rail[0])
		_paint_box(r, dir, side, Vector3(length * 0.5, float(rail[1]), float(rail[2])), steel)
	var bar: float = RAIL_EVERY
	while bar < length - RAIL_EVERY * 0.5:
		var b: Vector3 = start + dir * bar
		b.y = y0 + (9.0 + h - 2.0) * 0.5
		_paint_box(b, dir, side, Vector3(RAIL_BAR, (h - 11.0) * 0.5, RAIL_BAR), steel)
		bar += RAIL_EVERY

## A square bar of half width `half` from `a` to `b` (any slope), in the street
## paint.
func _strut(a: Vector3, b: Vector3, half: float, colour: Color) -> void:
	var axis: Vector3 = (b - a).normalized()
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized() * half
	var v: Vector3 = axis.cross(u).normalized() * half
	var corners: Array[Vector3] = [u + v, -u + v, -u - v, u - v]
	for i: int in 4:
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i + 1) % 4]
		_paint_quad([a + p, a + q, b + q, b + p], ((p + q) * 0.5).normalized(), colour)

## The boundary fence between the two yards (P3-8): the territory line. Drawn
## from its own collision boxes (tall furniture boxes on the lot's x middle,
## outside both houses), so every board stands where a body is stopped and
## every opening is where it is not. Close-board timber, the same on both
## faces, with a post at each end of a panel and every bay. In `solid`, not
## the cut-away fence group: the camera's arm collides with these boxes, so it
## is never on the far side of them.
##
## The opening that holds the lot's middle is the main gate: a paved path runs
## through it between the two houses' facing walls. The smaller openings get a
## few stepping stones.
func _middle_fence() -> void:
	if _level.level == null:
		return
	var middle_x: float = _lot.get_center().x
	var panels: Array[AABB] = []
	for box: AABB in _level.level.furniture:
		if box.position.x > middle_x or box.end.x < middle_x or box.size.y < 200.0:
			continue
		var outside: bool = true
		for house: Rect2 in _houses:
			if house.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
				outside = false
		if outside:
			panels.append(box)
	if panels.is_empty():
		return
	panels.sort_custom(func(a: AABB, b: AABB) -> bool: return a.position.z < b.position.z)
	for box: AABB in panels:
		_fence_panel(box)
	# The openings between panels (and between a panel and the lot's end).
	var cursor: float = _lot.position.y
	var openings: Array[Vector2] = []
	for box: AABB in panels:
		if box.position.z - cursor > 1.0:
			openings.append(Vector2(cursor, box.position.z))
		cursor = box.end.z
	if _lot.end.y - cursor > 1.0:
		openings.append(Vector2(cursor, _lot.end.y))
	var middle_z: float = _lot.get_center().y
	for opening: Vector2 in openings:
		if opening.x < middle_z and opening.y > middle_z:
			if RoomArt.paving(_level).is_empty():
				_gate_path(opening)
		else:
			var centre_z: float = (opening.x + opening.y) * 0.5
			for k: int in [-1, 0, 1]:
				_flat(&"pavement", Rect2(middle_x + float(k) * 110.0 - 31.0, centre_z - 32.0, 62.0, 64.0),
					PAVING_LIFT)

## One panel of the boundary fence filling `box` (x thickness, z length).
func _fence_panel(box: AABB) -> void:
	var f: Frame = _frame(Vector3(box.get_center().x, _ground, box.position.z),
		Vector3.BACK, Vector3.RIGHT, box.size.z)
	var top: float = box.end.y - _ground
	var half: float = box.size.x * 0.5
	# The boards, a gravel board under them, a capping rail over them.
	_box(f, &"solid", &"fence_wood", 0.0, f.length, 15.0, top - 6.0, -6.0, 6.0,
		F_SIDES | F_UP, 0.0, true)
	_box(f, &"solid", &"fence_post", 0.0, f.length, 0.0, 15.0, -7.0, 7.0, F_SIDES | F_UP)
	_box(f, &"solid", &"fence_post", 0.0, f.length, top - 6.0, top, -9.0, 9.0, F_ALL)
	# Arris rails on both faces.
	for side: float in [-1.0, 1.0]:
		for rail: float in [38.0, 112.0, top - 30.0]:
			var o0: float = 6.0 if side > 0.0 else -10.0
			_box(f, &"solid", &"fence_post", 0.0, f.length, rail, rail + 10.0, o0, o0 + 4.0,
				F_IN | F_OUT | F_UP | F_DOWN)
	# Posts: the full thickness of the collision at each end (the gate posts),
	# a slimmer one every bay between.
	var bays: int = maxi(1, int(round(f.length / 240.0)))
	for i: int in bays + 1:
		var end_post: bool = i == 0 or i == bays
		var width: float = 14.0 if end_post else 10.0
		var at: float = clampf(f.length * float(i) / float(bays), width * 0.5, f.length - width * 0.5)
		var depth: float = half if end_post else 11.0
		_box(f, &"solid", &"fence_post", at - width * 0.5, at + width * 0.5, 0.0, top + 6.0,
			-depth, depth, F_NO_BOTTOM)

## The main gate's paved path: from one house's facing wall to the other's,
## through the opening, as wide as the side doors that face it.
func _gate_path(opening: Vector2) -> void:
	if _houses.size() < 2:
		return
	var west: Rect2 = _houses[0] if _houses[0].position.x < _houses[1].position.x else _houses[1]
	var east: Rect2 = _houses[1] if west == _houses[0] else _houses[0]
	if west.end.x >= east.position.x:
		return
	var middle_z: float = (opening.x + opening.y) * 0.5
	var width: float = minf(240.0, opening.y - opening.x)
	_flat(&"pavement", Rect2(west.end.x, middle_z - width * 0.5, east.position.x - west.end.x, width),
		PAVING_LIFT)

## `piece` less `hole`, as up to four rectangles.
static func _minus(piece: Rect2, hole: Rect2) -> Array[Rect2]:
	var cut: Rect2 = piece.intersection(hole)
	if cut.size.x <= 0.0 or cut.size.y <= 0.0:
		return [piece]
	var left: Array[Rect2] = []
	if cut.position.y > piece.position.y:
		left.append(Rect2(piece.position.x, piece.position.y, piece.size.x, cut.position.y - piece.position.y))
	if cut.end.y < piece.end.y:
		left.append(Rect2(piece.position.x, cut.end.y, piece.size.x, piece.end.y - cut.end.y))
	if cut.position.x > piece.position.x:
		left.append(Rect2(piece.position.x, cut.position.y, cut.position.x - piece.position.x, cut.size.y))
	if cut.end.x < piece.end.x:
		left.append(Rect2(cut.end.x, cut.position.y, piece.end.x - cut.end.x, cut.size.y))
	return left

## 0 = outside the lot or under a house, 1 = gravel, 2 = a yard.
func _ground_kind(point: Vector2) -> int:
	if not _lot.has_point(point):
		return 0
	for house: Rect2 in _houses:
		if house.has_point(point):
			return 0
	for yard: Rect2 in _yards:
		if yard.has_point(point):
			return 2
	return 1

## One edge of a yard (0 south, 1 north, 2 west, 3 east), walked in steps: runs
## that border gravel get a paved edge, runs that border the other yard get
## stepping stones.
func _yard_edge(yard: Rect2, edge: int) -> void:
	var step: float = 20.0
	var along_x: bool = edge < 2
	var fixed: float = [yard.position.y, yard.end.y, yard.position.x, yard.end.x][edge]
	var outward: float = -1.0 if edge == 0 or edge == 2 else 1.0
	var from: float = yard.position.x if along_x else yard.position.y
	var to: float = yard.end.x if along_x else yard.end.y
	var run_start: float = from
	var run_kind: int = -1
	var at: float = from
	while at <= to + step:
		var kind: int = -1
		if at < to:
			var probe: Vector2 = Vector2(at + step * 0.5, fixed + outward * 5.0) if along_x \
				else Vector2(fixed + outward * 5.0, at + step * 0.5)
			kind = _ground_kind(probe)
		if kind != run_kind:
			var run_end: float = minf(at, to)
			if run_kind == 1 and run_end > run_start:
				var strip: Rect2 = Rect2(run_start, fixed - 8.0, run_end - run_start, 16.0) if along_x \
					else Rect2(fixed - 8.0, run_start, 16.0, run_end - run_start)
				_flat(&"kerb", strip, PAVING_LIFT)
			# Where two yards meet stands the boundary fence (P3-8, `_middle_fence`).
			run_start = at
			run_kind = kind
		at += step

## The ground-floor openings in one face of a house (0 south, 1 north, 2 west,
## 3 east), as (from, to) along the face: runs where the wall is air.
func _openings(house: Rect2, face: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var along_x: bool = face < 2
	var fixed: float = [house.position.y + 15.0, house.end.y - 15.0,
		house.position.x + 15.0, house.end.x - 15.0][face]
	var from: float = house.position.x if along_x else house.position.y
	var to: float = house.end.x if along_x else house.end.y
	var start: float = NAN
	var at: float = from + 5.0
	while at <= to:
		var point: Vector3 = Vector3(at, _ground + 100.0, fixed) if along_x \
			else Vector3(fixed, _ground + 100.0, at)
		var solid: bool = at >= to - 5.0
		if not solid:
			for blocker: AABB in _level.collision.blockers:
				if blocker.has_point(point):
					solid = true
					break
		if not solid and is_nan(start):
			start = at
		elif solid and not is_nan(start):
			if at - start >= 100.0:
				found.append(Vector2(start - 5.0, at - 5.0))
			start = NAN
		at += 10.0
	return found

## PT29-3: the planted beds along the suburban houses and the trees in their gardens
## (RoomArt.BEDS, TREES). A bed and its twin are planted from one seed, turned.
func _house_beds() -> void:
	var beds: Array[Rect2] = RoomArt.beds(_level)
	for i: int in beds.size():
		var bed: Rect2 = beds[i]
		var turned: bool = i % 2 == 1
		_flat(&"soil", bed, PAVING_LIFT)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 91 + i / 2
		var along_x: bool = bed.size.x > bed.size.y
		var length: float = maxf(bed.size.x, bed.size.y)
		var walked: float = 26.0
		while walked < length - 18.0:
			var share: Vector2 = Vector2(walked / length, rng.randf_range(0.38, 0.62))
			if not along_x:
				share = Vector2(share.y, share.x)
			var spot: Vector2 = bed.end - bed.size * share if turned else bed.position + bed.size * share
			# Clipped box balls, some small, in the hedges' green.
			var size: float = rng.randf_range(15.0, 23.0)
			_blob(&"solid", &"crown", Vector3(spot.x, _ground + size * 0.62, spot.y),
				Vector3(size, size * 0.92, size), Vector3.ZERO, 1, rng.randf_range(0.8, 1.0))
			walked += size * rng.randf_range(1.9, 2.7)
	var garden_trees: Array[Vector2] = RoomArt.trees(_level)
	for i: int in garden_trees.size():
		var row: Array = TREE_MODELS[(i / 2) % 2] # the maple is too sparse close to
		var turn: Basis = Basis(Vector3.UP, 1.3 * float(i / 2) + (PI if i % 2 == 1 else 0.0))
		_append_textured(StringName("trees_garden%d" % i), row[0], Transform3D(
			turn * Basis.from_scale(Vector3.ONE * float(row[1]) * 0.8),
			Vector3(garden_trees[i].x, _ground, garden_trees[i].y)), row[2])

## A paved rectangle `depth` out from a house face, clipped to the lot.
func _apron(house: Rect2, face: int, from: float, to: float, depth: float) -> Rect2:
	var rect: Rect2
	match face:
		0: rect = Rect2(from, house.position.y - depth, to - from, depth)
		1: rect = Rect2(from, house.end.y, to - from, depth)
		2: rect = Rect2(house.position.x - depth, from, depth, to - from)
		_: rect = Rect2(house.end.x, from, depth, to - from)
	return rect.intersection(_lot)

## A flat rectangle on the lot's ground.
func _flat(key: StringName, rect: Rect2, lift: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var y: float = _ground + lift
	_quad(&"ground", key, [Vector3(rect.position.x, y, rect.position.y),
		Vector3(rect.end.x, y, rect.position.y), Vector3(rect.end.x, y, rect.end.y),
		Vector3(rect.position.x, y, rect.end.y)], Vector3.UP)

# ---- a street side: railings, then the street ----

func _railings(f: Frame, gates: Array[Vector2]) -> void:
	_cut = Vector2(f.out.x, f.out.z)
	var top: float = _theme.fence_height
	var pier: float = 34.0
	# What interrupts the plinth and the bars: gates and piers, as (from, to).
	var gaps: Array[Vector2] = []
	var piers: Array[float] = []
	for gate: Vector2 in gates:
		gaps.append(Vector2(gate.x - gate.y * 0.5, gate.x + gate.y * 0.5))
		piers.append(gate.x - gate.y * 0.5 - pier * 0.5)
		piers.append(gate.x + gate.y * 0.5 + pier * 0.5)
	var bays: int = int(round(f.length / 540.0))
	for i: int in bays + 1:
		var at: float = clampf(f.length * float(i) / float(bays), pier * 0.5, f.length - pier * 0.5)
		var clear: bool = true
		for gap: Vector2 in gaps:
			if at > gap.x - 200.0 and at < gap.y + 200.0:
				clear = false
		if clear:
			piers.append(at)
	for at: float in piers:
		_box(f, &"fence", &"fence_brick", at - pier * 0.5, at + pier * 0.5, 0.0, top + 15.0, 0.0, pier, F_SIDES)
		_box(f, &"fence", &"fence_cap", at - pier * 0.5 - 2.0, at + pier * 0.5 + 2.0, top + 15.0, top + 22.0,
			0.0, pier + 2.0, F_ALL)

	# Plinth, cap, rails and bars between the gates.
	var from: float = 0.0
	var spans: Array[Vector2] = []
	gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for gap: Vector2 in gaps:
		spans.append(Vector2(from, gap.x))
		from = gap.y
	spans.append(Vector2(from, f.length))
	for span: Vector2 in spans:
		_box(f, &"fence", &"fence_brick", span.x, span.y, 0.0, 45.0, 0.0, 22.0, F_SIDES)
		_box(f, &"fence", &"fence_cap", span.x, span.y, 45.0, 50.0, 0.0, 24.0, F_ALL)
		_box(f, &"fence", &"fence_steel", span.x, span.y, 54.0, 59.0, 8.0, 14.0, F_ALL)
		_box(f, &"fence", &"fence_steel", span.x, span.y, top - 12.0, top - 6.0, 8.0, 14.0, F_ALL)
		var at: float = span.x + 8.0
		while at < span.y - 4.0:
			var hidden: bool = false
			for p: float in piers:
				if absf(at - p) < pier * 0.5:
					hidden = true
			if not hidden:
				_box(f, &"fence", &"fence_steel", at - 1.9, at + 1.9, 50.0, top, 9.1, 12.9, F_SIDES | F_UP)
			at += 16.0

	# A gate: a heavier frame, closer bars, a latch plate. It does not open:
	# the bounds are the wall, and the gate is drawn shut.
	for gap: Vector2 in gaps:
		var g0: float = gap.x + 1.0
		var g1: float = gap.y - 1.0
		for rail: float in [14.0, 108.0, top - 6.0]:
			_box(f, &"fence", &"fence_steel", g0, g1, rail, rail + 9.0, 7.0, 15.0, F_ALL)
		for stile: float in [g0, g1 - 8.0, (g0 + g1) * 0.5 - 4.0]:
			_box(f, &"fence", &"fence_steel", stile, stile + 8.0, 14.0, top + 3.0, 7.0, 15.0, F_ALL)
		var bar: float = g0 + 20.0
		while bar < g1 - 12.0:
			if absf(bar - (g0 + g1) * 0.5) > 8.0:
				_box(f, &"fence", &"fence_steel", bar - 1.9, bar + 1.9, 23.0, top - 6.0, 9.1, 12.9, F_SIDES)
			bar += 12.0
		_box(f, &"fence", &"fence_steel", (g0 + g1) * 0.5 - 9.0, (g0 + g1) * 0.5 + 9.0, 96.0, 128.0,
			5.0, 17.0, F_ALL)

func _street(f: Frame) -> void:
	# The open end runs out along-low, down a short lane into the trees; the
	# shut end stops at the garden hedge's face, along-high (P3-7).
	var a0: float = -STREET_EXIT
	var a1: float = f.length + HEDGE_IN
	var kerb: float = PAVEMENT_WIDTH
	var far_kerb: float = kerb + ROAD_WIDTH
	var far_edge: float = far_kerb + PAVEMENT_WIDTH
	# Near pavement, road, far pavement.
	_box(f, &"ground", &"pavement", a0, a1, 0.0, PAVEMENT_RISE, 0.0, kerb, F_UP)
	_box(f, &"ground", &"kerb", a0, a1, 0.0, PAVEMENT_RISE, kerb - 14.0, kerb, F_UP | F_OUT, PAVEMENT_RISE + 0.3)
	_surface(f, &"asphalt", a0, a1, kerb, far_kerb, ROAD_LIFT)
	_box(f, &"ground", &"pavement", a0, a1, 0.0, PAVEMENT_RISE, far_kerb, far_edge, F_UP)
	_box(f, &"ground", &"kerb", a0, a1, 0.0, PAVEMENT_RISE, far_kerb, far_kerb + 14.0, F_UP | F_IN, PAVEMENT_RISE + 0.3)
	var middle: float = (kerb + far_kerb) * 0.5
	var dash: float = a0
	while dash < a1 - 300.0:
		_surface(f, &"road_line", dash, dash + 300.0, middle - 6.0, middle + 6.0, ROAD_LIFT + 1.5)
		dash += 900.0

	# Across the street: one tall hedge from the lane's end to the shut end's
	# corner, where it meets the garden hedge.
	var hedge_out: float = far_edge + HEDGE_IN
	# Its foot's shadow lies on the far pavement; the fringe runs only across
	# the lot's width and a little past (where players look; FRINGE_CARDS caps it).
	_hedge(f, &"solid", a0, a1 + HEDGE_DEPTH, hedge_out, hedge_out + HEDGE_DEPTH, 55.0, 0.0, -1,
		Vector2.ZERO, PAVEMENT_RISE + 0.5)
	# The lane's near side, from the garden hedge out to the lane's end.
	_hedge(f, &"solid", a0, -HEDGE_IN, -HEDGE_DEPTH - 10.0, -10.0, 0.0, 40.0, 1)
	# The lane ends in trees across the road.
	var out: float = -150.0
	while out < hedge_out + HEDGE_DEPTH + 200.0:
		_tree(f, a0 - _rng.randf_range(180.0, 320.0), out, _rng.randf_range(380.0, 440.0),
			_rng.randf_range(300.0, 360.0), true)
		out +=_rng.randf_range(380.0, 460.0)
	# The tree belt behind the far hedge, from past the lane's end to past the
	# shut corner.
	var along: float = a0 - 300.0
	while along < a1 + BELT_GARDEN:
		_tree(f, along, BELT_STREET + _rng.randf_range(0.0, 500.0), _rng.randf_range(380.0, 460.0),
			_rng.randf_range(320.0, 390.0))
		along += _rng.randf_range(560.0, 700.0)

# ---- a street's dressing: parked cars and street furniture (PT9-6) ----

## PT22-4: every car in the game, parked or driving (the menu's passing car),
## is the Sketchfab car below in one of the four PT20-6 paints (`car_paints`),
## drawn by `car_pieces`. The Kenney car-kit models (art/props/kenney/car_*)
## are no longer used.
const STREET_SIGN: String = "res://art/props/kenney/street_sign.glb"
## PT19-2: the near parked car, the mailbox and the wheelie bins (Sketchfab, CC
## BY 4.0, badges / plate / lettering painted out in PT19-1), each cut to the
## triangles after it (ModelLod; merged into `street`, they have no LODs).
## The silver car is NOT merged (round 2): every cut of it under its whole 3,920
## triangles loses the tyres and the glass, so it is drawn whole as its own
## instance and Godot's own mesh LODs thin it only far away (`_add_single`).
const SILVER_CAR: String = "res://art/props/sketchfab/car_silver.glb"
const SINGLE_LOD_BIAS: float = 0.5
const SINGLE_RANGE: float = 3000.0
## PT20-6: the car's body surface (its texture is plain light grey paint with
## lights and trim; the source material is fully rough, which drew it flat
## white in the sun).
const PAINT_SURFACE: String = "Body"
const PAINT_SHADER: Shader = preload("res://game/art/car_paint.gdshader")
## PT20-6 paint finish (REVIEW): a clear coat with a touch of metal on the car;
## a satin plastic on the bin, which repaints all of its (dark) texture, keeping
## half its grime. Levels are the texture's sRGB luma (car_paint.gdshader): the
## car body's plain grey is 0.64 (its lights and chrome are lighter, 0.8), the
## bin's 0.010 (tools/tex_probe.gd).
const CAR_FINISH: Dictionary[StringName, float] = {&"source_level": 0.64, &"detail": 1.0,
	&"grey_saturation": 0.12, &"level_low": 0.45, &"level_high": 0.72, &"paint_roughness": 0.18,
	&"paint_metallic": 0.2, &"paint_specular": 0.8, &"other_roughness": 0.55}
const BIN_FINISH: Dictionary[StringName, float] = {&"source_level": 0.010, &"detail": 0.4,
	&"grey_saturation": 2.0, &"level_low": -1.0, &"level_high": 2.0, &"paint_roughness": 0.55,
	&"paint_metallic": 0.0, &"paint_specular": 0.5, &"other_roughness": 0.55}
static var _paints: Dictionary[String, Material] = {}

## PT20-6: `source` (a textured model material) repainted in `colour` (sRGB),
## one shared material per source, colour and finish. `bin` = the wheelie bin's
## finish (every texel is paint), else the car's (only the grey body).
static func paint_material(source: BaseMaterial3D, colour: Color, bin: bool) -> Material:
	var key: String = "%s|%s|%s" % [source.resource_name, colour.to_html(false), str(bin)]
	if _paints.has(key):
		return _paints[key]
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = PAINT_SHADER
	made.resource_name = "%s_paint" % source.resource_name
	made.set_shader_parameter(&"albedo_raw", source.albedo_texture)
	if source.normal_enabled and source.normal_texture != null:
		made.set_shader_parameter(&"normal_tex", source.normal_texture)
		made.set_shader_parameter(&"use_normal", true)
	made.set_shader_parameter(&"paint", colour)
	var finish: Dictionary[StringName, float] = BIN_FINISH if bin else CAR_FINISH
	for name: StringName in finish:
		made.set_shader_parameter(name, finish[name])
	_paints[key] = made
	return made

## The paint of parked car `slot` (0 near, 1-2 far) in street `street`.
func _car_paint(street: int, slot: int) -> Color:
	var paints: Array[Color] = _theme.parked_car_paints
	if paints.is_empty():
		return car_paints(_theme)[0]
	return paints[(street * 3 + slot) % paints.size()]

## PT22-4: the car paints, each once, in the theme's order: silver, deep blue,
## maroon, dark green (the distinct colours of `ArtTheme.parked_car_paints`).
## The menu's passing car picks from these.
static func car_paints(theme: ArtTheme) -> Array[Color]:
	var out: Array[Color] = []
	if theme != null:
		for paint: Color in theme.parked_car_paints:
			if not out.has(paint):
				out.append(paint)
	if out.is_empty():
		out.append(Color(0.62, 0.64, 0.66))
	return out

## PT22-4: the one way to draw a car. The Sketchfab car's pieces (each its own
## instance, so the importer's LODs apply), placed by `place` in the car's own
## frame: the middle of its footprint at the origin, its wheels on y = 0, its
## nose along +z. The body in `paint` (`paint_material`). Not drawn past
## `range_end` (0 = always drawn). Empty when the file is missing.
static func car_pieces(paint: Color, place: Transform3D, range_end: float = SINGLE_RANGE) -> Array[MeshInstance3D]:
	var bounds: AABB = ModelLod.bounds(SILVER_CAR)
	var middle: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	return single_pieces(SILVER_CAR, place * Transform3D(Basis.IDENTITY, -middle), paint, range_end)

## PT19-2: the model at `path` as its own instances (one per mesh of the scene,
## its own materials), so the importer's LODs still apply. PT20-6: given
## `paint`, the surfaces whose material is `PAINT_SURFACE` are repainted with it.
static func single_pieces(path: String, place: Transform3D, paint: Color = Color(-1, 0, 0),
		range_end: float = SINGLE_RANGE) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for piece: Array in ModelLod.pieces(path):
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = piece[0]
		for s: int in view.mesh.get_surface_count():
			var source: BaseMaterial3D = view.mesh.surface_get_material(s) as BaseMaterial3D
			# PT24-3: the library / graded material the model map names (painted over below).
			# A repainted surface keeps its source: the paint shader reads its mask from it.
			var painted: bool = paint.r >= 0.0 and source != null and source.resource_name == PAINT_SURFACE
			var library: BaseMaterial3D = null if painted else MaterialLibrary.for_model(path, source) as BaseMaterial3D
			if library != null:
				source = library
				view.set_surface_override_material(s, library)
			if paint.r >= 0.0 and source != null and source.resource_name == PAINT_SURFACE:
				view.set_surface_override_material(s, paint_material(source, paint, false))
		view.transform = place * (piece[1] as Transform3D)
		view.layers = WorldBackdrop.OUTDOOR_LAYER
		# Coarser LODs sooner, and not drawn past the range: the other street's
		# car is that far off and behind a house (the approach view drew both
		# whole: 305.6k triangles of the 300k cap).
		view.lod_bias = SINGLE_LOD_BIAS
		view.visibility_range_end = range_end
		out.append(view)
	return out
const MAILBOX_MODEL: String = "res://art/props/sketchfab/mailbox.glb"
const MAILBOX_TRIS: int = 300
const BIN_MODEL: String = "res://art/props/sketchfab/wheelie_bin.glb"
const BIN_TRIS: int = 400
## A parked car's side stands this far off its kerb.
const PARK_GAP: float = 22.0
## Built-in street colours (sRGB) for names `ArtTheme.street_colours` lacks.
const STREET_FALLBACK: Dictionary[StringName, Color] = {
	&"tyre": Color(0.09, 0.09, 0.1), &"street_metal": Color(0.2, 0.22, 0.22),
	&"lamp_glass": Color(0.92, 0.9, 0.85), &"bin": Color(0.17, 0.27, 0.19),
	&"bin_lid": Color(0.13, 0.21, 0.15), &"mailbox": Color(0.13, 0.13, 0.14),
	&"mailbox_post": Color(0.42, 0.32, 0.22), &"hydrant": Color(0.54, 0.32, 0.27),
}

static var _models: Dictionary[String, Mesh] = {}

## One street's dressing, on the pavements and at the kerbs, all OUTSIDE the
## lot (the near pavement starts at the railings). Nothing here has collision.
## Merged into the `street` group: one vertex-coloured paint surface (car
## bodies, tyres, trim, every piece of street furniture) and one glass surface.
## Laid out from the street's own gate, so both streets match by construction.
func _street_dressing(f: Frame, gates: Array[Vector2], street: int = 0) -> void:
	var gate: float = gates[0].x if not gates.is_empty() else f.length * 0.5
	var gate_half: float = gates[0].y * 0.5 if not gates.is_empty() else 0.0
	# The two far cars go on the side of the gate with more street, nose to tail;
	# the near car on the other side, clear of the gate path.
	var away: float = 1.0 if f.length - gate >= gate else -1.0
	var far_kerb: float = PAVEMENT_WIDTH + ROAD_WIDTH
	var along: float = gate + away * (gate_half + 520.0)
	# PT20-6: every parked car is the Sketchfab car, drawn whole as its own
	# instance with its LODs, in the theme's glossy paints (silver near, two
	# colours on the far kerb). PT22-4: no car at all without the file.
	var silver: AABB = ModelLod.bounds(SILVER_CAR)
	if silver.size.x <= 0.0:
		push_warning("exterior: %s is missing, no parked cars" % SILVER_CAR)
	else:
		for slot: int in 2:
			along += away * silver.size.z * 0.5
			# A far-kerb car faces the way traffic on that side drives (on the right).
			var far_turn: Basis = Basis(Vector3.UP, atan2(-f.dir.x, -f.dir.z))
			var far_at: Vector3 = f.at(along, ROAD_LIFT, far_kerb - PARK_GAP - silver.size.x * 0.5)
			_add_car(Transform3D(far_turn, far_at), _car_paint(street, 1 + slot))
			along += away * (silver.size.z * 0.5 + 130.0)
		# PT19-2: the near car (on the house's side, the one a player sees most).
		var at: Vector3 = f.at(gate - away * (gate_half + 480.0 + silver.size.z * 0.5), ROAD_LIFT,
			PAVEMENT_WIDTH + PARK_GAP + silver.size.x * 0.5)
		_add_car(Transform3D(Basis(Vector3.UP, atan2(f.dir.x, f.dir.z)), at), _car_paint(street, 0))

	# Street furniture on the near pavement, between the railings (0 .. 34 out
	# with the piers) and the kerb (206 .. 220).
	var pave: float = PAVEMENT_RISE
	var by_rail: float = 72.0
	var by_kerb: float = PAVEMENT_WIDTH - 38.0
	_mailbox(f.at(gate + away * (gate_half + 75.0), pave, by_rail - 10.0), f)
	for k: int in 2:
		_wheelie_bin(f.at(gate - away * (gate_half + 95.0 + 75.0 * float(k)), pave, by_rail), f)
	_hydrant(f.at(gate + away * (gate_half + 380.0), pave, by_kerb + 8.0), f)
	for share: float in [0.22, 0.78]:
		var at: float = f.length * share
		if absf(at - gate) < gate_half + 300.0:
			at = gate + signf(at - gate) * (gate_half + 300.0)
		_street_lamp(f.at(at, pave, by_kerb), f)
	var street_sign: Mesh = street_model(STREET_SIGN)
	if street_sign != null:
		# At the street's open end (along-low), by the kerb.
		_append_model(street_sign, Transform3D(Basis(Vector3.UP, atan2(f.out.x, f.out.z)),
			f.at(140.0, pave, by_kerb)), Color.WHITE)

func _append_model(mesh: Mesh, place: Transform3D, paint: Color) -> void:
	append_street_model(mesh, place, paint, _theme, _tool(&"street", &"street_paint"),
		_tool(&"street", &"street_glass"), _tool(&"street", &"street_gloss"))

## The imported mesh at `path` (cached), or null if it is missing: art stays
## optional, a missing car is simply not drawn.
static func street_model(path: String) -> Mesh:
	if _models.has(path):
		return _models[path]
	var found: Mesh = null
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path) as PackedScene
		if scene != null:
			var root: Node = scene.instantiate()
			var views: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
			if root is MeshInstance3D:
				views.push_front(root)
			if not views.is_empty():
				found = (views[0] as MeshInstance3D).mesh
			root.free()
	_models[path] = found
	return found

## A street colour (sRGB) by name: the theme's, else the built-in one.
static func street_colour(theme: ArtTheme, name: StringName) -> Color:
	if theme != null and theme.street_colours.has(name):
		return theme.street_colours[name]
	return STREET_FALLBACK.get(name, Color(0.5, 0.5, 0.5))

## Appends an imported street model, placed, to `paint` (vertex colour) and
## `glass`. Each source surface is coloured by its name: car_paint takes
## `paint_colour`, car_tyre and street_metal the theme's colours, anything else
## (lamps, grilles, the sign's plate) keeps its baked swatch colour, muted.
## PT15-13: given `gloss`, the car body (car_paint) goes there instead, for the
## `street_gloss` material (smooth, a clear-coat highlight).
static func append_street_model(mesh: Mesh, place: Transform3D, paint_colour: Color, theme: ArtTheme,
		paint: SurfaceTool, glass: SurfaceTool, gloss: SurfaceTool = null) -> void:
	var turn: Basis = place.basis
	for s: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(s)
		var name: String = material.resource_name if material != null else ""
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null \
			else PackedVector3Array()
		var baked: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null \
			else PackedColorArray()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array()
		var into: SurfaceTool = glass if name == "car_glass" else paint
		if name == "car_paint" and gloss != null:
			into = gloss
		var fixed: Color = Color(-1, 0, 0)
		match name:
			"car_paint": fixed = paint_colour
			"car_tyre": fixed = street_colour(theme, &"tyre")
			"street_metal": fixed = street_colour(theme, &"street_metal")
			"car_glass": fixed = Color.WHITE
		var count: int = indices.size() if indices.size() > 0 else verts.size()
		for n: int in count:
			var i: int = indices[n] if indices.size() > 0 else n
			var colour: Color = fixed
			if colour.r < 0.0:
				var source: Color = baked[i] if i < baked.size() else Color(0.6, 0.6, 0.6)
				# Half way to its own grey: a toy-bright swatch reads as a real part.
				colour = source.lerp(Color(source.get_luminance(), source.get_luminance(),
					source.get_luminance()), 0.5)
			into.set_color(colour)
			into.set_normal((turn * norms[i]).normalized() if i < norms.size() else Vector3.UP)
			into.set_uv(Vector2.ZERO)
			into.add_vertex(place * verts[i])

const WATER: Shader = preload("res://game/art/water.gdshader")
const POOL_TILE_TEXTURE: String = "res://art/textures/interior_tiles/interior_tiles_diff_1k.jpg"
const POOL_STONE_TEXTURE: String = "res://art/textures/concrete_pavement/concrete_pavement_diff_1k.jpg"
static var _pool_materials: Dictionary[StringName, Material] = {}

## PT15-13: the pool's shared materials by the end set's keys: `water` (the
## water shader, its ripples a seamless noise normal map), `tile` (the inner
## wall: square tiles tinted pale aqua) and `stone` (the coping: paving
## concrete, warm grey). World-triplanar, so a mesh needs no UVs. Null for any
## other key. Built once; PT15-15 reuses them.
static func pool_material(key: StringName) -> Material:
	if _pool_materials.has(key):
		return _pool_materials[key]
	var made: Material = null
	match key:
		&"water":
			var noise: FastNoiseLite = FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.seed = 31
			noise.frequency = 0.02
			noise.fractal_octaves = 3
			var ripples: NoiseTexture2D = NoiseTexture2D.new()
			ripples.width = 256
			ripples.height = 256
			ripples.seamless = true
			ripples.as_normal_map = true
			ripples.bump_strength = 6.0
			ripples.generate_mipmaps = true
			ripples.noise = noise
			var water: ShaderMaterial = ShaderMaterial.new()
			water.shader = WATER
			water.set_shader_parameter(&"ripples", ripples)
			made = water
		&"stone":
			# PT24-2: the coping is the library's paving, world-triplanar.
			made = MaterialLibrary.material(&"paving", true)
		&"tile":
			# The pool's aqua tiles stay its own (no library material is pool tile).
			var tiled: StandardMaterial3D = StandardMaterial3D.new()
			var path: String = POOL_TILE_TEXTURE if key == &"tile" else POOL_STONE_TEXTURE
			if ResourceLoader.exists(path):
				tiled.albedo_texture = load(path) as Texture2D
			# sRGB tints over the textures' own means (tiles 0.67 / 0.59 / 0.52, paving
			# 0.50 / 0.46 / 0.40, `tools/texture_mean.gd`), so the products are the end
			# set's old flat colours: tile (0.78, 0.88, 0.9), stone (0.72, 0.69, 0.63).
			tiled.albedo_color = Color(1.17, 1.48, 1.74) if key == &"tile" else Color(1.45, 1.52, 1.58)
			tiled.roughness = 0.3 if key == &"tile" else 0.85
			tiled.uv1_triplanar = true
			tiled.uv1_world_triplanar = true
			# Tiles a 1 m texture square; the coping's paving at 1.8 m.
			var scale: float = 0.01 if key == &"tile" else 0.0056
			tiled.uv1_scale = Vector3(scale, scale, scale)
			tiled.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			made = tiled
	if made != null:
		_pool_materials[key] = made
	return made

## The street group's materials (also the menu car's).
static func street_material(key: StringName, theme: ArtTheme) -> Material:
	var listed: StandardMaterial3D = theme.exterior_materials.get(key, null) if theme != null else null
	if listed != null:
		return listed
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.resource_name = String(key) # PT24-4: named for the style gate
	if key == &"street_glass":
		# Smooth glass with a strong specular mirrors the bright sky and reads
		# white on the Compatibility renderer (first PT9-6 frames): darker,
		# satin, a weak specular.
		made.albedo_color = Color(0.06, 0.07, 0.085)
		made.roughness = 0.35
		made.metallic_specular = 0.25
	elif key == &"street_gloss":
		# PT15-13: car paint, smooth with a strong specular (a clear coat) and a
		# touch of metal; everything else in the street stays satin.
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 0.12
		made.metallic = 0.45
		made.metallic_specular = 0.8
	else:
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 0.65
	return made

## A plain quad into the street paint, wound to face along `normal`.
func _paint_quad(corners: Array[Vector3], normal: Vector3, colour: Color) -> void:
	var tool: SurfaceTool = _tool(&"street", &"street_paint")
	var turning: float = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal)
	var order: Array[int] = ShellBuilder.QUAD_TURNED if turning > 0.0 else ShellBuilder.QUAD_AS_IS
	for index: int in order:
		tool.set_color(colour)
		tool.set_normal(normal)
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(corners[index])

## A box centred at `c`, half sizes `h` along `ax`, up and `az`.
func _paint_box(c: Vector3, ax: Vector3, az: Vector3, h: Vector3, colour: Color) -> void:
	var up: Vector3 = Vector3.UP
	for axis: int in 3:
		var n: Vector3 = [ax, up, az][axis]
		var u: Vector3 = [up, az, ax][axis]
		var v: Vector3 = [az, ax, up][axis]
		var hn: float = h[axis]
		var hu: float = h[(axis + 1) % 3]
		var hv: float = h[(axis + 2) % 3]
		for side: float in [-1.0, 1.0]:
			var mid: Vector3 = c + n * hn * side
			_paint_quad([mid - u * hu - v * hv, mid + u * hu - v * hv, mid + u * hu + v * hv,
				mid - u * hu + v * hv], n * side, colour)

## A (tapered) cylinder from `base` along `axis`, `sides` faces, the far end capped.
func _paint_cylinder(base: Vector3, axis: Vector3, r0: float, r1: float, length: float, sides: int,
		colour: Color) -> void:
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = axis.cross(u).normalized()
	var top: Vector3 = base + axis * length
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var n0: Vector3 = u * cos(a0) + v * sin(a0)
		var n1: Vector3 = u * cos(a1) + v * sin(a1)
		_paint_quad([base + n0 * r0, base + n1 * r0, top + n1 * r1, top + n0 * r1],
			((n0 + n1) * 0.5).normalized(), colour)
		_paint_quad([top, top + n0 * r1, top + n1 * r1, top + n1 * r1], axis, colour)

## A street lamp at `foot` by the kerb: a tapered pole, an arm reaching out over
## the road, a flat head with a pale lens underneath.
func _street_lamp(foot: Vector3, f: Frame) -> void:
	var metal: Color = street_colour(_theme, &"street_metal")
	var tall: float = 560.0
	_paint_box(foot + Vector3.UP * 20.0, f.dir, f.out, Vector3(13.0, 20.0, 13.0), metal)
	_paint_cylinder(foot, Vector3.UP, 8.0, 5.0, tall, 8, metal)
	var arm_from: Vector3 = foot + Vector3.UP * (tall - 20.0)
	var arm: Vector3 = (f.out * 150.0 + Vector3.UP * 22.0)
	_paint_cylinder(arm_from, arm.normalized(), 4.0, 3.5, arm.length(), 6, metal)
	var head: Vector3 = arm_from + arm + f.out * 18.0 - Vector3.UP * 4.0
	_paint_box(head, f.dir, f.out, Vector3(16.0, 6.0, 30.0), metal)
	_paint_box(head - Vector3.UP * 6.5, f.dir, f.out, Vector3(12.0, 1.0, 24.0),
		street_colour(_theme, &"lamp_glass"))

## A kerbside mailbox on a wooden post: a box with a rounded top, its door to the road.
func _mailbox(foot: Vector3, f: Frame) -> void:
	# PT19-2: the mailbox model, its door (+z) to the road.
	if _append_textured(&"street", MAILBOX_MODEL, Transform3D(Basis(Vector3.UP, atan2(f.out.x, f.out.z)), foot),
			MAILBOX_TRIS):
		return
	_paint_box(foot + Vector3.UP * 52.0, f.dir, f.out, Vector3(5.0, 52.0, 5.0),
		street_colour(_theme, &"mailbox_post"))
	var box: Color = street_colour(_theme, &"mailbox")
	var centre: Vector3 = foot + Vector3.UP * 114.0
	_paint_box(centre, f.dir, f.out, Vector3(11.0, 10.0, 25.0), box)
	_paint_cylinder(centre + Vector3.UP * 10.0 - f.out * 25.0, f.out, 11.0, 11.0, 50.0, 10, box)
	# The back end's cap (a cylinder caps only its far end).
	_paint_cylinder(centre + Vector3.UP * 10.0 - f.out * 24.5, -f.out, 11.0, 11.0, 0.5, 10, box)

## A wheelie bin against the railings, lid hinge to the rail, wheels at the back.
func _wheelie_bin(foot: Vector3, f: Frame) -> void:
	# PT19-2: the bin model, its front (+z) to the road.
	if _append_textured(&"street", BIN_MODEL, Transform3D(Basis(Vector3.UP, atan2(f.out.x, f.out.z)), foot),
			BIN_TRIS):
		return
	var body: Color = street_colour(_theme, &"bin")
	_paint_box(foot + Vector3.UP * 52.0, f.dir, f.out, Vector3(29.0, 47.0, 34.0), body)
	_paint_box(foot + Vector3.UP * 102.0, f.dir, f.out, Vector3(31.0, 3.0, 37.0),
		street_colour(_theme, &"bin_lid"))
	var tyre: Color = street_colour(_theme, &"tyre")
	for side: float in [-1.0, 1.0]:
		_paint_cylinder(foot + Vector3.UP * 10.0 - f.out * 28.0 + f.dir * side * 27.0, f.dir * side,
			10.0, 10.0, 6.0, 8, tyre)

## A fire hydrant by the kerb: flange, barrel, bonnet, two side nozzles.
func _hydrant(foot: Vector3, f: Frame) -> void:
	var red: Color = street_colour(_theme, &"hydrant")
	_paint_cylinder(foot, Vector3.UP, 15.0, 15.0, 6.0, 10, red)
	_paint_cylinder(foot + Vector3.UP * 6.0, Vector3.UP, 11.0, 10.0, 50.0, 10, red)
	_paint_cylinder(foot + Vector3.UP * 56.0, Vector3.UP, 12.0, 4.0, 12.0, 10, red)
	for side: Vector3 in [f.dir, -f.dir, f.out]:
		_paint_cylinder(foot + Vector3.UP * 40.0 + side * 9.0, side, 4.5, 4.5, 9.0, 8, red)

# ---- a garden side: the timber fence, then the hedge ----

func _timber_fence(f: Frame) -> void:
	_cut = Vector2(f.out.x, f.out.z)
	var top: float = _theme.fence_height
	# Boards (vertical planks), a gravel board under them, a capping rail.
	_box(f, &"fence", &"fence_wood", 0.0, f.length, 15.0, top, 8.0, 12.0, F_SIDES | F_UP, 0.0, true)
	_box(f, &"fence", &"fence_post", 0.0, f.length, 0.0, 15.0, 6.0, 12.0, F_SIDES | F_UP)
	_box(f, &"fence", &"fence_post", 0.0, f.length, top, top + 4.0, 5.0, 15.0, F_ALL)
	# The rail side faces the lot: three arris rails and a post every bay.
	for rail: float in [38.0, 112.0, top - 24.0]:
		_box(f, &"fence", &"fence_post", 0.0, f.length, rail, rail + 10.0, 3.0, 8.0, F_IN | F_UP | F_DOWN)
	var bays: int = int(round(f.length / 240.0))
	for i: int in bays + 1:
		var at: float = clampf(f.length * float(i) / float(bays), 6.0, f.length - 6.0)
		_box(f, &"fence", &"fence_post", at - 6.0, at + 6.0, 0.0, top + 7.0, 0.0, 12.0, F_NO_BOTTOM)

## A clipped hedge (PT21-5, REVIEW; was P4-8's chamfered box): one mesh swept
## along the hedge, its cross-section HEDGE_PROFILE (straight sides, the top
## edges rounded in two steps, a flat top), cut every HEDGE_STEP along (160:
## at 80 the hedges were ~37k triangles in cam_railing_backed and put it over
## its render budget). Each
## vertex is pushed out along the section's normal by a smooth noise: the sides
## only outward (0..HEDGE_SIDE_BULGE: never into the space a body is in), the top
## by HEDGE_TOP_BULGE. The noise is read in the frame (along, round the section,
## the hedge's own offset), so a hedge and its twin across the lot are the same.
## Vertex colour (theme `hedge_body` is the sunlit top's colour; PT22-5,
## `_hedge_colour`): dark stems at the foot, darker toward the foot and in the
## hollows, a slow wobble of value and hue along the length. Rounded ends
## (PT22-5). A soft dark strip on the ground along each foot
## (`strip_in`, `strip_out` wide; 0 = none), and the leafy fringe is queued for
## the top edge named by `fringe` (-1 the o0 side, 1 the o1 side, 0 none).
const HEDGE_STEP: float = 160.0
## PT22-5: the top's bulge is about twice PT21-5's (-18..12 read as a straight
## top from the chase camera); the sides still only go outward.
const HEDGE_SIDE_BULGE: float = 14.0
const HEDGE_TOP_BULGE: Vector2 = Vector2(-26.0, 20.0)
## (across from o0 for a HEDGE_DEPTH-deep hedge, up), inner foot -> over the top -> outer foot.
## The straight sides have four points (the bulge reads on the top edge's
## outline; the face is the leaf texture's), the rounded top all of its own.
## PT22-5: the side's second point is 35 up, so the dark stem band at the foot
## is its own strip of colour, not a long gradient.
const HEDGE_PROFILE: Array[Vector2] = [Vector2(0, 0), Vector2(0, 35), Vector2(0, 170), Vector2(0, 334),
	Vector2(7, 356), Vector2(22, 371), Vector2(44, 378), Vector2(80, 380), Vector2(116, 378), Vector2(138, 371),
	Vector2(153, 356), Vector2(160, 334), Vector2(160, 170), Vector2(160, 35), Vector2(160, 0)]
## The profile point on each side's rounded top edge the leafy crest grows from
## (o0 side; the o1 side is its mirror).
const HEDGE_CREST_POINT: int = 5
## The vertex colour's steps (PT22-5, REVIEW), as shares of `hedge_body`'s
## colour by height: the stems and soil at the foot, the foot, the side, the
## upper side; the top is 1. Bluer in the shade, as leaves are. Vertex colour
## multiplies the LINEAR colour, so these are about the square of what shows
## (the foot's 0.22 shows as about 0.5 of the top; PT21-5's 0.6 showed as 0.8).
## Redo 1: 0.15 / 0.33 drew the hedge in shade (House B's street) near black.
const HEDGE_STEM: Color = Color(0.07, 0.08, 0.075)
const HEDGE_FOOT: Color = Color(0.22, 0.25, 0.27)
const HEDGE_SIDE: Color = Color(0.44, 0.49, 0.52)
const HEDGE_UPPER: Color = Color(0.7, 0.75, 0.78)
const HEDGE_STRIP_ALPHA: float = 0.62
## The ends are rounded: an extra section HEDGE_END_ROUND in from each end, and
## the end's own section pulled in by HEDGE_END_INSET (sides and top).
const HEDGE_END_ROUND: float = 45.0
const HEDGE_END_INSET: float = 30.0
func _hedge(f: Frame, group: StringName, a0: float, a1: float, o0: float, o1: float,
		strip_in: float, strip_out: float, fringe: int, fringe_span: Vector2 = Vector2.ZERO,
		strip_lift: float = 1.2) -> void:
	var across: float = (o1 - o0) / HEDGE_DEPTH
	var count: int = HEDGE_PROFILE.size()
	# The section: each point's offset, height, 2D normal (out, up) and length round it.
	var section: Array[Vector2] = []
	var normals2: Array[Vector2] = []
	var arc: Array[float] = []
	for j: int in count:
		section.append(Vector2(HEDGE_PROFILE[j].x * across, HEDGE_PROFILE[j].y))
	for j: int in count:
		var tangent: Vector2 = section[mini(j + 1, count - 1)] - section[maxi(j - 1, 0)]
		normals2.append(Vector2(-tangent.y, tangent.x).normalized())
		arc.append(0.0 if j == 0 else arc[j - 1] + section[j].distance_to(section[j - 1]))
	var inner: int = maxi(1, ceili((a1 - a0 - 2.0 * HEDGE_END_ROUND) / HEDGE_STEP))
	var stations: Array[float] = [a0]
	for i: int in inner + 1:
		stations.append(lerpf(a0 + HEDGE_END_ROUND, a1 - HEDGE_END_ROUND, float(i) / float(inner)))
	stations.append(a1)
	var columns: int = stations.size() - 1
	var seed_at: float = o0 * 0.013
	var points: Array[PackedVector3Array] = []
	var colours: Array[PackedColorArray] = []
	var bases: Array[PackedVector3Array] = []
	for i: int in columns + 1:
		var along: float = stations[i]
		var end_inset: float = HEDGE_END_INSET if i == 0 or i == columns else 0.0
		var row_points: PackedVector3Array = PackedVector3Array()
		var row_colours: PackedColorArray = PackedColorArray()
		var row_bases: PackedVector3Array = PackedVector3Array()
		# A slow change of value and hue along the length (about +-10 %).
		var wobble: float = _noise.get_noise_2d(along * 0.0025, seed_at + 50.0)
		var hue: float = _noise.get_noise_2d(along * 0.0031, seed_at + 90.0)
		for j: int in count:
			var swell: float = _hedge_swell(along, arc[j], seed_at)
			var top: float = clampf(normals2[j].y, 0.0, 1.0)
			var push: float = lerpf(HEDGE_SIDE_BULGE * swell, lerpf(HEDGE_TOP_BULGE.x, HEDGE_TOP_BULGE.y, swell), top)
			var base_normal: Vector3 = f.out * normals2[j].x + Vector3.UP * normals2[j].y
			row_bases.append(base_normal)
			# An end section is pulled in, its foot stays on the ground.
			var pull: float = end_inset * smoothstep(0.0, 120.0, section[j].y)
			row_points.append(f.at(along, section[j].y, o0 + section[j].x) + base_normal * (push - pull))
			row_colours.append(_hedge_colour(section[j].y, top, swell, wobble, hue))
		points.append(row_points)
		colours.append(row_colours)
		bases.append(row_bases)
	# Normals from the bulged surface, half leaned back to the section's own (a
	# hedge's leaves scatter light; the bumps should shade, not facet).
	var normals: Array[PackedVector3Array] = []
	for i: int in columns + 1:
		var row: PackedVector3Array = PackedVector3Array()
		for j: int in count:
			var d_along: Vector3 = points[mini(i + 1, columns)][j] - points[maxi(i - 1, 0)][j]
			var d_round: Vector3 = points[i][mini(j + 1, count - 1)] - points[i][maxi(j - 1, 0)]
			var normal: Vector3 = d_round.cross(d_along).normalized()
			if normal.dot(bases[i][j]) < 0.0:
				normal = -normal
			row.append((normal + bases[i][j]).normalized())
		normals.append(row)
	var tool: SurfaceTool = _tool(group, &"hedge_body")
	for i: int in columns:
		var along0: float = stations[i]
		var along1: float = stations[i + 1]
		for j: int in count - 1:
			var corners: Array[Vector2i] = [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var uvs: Array[Vector2] = [Vector2(along0, arc[j]), Vector2(along1, arc[j]), Vector2(along1, arc[j + 1]),
				Vector2(along0, arc[j + 1])]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var p: Array[Vector3] = []
				for k: int in tri:
					p.append(points[corners[k].x][corners[k].y])
				var facing: Vector3 = bases[i][j] + bases[i][j + 1]
				var order: Array = [0, 2, 1] if (p[1] - p[0]).cross(p[2] - p[0]).dot(facing) > 0.0 else [0, 1, 2]
				for o: int in order:
					var c: Vector2i = corners[tri[o]]
					tool.set_normal(normals[c.x][c.y])
					tool.set_color(colours[c.x][c.y])
					tool.set_uv(uvs[tri[o]])
					if group == &"fence":
						tool.set_uv2(_cut)
					tool.add_vertex(points[c.x][c.y])
	# The flat ends: a fan from the section's middle, darker (in shade).
	for end: int in [0, columns]:
		var along: float = a0 if end == 0 else a1
		var outward: Vector3 = -f.dir if end == 0 else f.dir
		var middle: Vector3 = f.at(along, HEDGE_HEIGHT * 0.45, (o0 + o1) * 0.5)
		for j: int in count - 1:
			var p: Array[Vector3] = [middle, points[end][j], points[end][j + 1]]
			var order: Array = [0, 2, 1] if (p[1] - p[0]).cross(p[2] - p[0]).dot(outward) > 0.0 else [0, 1, 2]
			for o: int in order:
				tool.set_normal(outward)
				tool.set_color(HEDGE_SIDE * 0.85 if o == 0 else colours[end][j + o - 1])
				tool.set_uv(Vector2(p[o].dot(f.out), p[o].y))
				if group == &"fence":
					tool.set_uv2(_cut)
				tool.add_vertex(p[o])
	# The soft shadow on the ground along each foot.
	for side: int in [-1, 1]:
		var width: float = strip_in if side < 0 else strip_out
		if width <= 0.0:
			continue
		var edge: float = o0 if side < 0 else o1
		var far: float = edge + width * float(side)
		var strip: SurfaceTool = _tool(&"ground", &"hedge_shadow")
		var quad: Array[Vector3] = [f.at(a0, strip_lift, edge), f.at(a1, strip_lift, edge), f.at(a1, strip_lift, far),
			f.at(a0, strip_lift, far)]
		var alphas: Array[float] = [HEDGE_STRIP_ALPHA, HEDGE_STRIP_ALPHA, 0.0, 0.0]
		var order: Array = [0, 2, 1, 0, 3, 2] if (quad[1] - quad[0]).cross(quad[2] - quad[0]).y > 0.0 \
			else [0, 1, 2, 0, 2, 3]
		for k: int in order:
			strip.set_normal(Vector3.UP)
			strip.set_color(Color(0.0, 0.0, 0.0, alphas[k]))
			strip.set_uv(Vector2.ZERO)
			strip.add_vertex(quad[k])
	if fringe != 0:
		var span: Vector2 = Vector2(a0, a1) if fringe_span == Vector2.ZERO else fringe_span
		_fringe_runs.append({&"f": f, &"span": span, &"side": fringe, &"cut": _cut if group == &"fence" else Vector2.ZERO,
			&"stations": stations, &"points": points, &"bases": bases, &"seed": seed_at})

## PT22-5: how far a hedge point bulges, 0..1 (smooth noise in the hedge's own
## frame: along, round the section, the hedge's offset), read slowly enough
## along for the HEDGE_STEP sampling (no zigzag column to column).
func _hedge_swell(along: float, round_at: float, seed_at: float) -> float:
	var n: float = _noise.get_noise_3d(along * 0.006, round_at * 0.014, seed_at) * 0.75 \
		+ _noise.get_noise_3d(along * 0.013, round_at * 0.04, seed_at + 11.0) * 0.25
	return clampf(0.5 + n * 0.9, 0.0, 1.0)

## PT22-5 (REVIEW): a hedge vertex's colour, as a share of `hedge_body`'s: by
## height the dark stems at the foot, a dark foot, the side, a lighter upper side
## and the sunlit top (1); hollows (low swell) darker than bumps, much more on
## the sides than on the top; and a slow change of value (`wobble`, +-10 %) and
## hue (`hue`) along the length.
func _hedge_colour(height: float, top: float, swell: float, wobble: float, hue: float) -> Color:
	var side: Color = HEDGE_STEM.lerp(HEDGE_FOOT, smoothstep(0.0, 35.0, height)).lerp(HEDGE_SIDE,
		smoothstep(35.0, 170.0, height)).lerp(HEDGE_UPPER, smoothstep(170.0, 334.0, height))
	var tint: Color = side.lerp(Color.WHITE, pow(top, 1.5))
	var value: float = lerpf(lerpf(0.5, 1.06, swell), lerpf(0.72, 1.06, swell), top) * (1.0 + 0.18 * wobble)
	tint = Color(tint.r * value * (1.0 - 0.16 * hue), tint.g * value * (1.0 + 0.08 * hue),
		tint.b * value * (1.0 - 0.1 * hue))
	return Color(minf(tint.r, 1.0), minf(tint.g, 1.0), minf(tint.b, 1.0))

## PT22-5 (REVIEW; was PT21-5's round leaf-spray tufts, which read as
## pom-poms): a leafy crest that breaks each hedge's seen outline. Strips of the
## hedge's own leaf texture (`hedge_fringe.gdshader`), each a low mound whose
## top edge is cut ragged along the leaves, overlapping along the rounded top
## edge on the seen side (`fringe`: -1 the o0 side, 1 the o1 side), sunk into
## the hedge and leaning out and up; and three more up each vertical corner at
## both ends, leaning out past the end. The top strips share at most
## FRINGE_CARDS cards with the corners, spread by length (each strip HEDGE_CREST_
## OVERLAP wider than its step, so the mounds run into each other), their widths,
## heights and tilts from a generator seeded by the run's place in its frame (so
## twins match). One mesh (`hedge_fringe` group, no shadow; not drawn on Low).
const FRINGE_CARDS: int = 600
## The crest meshes' group names start so (their nodes "exterior_" + it).
const CREST_GROUP: String = "hedge_fringe_"
const CREST_NODE_PREFIX: String = "exterior_" + CREST_GROUP
const HEDGE_CREST_OVERLAP: float = 1.7
const HEDGE_CREST_SINK: float = 16.0
const HEDGE_CREST_UV: float = 0.0067
var _fringe_runs: Array[Dictionary] = []
var fringe_cards: int = 0
func _place_fringe() -> void:
	var total: float = 0.0
	for run: Dictionary in _fringe_runs:
		total += run[&"span"].y - run[&"span"].x
	var corners_cards: int = _fringe_runs.size() * 12
	var step: float = total / float(maxi(1, FRINGE_CARDS - corners_cards))
	for run_index: int in _fringe_runs.size():
		var run: Dictionary = _fringe_runs[run_index]
		# Each hedge's crest is its own mesh, culled with it (one mesh for the
		# whole lot was drawn in every view).
		var tool: SurfaceTool = _tool(StringName("%s%d" % [CREST_GROUP, run_index]), &"hedge_fringe")
		var f: Frame = run[&"f"]
		var stations: Array[float] = run[&"stations"]
		var points: Array[PackedVector3Array] = run[&"points"]
		var bases: Array[PackedVector3Array] = run[&"bases"]
		var count: int = HEDGE_PROFILE.size()
		var crest_j: int = HEDGE_CREST_POINT if int(run[&"side"]) < 0 else count - 1 - HEDGE_CREST_POINT
		var span: Vector2 = run[&"span"]
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(hash(Vector2i(roundi(stations[0]), roundi(float(run[&"seed"]) * 1000.0))))
		# Along the top edge: a strip from `along`, its width a little more than the step.
		var along: float = maxf(span.x, stations[0])
		var stop: float = minf(span.y, stations[stations.size() - 1])
		while along < stop - 20.0:
			var width: float = step * HEDGE_CREST_OVERLAP * rng.randf_range(0.6, 1.4)
			var b0: float = along
			var b1: float = minf(along + width, stop)
			var p0: Vector3 = _station_point(stations, points, b0, crest_j)
			var p1: Vector3 = _station_point(stations, points, b1, crest_j)
			var normal: Vector3 = _station_point(stations, bases, (b0 + b1) * 0.5, crest_j).normalized()
			var out_flat: Vector3 = Vector3(normal.x, 0.0, normal.z).normalized()
			var height: float = rng.randf_range(30.0, 50.0)
			var tilt: float = rng.randf_range(0.3, 0.7)
			var rise: Vector3 = (Vector3.UP + out_flat * tilt).normalized() * height
			var shade: float = rng.randf_range(0.66, 0.82)
			_crest_card(tool, [p0 - normal * HEDGE_CREST_SINK, p1 - normal * HEDGE_CREST_SINK],
				[rise, rise * rng.randf_range(0.8, 1.2)], normal, b0, b1, shade, run[&"cut"])
			along += step * rng.randf_range(0.7, 1.3)
		# Up each vertical corner at both ends: from the foot band to the top edge.
		for end: int in [0, stations.size() - 1]:
			var end_out: Vector3 = -f.dir if end == 0 else f.dir
			for j: int in [2, count - 3]:
				var low: Vector3 = points[end][1] if j == 2 else points[end][count - 2]
				var high: Vector3 = points[end][3] if j == 2 else points[end][count - 4]
				var side_out: Vector3 = Vector3(bases[end][j].x, 0.0, bases[end][j].z).normalized()
				var out: Vector3 = (end_out + side_out).normalized()
				for k: int in 3:
					var t0: float = (float(k) - 0.15) / 3.0
					var t1: float = (float(k) + 1.15) / 3.0
					var q0: Vector3 = low.lerp(high, clampf(t0, 0.0, 1.0)) - out * HEDGE_CREST_SINK
					var q1: Vector3 = low.lerp(high, clampf(t1, 0.0, 1.0)) - out * HEDGE_CREST_SINK
					var reach: Vector3 = (out + Vector3.UP * rng.randf_range(0.0, 0.3)).normalized() \
						* rng.randf_range(30.0, 50.0)
					_crest_card(tool, [q0, q1], [reach, reach * rng.randf_range(0.8, 1.2)], out,
						q0.y, q1.y, rng.randf_range(0.6, 0.8), run[&"cut"])

## A point (or normal) of a swept hedge at `along` on profile point `j`, as the
## mesh draws it: straight between its two stations.
static func _station_point(stations: Array[float], rows: Array[PackedVector3Array], along: float, j: int) -> Vector3:
	var i: int = 0
	while i < stations.size() - 2 and stations[i + 1] < along:
		i += 1
	var t: float = clampf(inverse_lerp(stations[i], stations[i + 1], along), 0.0, 1.0)
	return rows[i][j].lerp(rows[i + 1][j], t)

## One crest card: the base from `base[0]` to `base[1]`, each end raised by its
## `rise`. Colour: r the shade, g across the card (0..1), a up it (0 at the
## base); the shader cuts its mound and ragged top from those. UV in the hedge's
## own texture scale (`u0`..`u1` along, the rise up).
func _crest_card(tool: SurfaceTool, base: Array[Vector3], rise: Array[Vector3], normal: Vector3,
		u0: float, u1: float, shade: float, cut: Vector2) -> void:
	var corners: Array[Vector3] = [base[0], base[1], base[1] + rise[1], base[0] + rise[0]]
	var uvs: Array[Vector2] = [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, rise[1].length()),
		Vector2(u0, rise[0].length())]
	var across: Array[float] = [0.0, 1.0, 1.0, 0.0]
	var up: Array[float] = [0.0, 0.0, 1.0, 1.0]
	for index: int in [0, 2, 1, 0, 3, 2]:
		tool.set_color(Color(shade, across[index], 0.5, up[index]))
		tool.set_normal(normal)
		tool.set_uv(uvs[index] * HEDGE_CREST_UV)
		tool.set_uv2(cut)
		tool.add_vertex(corners[index])
	fringe_cards += 1

## The tall hedge right behind a garden fence (P3-7), and the tree belt beyond
## it. Along-low (beyond the lot's along-0 corner) it runs on across the other
## street and shuts it; along-high it stops at the lot's corner, where this
## side's own street runs out through the gap. In the cut-away fence group, with
## the fence's outward direction (`_timber_fence` set `_cut`): a camera backed
## out through the fence stands in or just behind the hedge.
func _garden_hedge(f: Frame) -> void:
	var far_edge: float = PAVEMENT_WIDTH * 2.0 + ROAD_WIDTH
	var from: float = -(far_edge + HEDGE_IN + HEDGE_DEPTH)
	# Its foot's shadow strip stops at the timber fence's back (12 out). Its
	# crest on the yard side (PT22-5; PT21-5's round tufts read as pom-poms here).
	_hedge(f, &"fence", from, f.length, HEDGE_IN, HEDGE_IN + HEDGE_DEPTH, HEDGE_IN - 12.0, 0.0, -1)
	var along: float = from - BELT_STREET
	while along < f.length - 450.0:
		_tree(f, along, BELT_GARDEN + _rng.randf_range(0.0, 450.0), _rng.randf_range(380.0, 460.0),
			_rng.randf_range(310.0, 380.0))
		along += _rng.randf_range(520.0, 640.0)

## PT19-2 (REVIEW): the tree models (Sketchfab, CC BY 4.0) drawn in the tree
## slots instead of the code-built crowns: per slot [path, its base scale, the
## triangles it is cut to (ModelLod; the belts are all 14 m out or more)], picked
## by TREE_PICK from a hash of the slot's place in its frame (so both sides, and
## every machine, draw the same trees), turned any way and scaled TREE_SCALE.
## The maple is 6 m as imported (its leaf cards grow with it), drawn a bit taller.
const TREE_MODELS: Array[Array] = [
	["res://art/props/sketchfab/tree_lowpoly.glb", 1.0, 450],
	["res://art/props/sketchfab/tree_lowpoly_b.glb", 1.05, 450],
	["res://art/props/sketchfab/tree_maple.glb", 1.3, 2000],
]
## Which TREE_MODELS row each hash bucket draws where maples may stand (the
## lane ends, a few trees a street): two low-poly trees to a maple. The belts
## draw the low-poly two only: the maple is a sparse tree even whole (4,849
## triangles), at 1,144 a trunk with a thin crown, under 942 its LODs drop the
## trunk and leave leaf cards in the air, and the belts are ~100 trees in the
## approach view (the render gate: whole maples put it at 308k of 300k).
const TREE_PICK: Array[int] = [0, 2, 1, 0, 1, 2]
const TREE_SCALE: Vector2 = Vector2(0.85, 1.15)

## A tree at (along, out): a tree model (PT19-2), or without the models a
## tapered trunk and a crown of a few lumps.
func _tree(f: Frame, along: float, outward: float, trunk: float, radius: float,
		maples: bool = false) -> void:
	var foot: Vector3 = f.at(along, 0.0, outward)
	# Trees are most of the exterior's triangles: they go in a mesh per
	# TREE_CELL square, so the view and the sun's shadow pass can each cull
	# the ones they do not see (P3-6). Everything else stays in `solid`.
	var group: StringName = StringName("trees_%d_%d" % [floori(foot.x / TREE_CELL), floori(foot.z / TREE_CELL)])
	var pick: int = absi(hash(Vector2i(roundi(along), roundi(outward))))
	var row: Array = TREE_MODELS[TREE_PICK[pick % TREE_PICK.size()] if maples else pick % 2]
	var grow: float = float(row[1]) * lerpf(TREE_SCALE.x, TREE_SCALE.y, float((pick >> 4) % 101) / 100.0)
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(float((pick >> 11) % 360))) * Basis.from_scale(Vector3.ONE * grow)
	if _append_textured(group, row[0], Transform3D(turn, foot), row[2]):
		return
	var girth: float = radius * 0.075 + 7.0
	var sides: int = 8
	var top: float = trunk + radius * 0.45
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var n0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var n1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var corners: Array[Vector3] = [foot + n0 * girth * 1.25, foot + n1 * girth * 1.25,
			foot + n1 * girth * 0.6 + Vector3.UP * top, foot + n0 * girth * 0.6 + Vector3.UP * top]
		_quad(group, &"bark", corners, ((n0 + n1) * 0.5).normalized())
	var heart: Vector3 = foot + Vector3.UP * (trunk + radius * 0.8)
	var tint: float = _rng.randf_range(0.86, 1.06)
	# PT15-13: with the theme's leaf-cluster cards the lumps are a smaller dark
	# core (the crown's shadowed inside, so it never reads see-through) and the
	# outline is made of leaf sprays; without them, the P3-7 lumpy blobs.
	var cards: bool = _theme.exterior_materials.has(&"leaves")
	var lumps: int = 5
	for i: int in lumps:
		var angle: float = TAU * float(i) / float(lumps - 1) + _rng.randf_range(-0.4, 0.4)
		var offset: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * radius * _rng.randf_range(0.36, 0.48)
		offset.y = radius * _rng.randf_range(-0.16, 0.12)
		var size: float = radius * _rng.randf_range(0.52, 0.64)
		# The side lumps at 80 faces, the top at 320 (P3-7): the top makes the
		# crown's outline against the sky; the belts are ~70 trees, all at least
		# 14 m out, and at 320 faces each they put two gated views over budget.
		var detail: int = 1
		if i == lumps - 1:
			# The last lump is the top of the crown.
			offset = Vector3(0.0, radius * 0.3, 0.0)
			size = radius * 0.62
			detail = 1 if cards else 2
		if not cards:
			_blob(group, &"crown", heart + offset, Vector3(size, size * 0.86, size), heart, detail, tint)
			continue
		_blob(group, &"crown", heart + offset, Vector3(size, size * 0.86, size) * 0.8, heart, detail, tint * 0.8)
		_leaf_cards(group, heart + offset, size, heart, radius, 14 if i == lumps - 1 else 9, tint)

## PT15-13: `count` leaf-spray cards over a crown lump (centre, size): each a
## square of the theme's `leaves` (alpha-scissor, both sides) standing out of
## the lump's surface, turned at random about its own facing. Its normal leans
## out from the crown's `heart`, so the sprays shade as one mass; vertex colour
## darkens toward the crown's underside.
func _leaf_cards(group: StringName, centre: Vector3, size: float, heart: Vector3, radius: float,
		count: int, tint: float) -> void:
	var tool: SurfaceTool = _tool(group, &"leaves")
	for k: int in count:
		# A direction over the lump, kept off straight down (nobody sees under).
		var dir: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.55, 1.0),
			_rng.randf_range(-1.0, 1.0)).normalized()
		var at: Vector3 = centre + dir * size * _rng.randf_range(0.7, 0.95)
		var half: float = radius * _rng.randf_range(0.26, 0.36)
		# The card's own frame: facing about `dir`, rolled at random.
		var facing: Vector3 = (dir + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.3, 0.3),
			_rng.randf_range(-0.5, 0.5))).normalized()
		var side: Vector3 = facing.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var rise: Vector3 = side.cross(facing).normalized()
		var roll: float = _rng.randf() * TAU
		var u: Vector3 = side * cos(roll) + rise * sin(roll)
		var v: Vector3 = facing.cross(u).normalized()
		var normal: Vector3 = ((at - heart).normalized() * 0.75 + Vector3.UP * 0.25).normalized()
		var low: float = clampf((at.y - heart.y) / radius * 0.5 + 0.5, 0.0, 1.0)
		var shade: float = lerpf(0.62, 1.08, low) * tint
		var colour: Color = Color(shade, shade, shade)
		var corners: Array[Vector3] = [at - u * half - v * half, at + u * half - v * half,
			at + u * half + v * half, at - u * half + v * half]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.set_color(colour)
			tool.set_normal(normal)
			tool.set_uv(uvs[index])
			tool.add_vertex(corners[index])

## A lumpy ball: an icosphere pushed in and out by noise. Its normals lean
## toward `heart` -> surface (when given), so a crown of several lumps shades as
## one mass; its colour darkens toward the underside.
func _blob(group: StringName, key: StringName, centre: Vector3, size: Vector3, heart: Vector3,
		detail: int, tint: float) -> void:
	_sphere(detail)
	var tool: SurfaceTool = _tool(group, key)
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var wobble: float = 0.2 if detail > 1 else 0.1
	for unit: Vector3 in _sphere_points:
		var swell: float = 1.0 + wobble * _noise.get_noise_3dv(unit * 1.7 + centre * 0.013)
		var point: Vector3 = centre + unit * size * swell
		var normal: Vector3 = unit
		if heart != Vector3.ZERO:
			normal = (unit * 0.45 + (point - heart).normalized() * 0.55).normalized()
		var shade: float = lerpf(0.5, 1.08, clampf(unit.y * 0.5 + 0.5, 0.0, 1.0)) * tint
		points.append(point)
		normals.append(normal)
		colours.append(Color(shade, shade, shade))
	for i: int in range(0, _sphere_faces.size(), 3):
		# Clockwise seen from outside (Godot's front face).
		for corner: int in [0, 2, 1]:
			var index: int = _sphere_faces[i + corner]
			tool.set_normal(normals[index])
			tool.set_color(colours[index])
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(points[index])

## The unit icosphere at `detail` subdivisions (1 = 80 faces, 2 = 320), faces
## counter-clockwise seen from outside.
var _sphere_detail: int = -1
func _sphere(detail: int) -> void:
	if detail == _sphere_detail:
		return
	_sphere_detail = detail
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i: int in points.size():
		points[i] = points[i].normalized()
	var faces: Array[int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2,
		10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10,
		8, 6, 7, 9, 8, 1]
	for pass_index: int in detail:
		var next: Array[int] = []
		var mids: Dictionary[int, int] = {}
		for i: int in range(0, faces.size(), 3):
			var corners: Array[int] = [faces[i], faces[i + 1], faces[i + 2]]
			var between: Array[int] = []
			for k: int in 3:
				var a: int = corners[k]
				var b: int = corners[(k + 1) % 3]
				var id: int = mini(a, b) * 100000 + maxi(a, b)
				if not mids.has(id):
					mids[id] = points.size()
					points.append(((points[a] + points[b]) * 0.5).normalized())
				between.append(mids[id])
			next.append_array([corners[0], between[0], between[2], corners[1], between[1], between[0],
				corners[2], between[2], between[1], between[0], between[1], between[2]])
		faces = next
	_sphere_points = PackedVector3Array(points)
	_sphere_faces = PackedInt32Array(faces)

# ---- mesh building ----

## PT19-2: the model at `path` appended to `group` at `place` (its own origin;
## the importer puts it at the base's middle), cut to `max_tris` (ModelLod; 0:
## as it is), each source surface merged by its own material (textures kept), so
## every copy of a model in a group is one draw per material. False when the
## file is not there (the caller keeps its code-built piece).
func _append_textured(group: StringName, path: String, place: Transform3D, max_tris: int = 0) -> bool:
	var pieces: Array = ModelLod.pieces(path)
	if pieces.is_empty():
		return false
	var normal_basis: Basis = place.basis.inverse().transposed()
	for p: int in pieces.size():
		var mesh: Mesh = ModelLod.reduced(pieces[p][0], max_tris)
		# A coarse LOD may have dropped the foot (a trunk's base): stood on what
		# is still drawn.
		var drop: float = (pieces[p][0] as Mesh).get_aabb().position.y - mesh.get_aabb().position.y
		var to_world: Transform3D = place * (pieces[p][1] as Transform3D) * Transform3D(Basis(), Vector3(0.0, drop, 0.0))
		var turn: Basis = normal_basis * (pieces[p][1] as Transform3D).basis.inverse().transposed()
		for s: int in mesh.get_surface_count():
			var key: StringName = StringName("model_%s_%d_%d" % [path.get_file().get_basename(), p, s])
			if not _materials.has(key):
				# PT24-3: the library / graded material the model map names, else its own.
				var own: Material = mesh.surface_get_material(s)
				var library: Material = MaterialLibrary.for_model(path, own)
				_materials[key] = library if library != null else own
			var arrays: Array = mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null \
				else PackedVector3Array()
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null \
				else PackedVector2Array()
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null \
				else PackedFloat32Array()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array()
			var tool: SurfaceTool = _tool(group, key)
			var count: int = indices.size() if indices.size() > 0 else verts.size()
			for n: int in count:
				var i: int = indices[n] if indices.size() > 0 else n
				if i < norms.size():
					tool.set_normal((turn * norms[i]).normalized())
				if i * 4 + 3 < tangents.size():
					var along: Vector3 = (to_world.basis * Vector3(tangents[i * 4], tangents[i * 4 + 1],
						tangents[i * 4 + 2])).normalized()
					tool.set_tangent(Plane(along, tangents[i * 4 + 3]))
				if i < uvs.size():
					tool.set_uv(uvs[i])
				tool.add_vertex(to_world * verts[i])
	return true

## PT19-2: the model at `path` as its own instances (one per mesh of the scene,
## its own materials), so the importer's LODs still apply. Committed with the
## groups. Nothing happens when the file is not there.
## PT20-6: given `paint`, the surfaces whose material is `PAINT_SURFACE` are
## repainted with it (`paint_material`).
func _add_single(path: String, place: Transform3D, paint: Color = Color(-1, 0, 0)) -> void:
	_keep_singles(single_pieces(path, place, paint), path)

## PT22-4: a parked car (`car_pieces`), committed with the groups.
func _add_car(place: Transform3D, paint: Color) -> void:
	_keep_singles(car_pieces(paint, place), SILVER_CAR)

func _keep_singles(views: Array[MeshInstance3D], path: String) -> void:
	for view: MeshInstance3D in views:
		view.name = "exterior_%s_%d" % [path.get_file().get_basename(), _singles.size()]
		view.set_meta(&"model", path) # PT24-4: the style gate's source
		_singles.append(view)

func _tool(group: StringName, key: StringName) -> SurfaceTool:
	if not _tools.has(group):
		_tools[group] = {}
	var keys: Dictionary = _tools[group]
	if not keys.has(key):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		keys[key] = tool
	return keys[key]

## A flat strip on a street, in frame coordinates.
func _surface(f: Frame, key: StringName, a0: float, a1: float, o0: float, o1: float, lift: float) -> void:
	_quad(&"ground", key, [f.at(a0, lift, o0), f.at(a1, lift, o0), f.at(a1, lift, o1), f.at(a0, lift, o1)],
		Vector3.UP)

## A box in frame coordinates, drawing only the faces in `faces`. `top_at`
## overrides the height the top face is drawn at (a kerb a hair above the
## pavement it sits in). `upright` turns the texture a quarter (vertical planks).
func _box(f: Frame, group: StringName, key: StringName, a0: float, a1: float, u0: float, u1: float,
		o0: float, o1: float, faces: int, top_at: float = 0.0, upright: bool = false) -> void:
	var top: float = top_at if top_at > 0.0 else u1
	if faces & F_UP:
		_quad(group, key, [f.at(a0, top, o0), f.at(a1, top, o0), f.at(a1, top, o1), f.at(a0, top, o1)],
			Vector3.UP, upright)
	if faces & F_DOWN:
		_quad(group, key, [f.at(a0, u0, o0), f.at(a1, u0, o0), f.at(a1, u0, o1), f.at(a0, u0, o1)],
			Vector3.DOWN, upright)
	if faces & F_IN:
		_quad(group, key, [f.at(a0, u0, o0), f.at(a1, u0, o0), f.at(a1, u1, o0), f.at(a0, u1, o0)],
			-f.out, upright)
	if faces & F_OUT:
		_quad(group, key, [f.at(a0, u0, o1), f.at(a1, u0, o1), f.at(a1, u1, o1), f.at(a0, u1, o1)],
			f.out, upright)
	if faces & F_ALONG_LO:
		_quad(group, key, [f.at(a0, u0, o0), f.at(a0, u0, o1), f.at(a0, u1, o1), f.at(a0, u1, o0)],
			-f.dir, upright)
	if faces & F_ALONG_HI:
		_quad(group, key, [f.at(a1, u0, o0), f.at(a1, u0, o1), f.at(a1, u1, o1), f.at(a1, u1, o0)],
			f.dir, upright)

## One flat quad with world-position UVs (ShellBuilder's convention), wound to
## face along `normal`.
func _quad(group: StringName, key: StringName, corners: Array[Vector3], normal: Vector3,
		upright: bool = false) -> void:
	var tool: SurfaceTool = _tool(group, key)
	var turning: float = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal)
	var order: Array[int] = ShellBuilder.QUAD_TURNED if turning > 0.0 else ShellBuilder.QUAD_AS_IS
	for index: int in order:
		var uv: Vector2 = ShellBuilder._uv(corners[index], normal)
		tool.set_normal(normal)
		tool.set_uv(Vector2(uv.y, uv.x) if upright else uv)
		if group == &"fence":
			tool.set_uv2(_cut)
		tool.add_vertex(corners[index])

func _commit() -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	var groups: Array[StringName] = _tools.keys()
	groups.sort()
	for group: StringName in groups:
		var mesh: ArrayMesh = ArrayMesh.new()
		var keys: Array = _tools[group].keys()
		keys.sort()
		for key: StringName in keys:
			var tool: SurfaceTool = _tools[group][key]
			tool.set_material(_material(group, key))
			tool.commit(mesh)
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "exterior_%s" % group
		view.mesh = mesh
		view.layers = WorldBackdrop.OUTDOOR_LAYER
		if group != &"solid" and group != &"street" and not String(group).begins_with("trees_"):
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _group_origin.has(group):
			view.position = _group_origin[group]
			if String(group).begins_with("shrubsfar_"):
				view.visibility_range_begin = SHRUB_NEAR
				view.visibility_range_end = SHRUB_FAR
			else:
				view.visibility_range_end = SHRUB_NEAR
		nodes.append(view)
		if group == &"fence":
			# The cut-away never takes the fence's shadow with it.
			var shadow: MeshInstance3D = MeshInstance3D.new()
			shadow.name = "exterior_fence_shadow"
			shadow.mesh = mesh
			shadow.material_override = _plain(Color.WHITE, 1.0)
			shadow.material_override.resource_name = "fence_shadow_caster"
			shadow.layers = WorldBackdrop.OUTDOOR_LAYER
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			nodes.append(shadow)
	nodes.append_array(_singles)
	return nodes

## Built-in looks for names the theme does not list.
const FALLBACK: Dictionary[StringName, Color] = {
	&"pavement": Color(0.6, 0.58, 0.54), &"kerb": Color(0.66, 0.65, 0.62),
	&"asphalt": Color(0.24, 0.24, 0.25), &"road_line": Color(0.82, 0.81, 0.76),
	&"gravel": Color(0.6, 0.57, 0.51), &"soil": Color(0.25, 0.19, 0.14),
	&"fence_wood": Color(0.45, 0.33, 0.23), &"fence_post": Color(0.36, 0.27, 0.19),
	&"fence_steel": Color(0.1, 0.105, 0.11), &"fence_cap": Color(0.72, 0.69, 0.63),
	&"cap": Color(0.72, 0.69, 0.63), &"hedge": Color(0.2, 0.33, 0.17),
	&"hedge_body": Color(0.42, 0.52, 0.2),
	&"crown": Color(0.25, 0.4, 0.2), &"bark": Color(0.33, 0.27, 0.21),
	&"render": Color(0.84, 0.81, 0.74), &"door": Color(0.2, 0.22, 0.25),
	&"yard": Color(0.36, 0.5, 0.3),
	&"patio": Color(0.72, 0.62, 0.5), &"patio_edge": Color(0.4, 0.37, 0.33),
}

func _material(group: StringName, key: StringName) -> Material:
	# One material per key, except the fence's cut-away copies.
	var id: StringName = StringName("%s/%s" % [group, key]) if group == &"fence" else key
	if _materials.has(id):
		return _materials[id]
	if key == &"street_paint" or key == &"street_glass" or key == &"street_gloss":
		_materials[id] = street_material(key, _theme)
		return _materials[id]
	if key == &"hedge_shadow":
		# PT21-5: a dark film on the ground, its alpha in the vertex colour.
		var film: StandardMaterial3D = _plain(Color.BLACK, 1.0)
		film.resource_name = "hedge_shadow"
		film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		film.vertex_color_use_as_albedo = true
		_materials[id] = film
		return film
	if key == &"hedge_fringe":
		var cards: ShaderMaterial = ShaderMaterial.new()
		cards.shader = FRINGE
		var body: StandardMaterial3D = _theme.exterior_materials.get(&"hedge_body", null)
		# The hedge's own green and leaves (PT22-5: the trees' round leaf spray
		# read as separate pom-poms).
		var green: Color = body.albedo_color if body != null else FALLBACK[&"hedge_body"]
		cards.set_shader_parameter(&"albedo", green)
		if body != null and body.albedo_texture != null:
			cards.set_shader_parameter(&"albedo_texture", body.albedo_texture)
		_materials[id] = cards
		return cards
	var source: StandardMaterial3D = null
	match key:
		&"brick", &"fence_brick": source = _theme.wall_outside
		&"roof": source = _theme.roof
		&"trim": source = _theme.trim
		&"glass": source = _theme.glass
		&"cap": source = _theme.exterior_materials.get(&"fence_cap", null)
		&"yard": source = _theme.floors.get(&"yard", null)
		_: source = _theme.exterior_materials.get(key, null)
	if source == null:
		source = _plain(FALLBACK.get(key, Color(0.6, 0.6, 0.6)), 0.9)
		source.resource_name = String(key)
		if key == &"crown" or key == &"hedge_body":
			source.vertex_color_use_as_albedo = true
	var made: Material = source
	if group == &"fence":
		var cut: ShaderMaterial = ShaderMaterial.new()
		cut.shader = CUTAWAY
		cut.set_shader_parameter(&"albedo", source.albedo_color)
		cut.set_shader_parameter(&"use_texture", source.albedo_texture != null)
		cut.set_shader_parameter(&"use_vertex_colour", source.vertex_color_use_as_albedo)
		if source.albedo_texture != null:
			cut.set_shader_parameter(&"albedo_texture", source.albedo_texture)
		cut.set_shader_parameter(&"uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
		cut.set_shader_parameter(&"roughness", source.roughness)
		cut.set_shader_parameter(&"metallic", source.metallic)
		made = cut
	_materials[id] = made
	return made

static func _plain(colour: Color, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	return material
