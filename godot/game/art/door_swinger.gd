extends Node3D
## PT19-3: the doors in the level's doorways (LevelDef.doorways), drawn only.
## Every door opening gets two leaves, one hinged at each jamb (a 240 opening
## with one leaf would sweep 240 into the room); the front door is the Sketchfab
## double door cut down its middle, the rest the interior door model fitted to
## half the opening. The frame is the shell's casing (ShellBuilder), already on
## every opening. Walk-through windows get no door.
##
## A door swings open when a drawn body's feet come within OPEN_REACH of the
## opening (on its floor), away from the nearest body, and closes when nobody
## is near. Each leaf eases on a critically damped spring; a leaf whose
## remaining sweep (the quarter circle between where it is and where it is
## going) holds a body stays where it is. The side a door opens to is chosen
## only while it is shut, so it never flips through someone walking through.
##
## Presentation only: no collision, no camera body, nothing reaches the sim or
## the network. Every machine moves its doors from its own drawn bodies.

const LEAF_MODEL: String = "res://art/props/sketchfab/door_interior_a.glb"
const FRONT_MODEL: String = "res://art/props/sketchfab/doors_front_double.glb"
## Triangle caps (ModelLod): 44 interior leaves are in view from inside a house.
const LEAF_TRIS: int = 260
const FRONT_TRIS: int = 1100
## The front model's frame (jambs, and the head's ends) is dropped: the shell's
## casing frames the opening. PT19-4 REDO, measured: each leaf's slab (z 0..3.9)
## runs to |x| 92.98, the jambs' inner faces stand at 92.87, the jambs run to
## 98.5 and the head (y 213..219) to 94..98. PT19-3 dropped only triangles WHOLLY
## past 92.5, so the head's ends stayed, each half's box ran to 98.5 and the
## fitted leaf fell 7 % short of the casing (daylight at both jambs); a cut at
## 86 (the cut-off session) took each leaf's outer stile and top rail with it (a
## band over the leaves). Now any triangle with a corner past FRONT_JAMB_X goes,
## and so does the jambs' inner face (wholly past FRONT_JAMB_FACE, and deeper
## than the slab, FRONT_SLAB_Z).
const FRONT_JAMB_X: float = 93.2
const FRONT_JAMB_FACE: float = 92.8
const FRONT_SLAB_Z: Vector2 = Vector2(-0.5, 4.5)
## A front-model triangle reaching past this either side of the middle belongs
## to neither leaf (the frame's head and sill).
const FRONT_MIDDLE: float = 3.0
## The leaf model's depth, scaled (its slab is 11 thick, handles 22 across).
const LEAF_DEPTH_SCALE: float = 0.7
## Gaps: off the floor, under the head, at each jamb and between the leaves.
const FLOOR_GAP: float = 1.5
const HEAD_GAP: float = 1.0
const EDGE_GAP: float = 1.0
## Each leaf runs this far past the opening's middle (round 1: 0.4 still showed
## a crack of sky down the meeting edge), and the high leaf sits this far off the
## wall's middle plane so the overlapping faces do not fight.
const MEET_OVERLAP: float = 2.0
const MEET_OFFSET: float = 0.6

## A body's feet this close (horizontally, to the opening) opens the door.
const OPEN_REACH: float = 180.0
## Feet counted for a doorway from this far below its floor to this far above.
const FLOOR_BELOW: float = 80.0
const FLOOR_ABOVE: float = 200.0
## A body's radius for the sweep test.
const BODY_RADIUS: float = 25.0
## Spring rates (1/s): open about 90 % in 0.25 s, close about 90 % in 0.55 s.
const OPEN_RATE: float = 16.0
const CLOSE_RATE: float = 7.0
const STEP: float = 0.01
const SHUT: float = 0.02
## Leaves are not drawn past these distances (cm): the inside doors only matter
## from inside, the front and outside doors also from the street.
const INSIDE_RANGE: float = 2000.0
const OUTSIDE_RANGE: float = 4000.0

class Leaf:
	var pivot: Node3D = null
	var base: float = 0.0
	## Pivot yaw sign that swings the leaf toward side -1 / +1 (index 0 / 1).
	var swing: Array[float] = [1.0, 1.0]
	var hinge: Vector2 = Vector2.ZERO
	## Along the closed leaf, from the hinge, in xz.
	var along: Vector2 = Vector2.ZERO
	var width: float = 0.0
	var amount: float = 0.0
	var speed: float = 0.0

