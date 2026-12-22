extends Node3D
## PT19-3: the doors in the level's doorways (LevelDef.doorways), drawn only.
## Every inside door and the front door get two leaves, one hinged at each jamb
## (a 240 opening with one leaf would sweep 240 into the room); the front door
## is the Sketchfab double door cut down its middle, the inside doors the
## interior door model fitted to half the opening. The frame is the shell's
## casing (ShellBuilder), already on every opening.
##
## PT21-3: an inside door swings into ONE room only (LevelDef.doorway_rest_face)
## and its leaves come to rest flat against that room's wall, a half turn from
## shut, so they are hinged just off that face. The front door still opens a
## quarter turn either way. Every walk-through window and outside door gets a
## static sliding glass door on its INSIDE face: a frame wider than the opening
## and both panels slid aside over the wall, so the walkable gap keeps its full
## width (`_slider`). Nothing is drawn on the outside face of a wall.
##
## A door swings open when a drawn body's feet come within OPEN_REACH of the
## opening (on its floor), away from the nearest body, and closes when nobody
## is near. Each leaf eases on a critically damped spring; a leaf whose
## remaining sweep (the arc between where it is and where it is going) holds a
## body stays where it is. The side a front door opens to is chosen only while
## it is shut, so it never flips through someone walking through.
##
## Presentation only: no collision, no camera body, nothing reaches the sim or
## the network. Every machine builds its doors from the level and moves them
## from its own drawn bodies.

const LEAF_MODEL: String = "res://art/props/sketchfab/door_interior_a.glb"
const FRONT_MODEL: String = "res://art/props/sketchfab/doors_front_double.glb"
## PT21-3: the sliding glass door, as two files of one model: the frame (with
## its fixed leaf, which is dropped) and the sliding leaf.
const SLIDE_FRAME_MODEL: String = "res://art/props/sketchfab/sliding_glass_door_frame.glb"
const SLIDE_PANEL_MODEL: String = "res://art/props/sketchfab/sliding_glass_door_panel.glb"
## Triangle cap per panel (ModelLod); 24 panels in the level.
const PANEL_TRIS: int = 140
## ... and on the whole frame model before its track and jambs are cut out.
const FRAME_TRIS: int = 300
## In the frame model (cm): the head track is everything at or above HEAD_BAND_Y,
## a jamb everything at or past JAMB_BAND_X either side; the panels' tops and
## the track's underside are at MODEL_TRACK_Y, the frame MODEL_DEPTH deep.
const HEAD_BAND_Y: float = 215.9
const JAMB_BAND_X: float = 92.9
const MODEL_TRACK_Y: float = 216.0
const MODEL_DEPTH: float = 14.0
## The track's underside stands this far over the opening's head (it never
## crosses the gap), the frame this far off the wall (the casing's depth), a
## panel this much wider than half the opening, stacked panels this far apart.
const TRACK_LIFT: float = 2.0
const PANEL_OVERLAP: float = 4.0
const STACK_GAP: float = 1.0
## PT21-4 REDO: the pane's look (a dark cool tint, alpha 0.2, a faint diagonal
## sheen): at 0.3 alpha in the street glass's light grey the parked panels read
## as opaque boards.
const SLIDE_GLASS_SHADER: Shader = preload("res://game/art/slide_glass.gdshader")
## An inside door's hinge line stands this far off its rest face: the casing's
## depth plus half the leaf's depth across its handles (22 x LEAF_DEPTH_SCALE),
## so a leaf at rest lies flat on the wall with its handles clear of it.
const LEAF_REST_OFF: float = 10.0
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
## PT21-6: the leaves' slabs end at y 199.4; the frame's head (y 213..219) left
## pieces inside each half that stretched its box to 216-219, so each leaf was
## fitted 9 % short and a band of sky showed over the shut door. A triangle
## wholly above this goes.
const FRONT_HEAD_Y: float = 205.0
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
## PT21-7 (PT21-6 redo): an inside leaf hangs LEAF_REST_OFF off the wall face, so
## a leaf only as wide as the opening left a gap at its jamb edge: seen at an
## angle, the next room showed between the leaf and the casing. It laps this far
## past the jamb instead (its hinge moves out with it).
const JAMB_LAP: float = 5.0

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
	## How far it turns open: a quarter turn (front door) or a half (inside doors).
	var sweep: float = PI * 0.5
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
	## PT21-6: the light patch inside this doorway (RoomShading), or null; its
	## strength follows how far the leaves are open.
	var light: StandardMaterial3D = null