class Door:
	var box: AABB = AABB()
	var thin: int = 0
	var floor_y: float = 0.0
	## May open toward side -1 / +1 (index 0 / 1): nothing solid in the sweep.
	var allowed: Array[bool] = [true, true]
	var side: int = 1
	var leaves: Array[Leaf] = []

var _doors: Array[Door] = []
## `--door-slow=N` (captures only): the springs run N times slower, so a frame
## can catch a leaf part way (a stand-in's first frames hitch past a real swing).
var _rate_scale: float = 1.0

## The doors for `level`'s doorways, or null when the level has none.
static func build(level: MatchLevel, theme: ArtTheme) -> Node3D:
	if level.level == null or level.level.doorways.is_empty():
		return null
	var made: Node3D = (load("res://game/art/door_swinger.gd") as GDScript).new()
	made.name = "doors"
	made.call(&"_build", level, theme)
	return made

func _build(level: MatchLevel, theme: ArtTheme) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--door-slow=") and float(arg.get_slice("=", 1)) > 0.0:
			_rate_scale = 1.0 / float(arg.get_slice("=", 1))
	var leaf_mesh: Mesh = _first_mesh(LEAF_MODEL)
	if leaf_mesh != null:
		leaf_mesh = ModelLod.reduced(leaf_mesh, LEAF_TRIS)
	var front_mesh: Mesh = _first_mesh(FRONT_MODEL)
	var front_halves: Array[Mesh] = []
	if front_mesh != null:
		front_halves = _halves(ModelLod.reduced(front_mesh, FRONT_TRIS))
	var defs: LevelDef = level.level
	for i: int in defs.doorways.size():
		var kind: StringName = defs.doorway_kinds[i] if i < defs.doorway_kinds.size() else &"interior"
		if kind == &"window":
			continue
		var front: bool = kind == &"front" and front_halves.size() == 2
		if not front and leaf_mesh == null:
			continue
		var door: Door = _door(defs.doorways[i], level)
		var outward: float = _outside_sign(door, level) if front else 0.0
		for right: int in 2:
			var mesh: Mesh = front_halves[right] if front else leaf_mesh
			door.leaves.append(_leaf(door, mesh, right == 1, front, outward, theme,
				INSIDE_RANGE if kind == &"interior" else OUTSIDE_RANGE))
		_doors.append(door)
	var one_way: int = 0
	var stuck: int = 0
	for door: Door in _doors:
		if not door.allowed[0] or not door.allowed[1]:
			one_way += 1
			if not door.allowed[0] and not door.allowed[1]:
				stuck += 1
				print("doors: %s cannot swing either way" % door.box)
	print("doors: %d doors, %d leaves, %d open one way only, %d never" % [_doors.size(),
		_doors.size() * 2, one_way, stuck])

func _door(opening: AABB, level: MatchLevel) -> Door:
	var door: Door = Door.new()
	door.box = opening
	door.thin = 0 if opening.size.x < opening.size.z else 2
	door.floor_y = opening.position.y
	var along: int = 2 if door.thin == 0 else 0
	var half: float = opening.size[along] * 0.5
	var mid: float = opening.get_center()[door.thin]
	for s: int in 2:
		var sign: float = -1.0 if s == 0 else 1.0
		var sweep: AABB = opening
		sweep.position.y += 5.0
		sweep.size.y -= 10.0
		sweep.position[door.thin] = mid if sign > 0.0 else mid - half
		sweep.size[door.thin] = half
		sweep = sweep.grow(-1.0)
		for blocker: AABB in level.collision.blockers:
			if blocker.intersects(sweep):
				door.allowed[s] = false
				break
	return door

## Which side of a front door is outdoors: -1 or +1 along its thin axis (the
## side whose probe point is in no indoor room).
func _outside_sign(door: Door, level: MatchLevel) -> float:
	var probe: Vector3 = door.box.get_center()
	probe[door.thin] = door.box.end[door.thin] + 40.0
	for zone: ZoneDef in level.zones:
		if not zone.outdoor and zone.bounds.has_point(probe):
			return -1.0
	return 1.0

## One leaf: hinged at the opening's low (or, `right`, high) jamb, closed across
## its half of the opening. `outward` (front door only) turns the model's face
## (+z) to that side.
func _leaf(door: Door, mesh: Mesh, right: bool, front: bool, outward: float, theme: ArtTheme,
		range_end: float) -> Leaf:
	var leaf: Leaf = Leaf.new()
	var along: int = 2 if door.thin == 0 else 0
	var o0: float = door.box.position[along]
	var o1: float = door.box.end[along]
	# The two leaves meet with a hair's overlap: a gap showed the lawn behind a
	# shut outside door as a bright line.
	leaf.width = (o1 - o0) * 0.5 - EDGE_GAP + MEET_OVERLAP
	var height: float = door.box.size.y - FLOOR_GAP - HEAD_GAP
	# The pivot's +x runs along the closed leaf from its hinge.
	var left_base: float = 0.0 if along == 0 else -PI * 0.5
	leaf.base = left_base + (PI if right else 0.0)
	var hinge: Vector3 = door.box.get_center()
	hinge[along] = (o1 - EDGE_GAP) if right else (o0 + EDGE_GAP)
	hinge.y = door.floor_y + FLOOR_GAP
	if right:
		hinge[door.thin] += MEET_OFFSET
	leaf.hinge = Vector2(hinge.x, hinge.z)
	var dir: Vector3 = Basis(Vector3.UP, leaf.base) * Vector3.RIGHT
	leaf.along = Vector2(dir.x, dir.z)
	for s: int in 2:
		var sign: float = -1.0 if s == 0 else 1.0
		var swung: Vector3 = Basis(Vector3.UP, leaf.base + PI * 0.5) * Vector3.RIGHT
		leaf.swing[s] = 1.0 if swung[door.thin] * sign > 0.0 else -1.0

	var bounds: AABB = mesh.get_aabb()
	var scale: Vector3 = Vector3(leaf.width / bounds.size.x, height / bounds.size.y,
		LEAF_DEPTH_SCALE if not front else 1.0)
	var model: Basis = Basis.from_scale(scale)
	if front:
		# The model's face (+z) as the pivot carries it, out of the left leaf's yaw.
		var face: Vector3 = Basis(Vector3.UP, left_base) * Vector3.BACK
		if face[door.thin] * outward < 0.0:
			model = model * Basis.from_scale(Vector3(1.0, 1.0, -1.0))
	# The hinge edge: the interior model's low x (its handle is at high x); the
	# front halves' outer edges (the right half is turned to run along +x).
	var hinge_x: float = bounds.position.x
	if front and right:
		model = Basis(Vector3.UP, PI) * model
		hinge_x = bounds.end.x
	# PT19-4: a front half's depth is taken about the whole model's middle (z 0,
	# where its frame was centred), not the half's: without the jambs a half is
	# only the slab in front of it (z 0..7.3), and centred on that the leaf sat
	# 3.65 cm deeper in the opening and the head's soffit showed over it as a band.
	var hinge_point: Vector3 = Vector3(hinge_x, bounds.position.y, 0.0 if front else bounds.get_center().z)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(model, -(model * hinge_point))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = range_end
	theme.dress(view, theme.prop)
	leaf.pivot = Node3D.new()
	leaf.pivot.position = hinge
	leaf.pivot.rotation = Vector3(0.0, leaf.base, 0.0)
	leaf.pivot.add_child(view)
	add_child(leaf.pivot)
	return leaf

## Moves every door for this frame from the drawn bodies' feet.
func update(feet: PackedVector3Array, delta: float) -> void:
	if delta <= 0.0:
		return
	for door: Door in _doors:
		_swing(door, feet, delta)