var _doors: Array[Door] = []
## PT21-3: the sliding door's pieces (null when the model is missing) and counts.
var _panel: Mesh = null
var _head: Mesh = null
var _jambs: Array[Mesh] = []
var _glass: Material = null
var _sliders: int = 0
var _stacked: int = 0
var _bare: int = 0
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
	_slide_parts()
	for i: int in defs.doorways.size():
		var kind: StringName = defs.doorway_kinds[i] if i < defs.doorway_kinds.size() else &"interior"
		if kind == &"window" or kind == &"outer":
			_slider(defs, i, theme)
			continue
		var front: bool = kind == &"front" and front_halves.size() == 2
		if not front and leaf_mesh == null:
			continue
		var door: Door = _door(defs.doorways[i], level)
		var outward: float = _outside_sign(door, level) if front else 0.0
		var face: float = 0.0
		if not front:
			# PT21-3: into one room only, if its sweep is clear.
			face = defs.doorway_rest_face(i)
			var clear: bool = defs.doorway_swing_clear(i, face)
			door.allowed = [face < 0.0 and clear, face > 0.0 and clear]
			door.side = 0 if face < 0.0 else 1
		for right: int in 2:
			var mesh: Mesh = front_halves[right] if front else leaf_mesh
			door.leaves.append(_leaf(door, mesh, right == 1, front, outward, theme,
				INSIDE_RANGE if kind == &"interior" else OUTSIDE_RANGE, face))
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
	print("doors: %d sliding glass doors, %d with both panels on one side, %d frame only" % [
		_sliders, _stacked, _bare])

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
## (+z) to that side. `face` (an inside door's rest face, 0 for the front door)
## hangs it LEAF_REST_OFF off that face, to turn a half turn and lie on the wall.
func _leaf(door: Door, mesh: Mesh, right: bool, front: bool, outward: float, theme: ArtTheme,
		range_end: float, face: float = 0.0) -> Leaf:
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
	var off_face: float = 1.0
	if face != 0.0:
		leaf.sweep = PI
		off_face = face
		leaf.width += EDGE_GAP + JAMB_LAP
		hinge[along] = (o1 + JAMB_LAP) if right else (o0 - JAMB_LAP)
		hinge[door.thin] = (door.box.end[door.thin] if face > 0.0 else door.box.position[door.thin]) \
			+ face * LEAF_REST_OFF
	if right:
		hinge[door.thin] += MEET_OFFSET * off_face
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
		var model_face: Vector3 = Basis(Vector3.UP, left_base) * Vector3.BACK
		if model_face[door.thin] * outward < 0.0:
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
	# PT21-6: the front door's leaves stop the sun (it lit the hall floor through
	# the shut door); the inside doors never stand in it.
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if front \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = range_end
	theme.dress(view, theme.prop)
	leaf.pivot = Node3D.new()
	leaf.pivot.position = hinge
	leaf.pivot.rotation = Vector3(0.0, leaf.base, 0.0)
	leaf.pivot.add_child(view)
	add_child(leaf.pivot)
	return leaf

## PT21-3: the sliding door's pieces, once: the sliding leaf (capped), and from
## the frame model only its head track and its two jambs (its fixed leaf and its
## floor track are dropped: neither may cross the walkable gap).
func _slide_parts() -> void:
	var panel: Mesh = _first_mesh(SLIDE_PANEL_MODEL)
	var frame: Mesh = _first_mesh(SLIDE_FRAME_MODEL)
	if panel == null or frame == null:
		return
	# The theme's glass is opaque (car and street windows); a panel parked over a
	# wall must show the wall through it. The pane is two facing quads: the
	# shader culls back faces, so a view crosses two layers of alpha (not four).
	var glass: ShaderMaterial = ShaderMaterial.new()
	glass.resource_name = "slide_glass"
	glass.shader = SLIDE_GLASS_SHADER
	_glass = glass
	_panel = ModelLod.reduced(panel, PANEL_TRIS)
	# Cut from a reduced frame: the full one's track and jambs are ~2,200 triangles.
	frame = ModelLod.reduced(frame, FRAME_TRIS)
	_head = _band(frame,func(v: Vector3) -> bool: return v.y >= HEAD_BAND_Y)
	_jambs = [_band(frame, func(v: Vector3) -> bool: return v.x <= -JAMB_BAND_X),
		_band(frame, func(v: Vector3) -> bool: return v.x >= JAMB_BAND_X)]