func _swing(door: Door, feet: PackedVector3Array, delta: float) -> void:
	var near: float = INF
	var nearest: Vector3 = Vector3.ZERO
	var on_floor: PackedVector2Array = PackedVector2Array()
	for foot: Vector3 in feet:
		if foot.y < door.floor_y - FLOOR_BELOW or foot.y > door.floor_y + FLOOR_ABOVE:
			continue
		on_floor.append(Vector2(foot.x, foot.z))
		var dx: float = maxf(maxf(door.box.position.x - foot.x, foot.x - door.box.end.x), 0.0)
		var dz: float = maxf(maxf(door.box.position.z - foot.z, foot.z - door.box.end.z), 0.0)
		var d: float = sqrt(dx * dx + dz * dz)
		if d < near:
			near = d
			nearest = foot
	var want: bool = near <= OPEN_REACH
	var shut: bool = true
	for leaf: Leaf in door.leaves:
		if leaf.amount > SHUT:
			shut = false
	if shut and want:
		var mid: float = door.box.get_center()[door.thin]
		door.side = 0 if nearest[door.thin] > mid else 1
		if not door.allowed[door.side]:
			door.side = 1 - door.side
	if not door.allowed[door.side]:
		want = false
	var target: float = 1.0 if want else 0.0
	var side_dir: Vector2 = Vector2.ZERO
	if door.thin == 0:
		side_dir.x = -1.0 if door.side == 0 else 1.0
	else:
		side_dir.y = -1.0 if door.side == 0 else 1.0
	for leaf: Leaf in door.leaves:
		if absf(leaf.amount - target) < 0.0005 and absf(leaf.speed) < 0.001:
			continue
		if _blocked(leaf, side_dir, target, on_floor):
			leaf.speed = 0.0
			continue
		var rate: float = (OPEN_RATE if target > leaf.amount else CLOSE_RATE) * _rate_scale
		var left: float = delta
		while left > 0.0:
			var dt: float = minf(left, STEP)
			leaf.speed += (rate * rate * (target - leaf.amount) - 2.0 * rate * leaf.speed) * dt
			leaf.amount = clampf(leaf.amount + leaf.speed * dt, 0.0, 1.0)
			left -= dt
		leaf.pivot.rotation.y = leaf.base + leaf.amount * PI * 0.5 * leaf.swing[door.side]

## True when a body stands in the quarter circle `leaf` would sweep going from
## where it is to `target` (both on the door's side `side_dir`).
func _blocked(leaf: Leaf, side_dir: Vector2, target: float, bodies: PackedVector2Array) -> bool:
	var from: float = leaf.amount * PI * 0.5
	var to: float = target * PI * 0.5
	for body: Vector2 in bodies:
		var q: Vector2 = body - leaf.hinge
		var r: float = q.length()
		if r < 1.0 or r > leaf.width + BODY_RADIUS:
			continue
		var angle: float = atan2(q.dot(side_dir), q.dot(leaf.along))
		var margin: float = asin(minf(BODY_RADIUS / r, 1.0))
		if angle >= minf(from, to) - margin and angle <= maxf(from, to) + margin:
			return true
	return false

## The first mesh of a model file (ModelLod.pieces), or null.
static func _first_mesh(path: String) -> Mesh:
	for piece: Array in ModelLod.pieces(path):
		return piece[0] as Mesh
	return null

## The front double door cut down its middle (x = 0): [left, right], each
## without the frame jambs past FRONT_JAMB_X.
static func _halves(mesh: Mesh) -> Array[Mesh]:
	var halves: Array[Mesh] = []
	for right: int in 2:
		var cut: ArrayMesh = ArrayMesh.new()
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array(range(verts.size()))
			var kept: PackedInt32Array = PackedInt32Array()
			for t: int in range(0, indices.size(), 3):
				var a: Vector3 = verts[indices[t]]
				var b: Vector3 = verts[indices[t + 1]]
				var c: Vector3 = verts[indices[t + 2]]
				if absf(a.x) >= FRONT_JAMB_X or absf(b.x) >= FRONT_JAMB_X or absf(c.x) >= FRONT_JAMB_X:
					continue
				if minf(absf(a.x), minf(absf(b.x), absf(c.x))) >= FRONT_JAMB_FACE \
						and (minf(a.z, minf(b.z, c.z)) < FRONT_SLAB_Z.x or maxf(a.z, maxf(b.z, c.z)) > FRONT_SLAB_Z.y):
					continue
				# Round 1: the frame's head and sill run across both leaves; in one
				# half they doubled its box and drew that leaf at half its width.
				if minf(a.x, minf(b.x, c.x)) < -FRONT_MIDDLE and maxf(a.x, maxf(b.x, c.x)) > FRONT_MIDDLE:
					continue
				if ((a.x + b.x + c.x) > 0.0) != (right == 1):
					continue
				kept.append(indices[t])
				kept.append(indices[t + 1])
				kept.append(indices[t + 2])
			if kept.is_empty():
				continue
			# Only the vertices the half uses, so its box is the half's.
			cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ModelLod._compact(arrays, kept))
			cut.surface_set_material(cut.get_surface_count() - 1, mesh.surface_get_material(s))
		halves.append(cut)
	return halves