## The triangles of `mesh` whose three corners all pass `keep`, glass left out.
static func _band(mesh: Mesh, keep: Callable) -> ArrayMesh:
	var cut: ArrayMesh = ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(s)
		if _is_glass(material):
			continue
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array(range(verts.size()))
		var kept: PackedInt32Array = PackedInt32Array()
		for t: int in range(0, indices.size(), 3):
			if keep.call(verts[indices[t]]) and keep.call(verts[indices[t + 1]]) \
					and keep.call(verts[indices[t + 2]]):
				kept.append(indices[t])
				kept.append(indices[t + 1])
				kept.append(indices[t + 2])
		if kept.is_empty():
			continue
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ModelLod._compact(arrays, kept))
		cut.surface_set_material(cut.get_surface_count() - 1, material)
	return cut

static func _is_glass(material: Material) -> bool:
	return material != null and material.resource_name.to_lower().contains("window")

## PT21-3: a static sliding glass door on doorway `i`'s inside face
## (LevelDef.doorway_rest_face): the frame CASING-deep off the wall, its head
## track TRACK_LIFT over the opening's head, and the two panels slid fully aside
## over the wall, one past each jamb, so the gap stays the opening's full width.
## A side where a panel would run into anything (a corner, a stair, furniture, a
## prop) gives its panel to the other side, the two stacked STACK_GAP apart; if
## both sides are taken there is a frame and no panel. One mesh per door, one
## surface per material; no collision.
func _slider(defs: LevelDef, i: int, theme: ArtTheme) -> void:
	if _panel == null:
		return
	var box: AABB = defs.doorways[i]
	var thin: int = 0 if box.size.x < box.size.z else 2
	var along: int = 2 - thin
	var face: float = defs.doorway_rest_face(i)
	var plane: float = box.end[thin] if face > 0.0 else box.position[thin]
	var o0: float = box.position[along]
	var o1: float = box.end[along]
	var floor_y: float = box.position.y
	var stand_off: float = theme.casing_depth
	var k: float = (box.end.y + TRACK_LIFT - floor_y) / MODEL_TRACK_Y
	var panel_bounds: AABB = _panel.get_aabb()
	var head_bounds: AABB = _head.get_aabb()
	var jamb_w: float = _jambs[0].get_aabb().size.x
	var panel_w: float = (o1 - o0) * 0.5 + PANEL_OVERLAP
	# Which sides of the opening are free for a panel (and its end of the frame):
	# the rest strips (LevelDef, DOORWAY_REST_DEPTH out, a leaf + margin along).
	var free: Array[bool] = defs.doorway_panel_sides(i)
	var layers: int = 1
	var lows: int = 1 if free[0] else 0
	var highs: int = 1 if free[1] else 0
	if lows + highs == 1:
		lows *= 2
		highs *= 2
		layers = 2
		_stacked += 1
	elif lows + highs == 0:
		_bare += 1
		print("doors: sliding door %s %s has no room for a panel either side: frame only" % [
			defs.doorway_kinds[i], box])
	_sliders += 1
	var depth: float = MODEL_DEPTH * layers + STACK_GAP * (layers - 1)
	var near_face: float = plane + face * stand_off
	var frame_lo: float = o0 - (panel_w if lows > 0 else 0.0) - jamb_w
	var frame_hi: float = o1 + (panel_w if highs > 0 else 0.0) + jamb_w
	var parts: Array = []
	# Head track, stretched along the whole frame; jambs at its two ends.
	parts.append([_head, _fit(head_bounds, along, thin, face, frame_lo, frame_hi - frame_lo,
		floor_y, k, near_face, depth, false)])
	parts.append([_jambs[0], _fit(_jambs[0].get_aabb(), along, thin, face, frame_lo, jamb_w,
		floor_y, k, near_face, depth, false)])
	parts.append([_jambs[1], _fit(_jambs[1].get_aabb(), along, thin, face, frame_hi - jamb_w, jamb_w,
		floor_y, k, near_face, depth, false)])
	# Panels: the handle edge (the model's +x) toward the opening.
	for layer: int in maxi(lows, highs):
		var at_face: float = near_face + face * (layer * (MODEL_DEPTH + STACK_GAP)
			+ (MODEL_DEPTH - panel_bounds.size.z) * 0.5)
		if layer < lows:
			parts.append([_panel, _fit(panel_bounds, along, thin, face, o0 - panel_w, panel_w,
				floor_y, k, at_face, panel_bounds.size.z, false)])
		if layer < highs:
			parts.append([_panel, _fit(panel_bounds, along, thin, face, o1, panel_w,
				floor_y, k, at_face, panel_bounds.size.z, true)])
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "slider_%d" % i
	view.mesh = _merged(parts, _glass)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = OUTSIDE_RANGE
	add_child(view)

## The transform that lays a model piece with bounds `src` along the wall:
## its x from `at` for `length` along `along` (turned a half turn when `turn`,
## so its +x end comes first), its y from `floor_y` scaled by `k` (the model's
## own heights), its depth from the face plane `near` outward `depth` deep. The
## depth's direction is whichever keeps the transform a turn, never a mirror
## (the pieces' profiles are near symmetric through their depth), so faces keep
## their winding and their normals.
static func _fit(src: AABB, along: int, thin: int, face: float, at: float, length: float,
		floor_y: float, k: float, near: float, depth: float, turn: bool) -> Transform3D:
	var sx: float = length / src.size.x * (-1.0 if turn else 1.0)
	# Swapping x and z (a wall along z) is itself a mirror.
	var swap: float = 1.0 if along == 0 else -1.0
	var sz: float = depth / src.size.z * signf(swap * sx)
	var x_axis: Vector3 = Vector3.ZERO
	var z_axis: Vector3 = Vector3.ZERO
	x_axis[along] = sx
	z_axis[thin] = sz
	var basis: Basis = Basis(x_axis, Vector3(0.0, k, 0.0), z_axis)
	# The model point that lands at (at, floor_y, near): the low end of x and of
	# z as they come out, the wall side of the depth.
	var corner: Vector3 = Vector3(src.position.x if sx > 0.0 else src.end.x, 0.0,
		src.position.z if sz * face > 0.0 else src.end.z)
	var target: Vector3 = Vector3.ZERO
	target[along] = at
	target.y = floor_y
	target[thin] = near
	return Transform3D(basis, target - basis * corner)

## [mesh, transform] pieces merged into one mesh: one surface for the glass
## (`glass`) and one for everything else (the model's own dark finish).
static func _merged(parts: Array, glass_material: Material) -> ArrayMesh:
	var tools: Dictionary = {}
	var materials: Dictionary = {}
	for part: Array in parts:
		var mesh: Mesh = part[0]
		var place: Transform3D = part[1]
		for s: int in mesh.get_surface_count():
			var material: Material = mesh.surface_get_material(s)
			var glass: bool = _is_glass(material)
			if not tools.has(glass):
				var tool: SurfaceTool = SurfaceTool.new()
				tools[glass] = tool
				materials[glass] = glass_material if glass and glass_material != null else material
			(tools[glass] as SurfaceTool).append_from(mesh, s, place)
	var merged: ArrayMesh = ArrayMesh.new()
	for glass: bool in [false, true]:
		if not tools.has(glass):
			continue
		(tools[glass] as SurfaceTool).commit(merged)
		merged.surface_set_material(merged.get_surface_count() - 1, materials[glass])
	return merged

## PT21-6: RoomShading's per-doorway light patches (each with its doorway's box
## as meta `doorway`): each follows its door's leaves from now on, from 0 shut to
## full open. A patch whose doorway has no swinging door here is left as it is.
func follow_lights(lights: Array[MeshInstance3D]) -> int:
	var matched: int = 0
	for view: MeshInstance3D in lights:
		var box: AABB = view.get_meta(&"doorway", AABB())
		for door: Door in _doors:
			if door.box.grow(5.0).has_point(box.get_center()):
				door.light = view.material_override as StandardMaterial3D
				_shine(door)
				matched += 1
				break
	return matched

static func _shine(door: Door) -> void:
	if door.light == null or door.leaves.is_empty():
		return
	var open: float = 0.0
	for leaf: Leaf in door.leaves:
		open += leaf.amount
	door.light.albedo_color.a = clampf(open / float(door.leaves.size()), 0.0, 1.0)

## Moves every door for this frame from the drawn bodies' feet.
func update(feet: PackedVector3Array, delta: float) -> void:
	if delta <= 0.0:
		return
	for door: Door in _doors:
		_swing(door, feet, delta)
		_shine(door)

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
		leaf.pivot.rotation.y = leaf.base + leaf.amount * leaf.sweep * leaf.swing[door.side]

## True when a body stands in the quarter circle `leaf` would sweep going from
## where it is to `target` (both on the door's side `side_dir`).
func _blocked(leaf: Leaf, side_dir: Vector2, target: float, bodies: PackedVector2Array) -> bool:
	var from: float = leaf.amount * leaf.sweep
	var to: float = target * leaf.sweep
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
				if minf(a.y, minf(b.y, c.y)) >= FRONT_HEAD_Y:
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
