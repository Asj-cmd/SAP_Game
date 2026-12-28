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
const OWN_LEAF: String = "res://art/rooms/leaf.res"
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
## PT22-6: the frame's back sinks this far into the wall (its jamb profile's
## back is not flat: on the face it left a 0.5 cm slot).
const FRAME_SINK: float = 0.4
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
## PT22-6: the front door's head and jamb gaps 1.0 -> 0.2 (the audit's `gaps`
## section allows 0.5; it measured 1.1-1.2 through at 1.0).
const FLOOR_GAP: float = 1.5
const HEAD_GAP: float = 0.2
const EDGE_GAP: float = 0.2
## PT22-6: an inside leaf hangs off the wall, so like its jambs (JAMB_LAP) it
## laps the head this far (it stopped 1 cm under the opening's head: a line of
## the next room over every shut door).
const HEAD_LAP: float = 5.0
## PT22-6: the interior model's faces end at x 39.3 at its latch edge; its box
## runs on to 41.5 with the latch's own edge, so a leaf fitted by its box fell
## 3.3 cm short of the middle (2.7 cm of the next room down the meeting edge).
## The faces are fitted instead.
const LEAF_FACE_END: float = 39.3
## PT22-6: a front leaf turns about the furthest its hinge stile reaches toward
## the side it opens to (its face, its hinge knuckles: they stand 2.7 cm past
## its face), found among its vertices this close to the hinge line, so its
## hinge edge never sweeps into the reveal.
const EDGE_REACH: float = 4.0
## PT22-6: the stop behind an inside leaf's lap, at each jamb and the head, on
## the rest face: from the casing's face to this short of the leaf's back (the
## leaf hangs LEAF_REST_OFF out, so 4-6 cm of dark slot showed behind its lap).
const STOP_CLEAR: float = 0.25
## Each leaf runs this far past the opening's middle (round 1: 0.4 still showed
## a crack of sky down the meeting edge), and the high leaf sits this far off the
## wall's middle plane so the overlapping faces do not fight.
const MEET_OVERLAP: float = 2.0
const MEET_OFFSET: float = 0.6
## PT22-6: the front halves' last 2 cm (each half's meeting stile) stand about
## 1 cm proud of the other half's face, so overlapped 2 cm each they crossed
## with a 1.7 cm slot between them. They now just meet: each runs this far past
## the middle, the right one this far off the left.
const FRONT_MEET_OVERLAP: float = 0.3
const FRONT_MEET_OFFSET: float = 0.3
## PT21-7 (PT21-6 redo): an inside leaf hangs LEAF_REST_OFF off the wall face, so
## a leaf only as wide as the opening left a gap at its jamb edge: seen at an
## angle, the next room showed between the leaf and the casing. It laps this far
## past the jamb instead (its hinge moves out with it).
const JAMB_LAP: float = 5.0

## PT22-7 (REVIEW): the back door's and the kitchen side door's leaves
## (LevelDef.doorway_hinged): the interior leaf with its upper face cut out
## round a pane of the sliding doors' glass. In the interior model (cm, before
## the leaf is fitted): its slab's faces split at GLAZE_SPLIT; the glass runs
## from GLAZE_BOTTOM (over the lever's rose, 101-108) to GLAZE_TOP, inside
## stiles GLAZE_STILE wide. A pair, each a quarter turn into the house, inside
## the opening's clear zone like the front door's.
const GLAZE_SPLIT: float = 99.29
const GLAZE_BOTTOM: float = 114.0
const GLAZE_TOP: float = 188.5
const GLAZE_STILE: float = 9.0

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
	## PT22-6: the leaf's model, its offset under the pivot at `pivots[0]`, and
	## where the pivot stands when it opens toward side -1 / +1 (a front leaf
	## turns about the face it opens toward; the inside leaves' two are the same).
	var view: MeshInstance3D = null
	## The model's offset under the pivot when the pivot stands at `built_at`.
	var view_origin: Vector3 = Vector3.ZERO
	var built_at: Vector3 = Vector3.ZERO
	var pivots: Array[Vector3] = []

	## Moves the pivot to the line the leaf turns about toward `side`, keeping
	## the shut leaf exactly where it is.
	func pivot_for(side: int) -> void:
		if pivots.size() < 2 or pivot.position.is_equal_approx(pivots[side]):
			return
		pivot.position = pivots[side]
		view.position = view_origin + Basis(Vector3.UP, base).inverse() * (built_at - pivots[side])
		hinge = Vector2(pivots[side].x, pivots[side].z)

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
	## PT30-2: how far off its leaves are drawn, 0 when one sees through it even shut.
	var hides_from: float = 0.0

var _doors: Array[Door] = []
## PT30-2: by its opening (RoomCuller asks).
var _by_opening: Dictionary[AABB, Door] = {}
## PT21-3: the sliding door's pieces (null when the model is missing) and counts.
var _panel: Mesh = null
var _head: Mesh = null
var _jambs: Array[Mesh] = []
var _glass: Material = null
## PT22-6: the stops behind the inside leaves' laps (`_stops`); the clip audit
## reads them.
var _stop_boxes: Array[AABB] = []
var _stop_prisms: Array[PackedVector3Array] = []
## PT22-6: the interior leaf mirrored through its middle plane (z), as a mesh.
var _leaf_mirror: Mesh = null
## PT22-7: the half-glazed leaf, its wood and its pane (null: not built), and
## how many doors have it. `_panel_boxes` (with `_panel_owner`, the doorway
## index) is where each sliding panel is parked; the clip audit reads them.
var _glazed: Mesh = null
var _pane: Mesh = null
var _hinged: int = 0
var _panel_boxes: Array[AABB] = []
var _panel_owner: Array[int] = []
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
	# PT29-3: a finished map's own panelled leaf, its light already on it; the glazed
	# outside doors are still cut out of the model.
	var own_leaf: Mesh = load(OWN_LEAF) if level.level.plain and ResourceLoader.exists(OWN_LEAF) else null
	if leaf_mesh != null:
		leaf_mesh = ModelLod.reduced(leaf_mesh, LEAF_TRIS)
		_leaf_mirror = _mirror_z(leaf_mesh)
	var front_mesh: Mesh = _first_mesh(FRONT_MODEL)
	var front_halves: Array[Mesh] = []
	if front_mesh != null:
		front_halves = _halves(ModelLod.reduced(front_mesh, FRONT_TRIS))
	var defs: LevelDef = level.level
	_slide_parts()
	if leaf_mesh != null:
		_glazed_parts(leaf_mesh)
	for i: int in defs.doorways.size():
		var kind: StringName = defs.doorway_kinds[i] if i < defs.doorway_kinds.size() else &"interior"
		if RoomArt.open_way(level, defs.doorways[i], kind):
			continue
		var hinged: bool = defs.doorway_hinged(i) and _glazed != null
		# PT29-3: its inside doors hang in their openings and turn a quarter, as a front
		# door does: some stand too near a corner to lie back on the wall.
		var tight: bool = kind == &"interior" and own_leaf != null
		if kind == &"window" or (kind == &"outer" and not hinged):
			_slider(defs, i, theme)
			continue
		var front: bool = kind == &"front" and front_halves.size() == 2
		if not front and leaf_mesh == null:
			continue
		var door: Door = _door(defs.doorways[i], level)
		var outward: float = _outside_sign(door, level) if front else 0.0
		var face: float = 0.0
		if hinged:
			# PT22-7: a quarter turn into the house only (its indoor side).
			var inside: float = defs.doorway_rest_face(i)
			door.allowed = [door.allowed[0] and inside < 0.0, door.allowed[1] and inside > 0.0]
			door.side = 0 if inside < 0.0 else 1
			_hinged += 1
		elif not front and not tight:
			# PT21-3: into one room only, if its sweep is clear.
			face = defs.doorway_rest_face(i)
			var clear: bool = defs.doorway_swing_clear(i, face)
			door.allowed = [face < 0.0 and clear, face > 0.0 and clear]
			door.side = 0 if face < 0.0 else 1
		for right: int in 2:
			var mesh: Mesh = front_halves[right] if front else (_glazed if hinged \
				else (own_leaf if tight else leaf_mesh))
			door.leaves.append(_leaf(door, mesh, right == 1, front, outward, theme,
				INSIDE_RANGE if kind == &"interior" else OUTSIDE_RANGE, face, hinged, tight))
		if not front and not hinged and not tight:
			_stops(door, face, theme)
		_doors.append(door)
		_by_opening[defs.doorways[i]] = door
		if not hinged:
			door.hides_from = (INSIDE_RANGE if kind == &"interior" else OUTSIDE_RANGE) * 0.95
	_stop_meshes(theme)
	var one_way: int = 0
	var stuck: int = 0
	for door: Door in _doors:
		if not door.allowed[0] or not door.allowed[1]:
			one_way += 1
			if not door.allowed[0] and not door.allowed[1]:
				stuck += 1
				print("doors: %s cannot swing either way" % door.box)
	print("doors: %d doors, %d leaves, %d open one way only, %d never; %d half-glazed outside doors" % [
		_doors.size(), _doors.size() * 2, one_way, stuck, _hinged])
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
## PT22-7: `glazed` (an outside door's half-glazed leaf, `mesh` is `_glazed`):
## its pane goes with it, and like a front leaf it turns about the face it opens
## toward and stops the sun.
func _leaf(door: Door, mesh: Mesh, right: bool, front: bool, outward: float, theme: ArtTheme,
		range_end: float, face: float = 0.0, glazed: bool = false,
		tight: bool = false) -> Leaf:
	var leaf: Leaf = Leaf.new()
	var along: int = 2 if door.thin == 0 else 0
	var o0: float = door.box.position[along]
	var o1: float = door.box.end[along]
	# The two leaves meet with a hair's overlap: a gap showed the lawn behind a
	# shut outside door as a bright line.
	leaf.width = (o1 - o0) * 0.5 - EDGE_GAP + (FRONT_MEET_OVERLAP if front else MEET_OVERLAP)
	var height: float = door.box.size.y - FLOOR_GAP + (HEAD_LAP if face != 0.0 else -HEAD_GAP)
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
		hinge[door.thin] += (FRONT_MEET_OFFSET if front else MEET_OFFSET) * off_face
	leaf.hinge = Vector2(hinge.x, hinge.z)
	var dir: Vector3 = Basis(Vector3.UP, leaf.base) * Vector3.RIGHT
	leaf.along = Vector2(dir.x, dir.z)
	for s: int in 2:
		var sign: float = -1.0 if s == 0 else 1.0
		var swung: Vector3 = Basis(Vector3.UP, leaf.base + PI * 0.5) * Vector3.RIGHT
		leaf.swing[s] = 1.0 if swung[door.thin] * sign > 0.0 else -1.0

	var bounds: AABB = mesh.get_aabb()
	# An inside leaf: its faces (hinge edge to LEAF_FACE_END) span the width.
	var fitted: float = bounds.size.x if front else minf(LEAF_FACE_END, bounds.end.x) - bounds.position.x
	var scale: Vector3 = Vector3(leaf.width / fitted, height / bounds.size.y,
		LEAF_DEPTH_SCALE if not front else 1.0)
	var model: Basis = Basis.from_scale(scale)
	var flipped: bool = false
	if face != 0.0 and _leaf_mirror != null:
		# PT22-6: the interior model's -z face runs flat to its hinge edge, its +z
		# face is chamfered there (1.8 cm): the flat one goes on the wall side, so
		# the leaf's back lies even over its stop (the chamfer left a 1 cm slot).
		# Where +z would face the wall the leaf is drawn from a mirrored copy of
		# the mesh (`_mirror_z`), not a mirroring transform (that lit its normal
		# map blue) or a half turn (that put its handle 9 cm under its partner's).
		var plus_z: Vector3 = Basis(Vector3.UP, leaf.base) * model * Vector3.BACK
		flipped = plus_z[door.thin] * face > 0.0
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
	view.mesh = _leaf_mirror if flipped else mesh
	view.transform = Transform3D(model, -(model * hinge_point))
	# PT21-6: the front door's leaves stop the sun (it lit the hall floor through
	# the shut door); the inside doors never stand in it.
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if front or glazed \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = range_end
	# PT24-3: the leaves in their library / graded materials (model_materials.cfg);
	# an inside leaf's plain white paint has no texture to swim as it swings.
	if not tight:
		theme.dress(view, theme.prop)
		theme.apply_library(view, FRONT_MODEL if front else LEAF_MODEL)
	if glazed and _pane != null:
		# After dressing: the pane keeps its own glass, and casts nothing.
		var pane: MeshInstance3D = MeshInstance3D.new()
		pane.name = "pane"
		pane.mesh = _pane
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.visibility_range_end = range_end
		view.add_child(pane)
	leaf.pivot = Node3D.new()
	leaf.pivot.position = hinge
	leaf.pivot.rotation = Vector3(0.0, leaf.base, 0.0)
	leaf.pivot.add_child(view)
	add_child(leaf.pivot)
	leaf.view = view
	leaf.view_origin = view.position
	leaf.built_at = hinge
	leaf.pivots = [hinge, hinge]
	if front or glazed or tight:
		# Opening either way, it turns about the furthest its hinge stile reaches
		# that way (the slab's face, its hinge knuckles): measured from the shut
		# leaf's own vertices within EDGE_REACH of the hinge line.
		var place: Transform3D = leaf.pivot.transform * view.transform
		var reach: Array[float] = [0.0, 0.0]
		for s: int in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = place * v
				if absf(w[along] - hinge[along]) > EDGE_REACH:
					continue
				var off: float = w[door.thin] - hinge[door.thin]
				reach[1] = maxf(reach[1], off)
				reach[0] = maxf(reach[0], -off)
		for side: int in 2:
			var turn_at: Vector3 = hinge
			turn_at[door.thin] += reach[side] * (1.0 if side == 1 else -1.0)
			leaf.pivots[side] = turn_at
	return leaf

## PT22-7: `_glazed` and `_pane` from the (reduced) interior leaf. Its slab is
## two flat faces (z ~4.25 and ~-3.75) each split at GLAZE_SPLIT; the upper
## quads of both faces go, and in their place each face gets a frame round the
## hole (a rail from GLAZE_SPLIT to GLAZE_BOTTOM under it, a top rail, two
## stiles) with the removed quads' own normal, tangent and UV mapping, the hole
## is lined through the slab, and the pane is two facing quads at the slab's
## middle. The edges, the hinges and the lever are the model's own.
func _glazed_parts(leaf: Mesh) -> void:
	if leaf.get_surface_count() != 1:
		return
	var arrays: Array = leaf.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null \
		else PackedFloat32Array()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if normals.is_empty() or uvs.is_empty() or index.is_empty():
		return
	var top: float = leaf.get_aabb().end.y
	# The two faces' upper quads: [z, first removed triangle] per face.
	var faces: Array = []
	var kept: PackedInt32Array = PackedInt32Array()
	for t: int in range(0, index.size(), 3):
		var a: Vector3 = verts[index[t]]
		var b: Vector3 = verts[index[t + 1]]
		var c: Vector3 = verts[index[t + 2]]
		var flat: bool = absf(a.z - b.z) < 0.02 and absf(a.z - c.z) < 0.02
		var upper: bool = minf(a.y, minf(b.y, c.y)) > GLAZE_SPLIT - 0.1
		var wide: bool = maxf(a.x, maxf(b.x, c.x)) - minf(a.x, minf(b.x, c.x)) > 40.0
		if flat and upper and wide:
			var known: bool = false
			for f: Array in faces:
				known = known or absf(float(f[0]) - a.z) < 0.02
			if not known:
				faces.append([a.z, t])
			continue
		kept.append_array([index[t], index[t + 1], index[t + 2]])
	if faces.size() != 2:
		push_warning("doors: the interior leaf has %d upper faces, not 2: no glazed leaf" % faces.size())
		return
	var x0: float = INF
	var x1: float = -INF
	for f: Array in faces:
		for k: int in 3:
			x0 = minf(x0, verts[index[int(f[1]) + k]].x)
			x1 = maxf(x1, verts[index[int(f[1]) + k]].x)
	# The hinge knuckles stand 1.2 past the slab's hinge edge: fitted by its box,
	# the slab stopped 2 cm short of the jamb (daylight down it). They go, so the
	# leaf's box starts at its slab.
	var no_knuckles: PackedInt32Array = PackedInt32Array()
	for t: int in range(0, kept.size(), 3):
		if minf(verts[kept[t]].x, minf(verts[kept[t + 1]].x, verts[kept[t + 2]].x)) >= x0 - 0.05:
			no_knuckles.append_array([kept[t], kept[t + 1], kept[t + 2]])
	kept = no_knuckles
	var hx0: float = x0 + GLAZE_STILE
	var hx1: float = x1 - GLAZE_STILE
	var z_lo: float = minf(float(faces[0][0]), float(faces[1][0]))
	var z_hi: float = maxf(float(faces[0][0]), float(faces[1][0]))
	var extra: Dictionary = {"v": [], "n": [], "t": [], "uv": [], "i": []}
	var base: int = verts.size()
	for f: Array in faces:
		var t: int = f[1]
		var ia: int = index[t]
		var ib: int = index[t + 1]
		var ic: int = index[t + 2]
		var n: Vector3 = normals[ia]
		# The model's winding (front faces: this sign of the cross with the normal).
		var wind: float = signf((verts[ib] - verts[ia]).cross(verts[ic] - verts[ia]).dot(n))
		var uv_of: Callable = _uv_map(verts[ia], verts[ib], verts[ic], uvs[ia], uvs[ib], uvs[ic])
		var tangent: Vector4 = Vector4(1.0, 0.0, 0.0, 1.0)
		if not tangents.is_empty():
			tangent = Vector4(tangents[ia * 4], tangents[ia * 4 + 1], tangents[ia * 4 + 2], tangents[ia * 4 + 3])
		var z: float = f[0]
		for r: Rect2 in [Rect2(x0, GLAZE_SPLIT, x1 - x0, GLAZE_BOTTOM - GLAZE_SPLIT),
				Rect2(x0, GLAZE_TOP, x1 - x0, top - GLAZE_TOP),
				Rect2(x0, GLAZE_BOTTOM, GLAZE_STILE, GLAZE_TOP - GLAZE_BOTTOM),
				Rect2(hx1, GLAZE_BOTTOM, GLAZE_STILE, GLAZE_TOP - GLAZE_BOTTOM)]:
			var corners: Array[Vector3] = [Vector3(r.position.x, r.position.y, z), Vector3(r.end.x, r.position.y, z),
				Vector3(r.end.x, r.end.y, z), Vector3(r.position.x, r.end.y, z)]
			_quad(extra, base, corners, n, tangent, wind, func(p: Vector3) -> Vector2: return uv_of.call(p.x, p.y))
		# The lining of the hole, from this face's side: only once (the +z face's).
		if z < z_hi - 0.01:
			continue
		for side: Array in [[Vector3.UP, GLAZE_BOTTOM], [Vector3.DOWN, GLAZE_TOP]]:
			var y: float = side[1]
			var corners: Array[Vector3] = [Vector3(hx0, y, z_lo), Vector3(hx1, y, z_lo), Vector3(hx1, y, z_hi),
				Vector3(hx0, y, z_hi)]
			_quad(extra, base, corners, side[0], tangent, wind,
				func(p: Vector3) -> Vector2: return uv_of.call(p.x, p.y + (p.z - z)))
		for side: Array in [[Vector3.RIGHT, hx0], [Vector3.LEFT, hx1]]:
			var x: float = side[1]
			var corners: Array[Vector3] = [Vector3(x, GLAZE_BOTTOM, z_lo), Vector3(x, GLAZE_TOP, z_lo),
				Vector3(x, GLAZE_TOP, z_hi), Vector3(x, GLAZE_BOTTOM, z_hi)]
			_quad(extra, base, corners, side[0], Vector4(0.0, 0.0, 1.0, tangent.w), wind,
				func(p: Vector3) -> Vector2: return uv_of.call(p.x + (p.z - z), p.y))
	verts.append_array(PackedVector3Array(extra["v"]))
	normals.append_array(PackedVector3Array(extra["n"]))
	uvs.append_array(PackedVector2Array(extra["uv"]))
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not tangents.is_empty():
		tangents.append_array(PackedFloat32Array(extra["t"]))
		arrays[Mesh.ARRAY_TANGENT] = tangents
	# Any other per-vertex array (none in this model) is cleared, not left short.
	for slot: int in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		arrays[slot] = null
	kept.append_array(PackedInt32Array(extra["i"]))
	var wood: ArrayMesh = ArrayMesh.new()
	wood.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ModelLod._compact(arrays, kept))
	wood.surface_set_material(0, leaf.surface_get_material(0))
	_glazed = wood
	# The pane: two facing quads at the slab's middle.
	var pane: Dictionary = {"v": [], "n": [], "t": [], "uv": [], "i": []}
	var mid_z: float = (z_lo + z_hi) * 0.5
	var wind_ref: float = 1.0
	for t: int in range(0, index.size(), 3):
		var n0: Vector3 = normals[index[t]]
		var cross: Vector3 = (verts[index[t + 1]] - verts[index[t]]).cross(verts[index[t + 2]] - verts[index[t]])
		if cross.length() > 1.0:
			wind_ref = signf(cross.dot(n0))
			break
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		var corners: Array[Vector3] = [Vector3(hx0, GLAZE_BOTTOM, mid_z), Vector3(hx1, GLAZE_BOTTOM, mid_z),
			Vector3(hx1, GLAZE_TOP, mid_z), Vector3(hx0, GLAZE_TOP, mid_z)]
		_quad(pane, 0, corners, n, Vector4(1.0, 0.0, 0.0, 1.0), wind_ref,
			func(p: Vector3) -> Vector2: return Vector2(p.x, p.y) * 0.01)
	var glass_arrays: Array = []
	glass_arrays.resize(Mesh.ARRAY_MAX)
	glass_arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(pane["v"])
	glass_arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(pane["n"])
	glass_arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(pane["uv"])
	glass_arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(pane["i"])
	var glass_mesh: ArrayMesh = ArrayMesh.new()
	glass_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glass_arrays)
	glass_mesh.surface_set_material(0, _glass_material())
	_pane = glass_mesh

## The affine map (x, y) -> uv through one flat triangle (z constant), as a
## Callable(x, y).
static func _uv_map(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> Callable:
	var e1: Vector2 = Vector2(b.x - a.x, b.y - a.y)
	var e2: Vector2 = Vector2(c.x - a.x, c.y - a.y)
	var det: float = e1.x * e2.y - e2.x * e1.y
	var d1: Vector2 = ub - ua
	var d2: Vector2 = uc - ua
	return func(x: float, y: float) -> Vector2:
		var px: float = x - a.x
		var py: float = y - a.y
		var s: float = (px * e2.y - e2.x * py) / det
		var r: float = (e1.x * py - px * e1.y) / det
		return ua + d1 * s + d2 * r

## A flat quad `corners` (in order round it) into `out` (vertex index `base` +
## its own count), facing `normal`, wound like the model (`wind`: the sign of
## a front triangle's cross with its normal), its uv from `uv_of`.
static func _quad(out: Dictionary, base: int, corners: Array[Vector3], normal: Vector3, tangent: Vector4,
		wind: float, uv_of: Callable) -> void:
	# Arrays (shared by reference), made packed by the caller.
	var v: Array = out["v"]
	var start: int = base + v.size()
	for p: Vector3 in corners:
		v.append(p)
		(out["n"] as Array).append(normal)
		(out["t"] as Array).append_array([tangent.x, tangent.y, tangent.z, tangent.w])
		(out["uv"] as Array).append(uv_of.call(p))
	var turn: float = signf((corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal))
	# (Not a ternary: a typed array from one fails at run time.)
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if turn != wind:
		order = [0, 2, 1, 0, 3, 2]
	for k: int in order:
		(out["i"] as Array).append(start + k)

## PT22-7: the sliding doors' glass (PT21-4), one material for every pane.
func _glass_material() -> Material:
	if _glass == null:
		var glass: ShaderMaterial = ShaderMaterial.new()
		glass.resource_name = "slide_glass"
		glass.shader = SLIDE_GLASS_SHADER
		_glass = glass
	return _glass

## PT22-6: the stops behind an inside door's laps (both leaves), on its rest
## face `face`: at each jamb under the leaf's JAMB_LAP and along the head under
## its HEAD_LAP, from the casing's face out to STOP_CLEAR short of that leaf's
## back where it laps (read from the shut leaf's own vertices). Boxes, added to
## `out`.
func _stops(door: Door, face: float, theme: ArtTheme) -> void:
	var along: int = 2 if door.thin == 0 else 0
	var o0: float = door.box.position[along]
	var o1: float = door.box.end[along]
	var mid: float = (o0 + o1) * 0.5
	var head: float = door.box.end.y
	var plane: float = door.box.end[door.thin] if face > 0.0 else door.box.position[door.thin]
	for i: int in door.leaves.size():
		var leaf: Leaf = door.leaves[i]
		var right: bool = i == 1
		var place: Transform3D = leaf.pivot.transform * leaf.view.transform
		var tris: PackedVector3Array = PackedVector3Array()
		for s: int in leaf.view.mesh.get_surface_count():
			var arrays: Array = leaf.view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array(range(verts.size()))
			for k: int in index:
				tris.append(place * verts[k])
		# Where the leaf's back is, square to the wall (as the clip audit's `gaps`
		# section sees it), as a depth off the casing's face less STOP_CLEAR: the
		# nearest of 5 x 9 rays over the lap.
		var lap0: float = o1 if right else o0 - JAMB_LAP
		var lap1: float = lap0 + JAMB_LAP
		var samples: PackedFloat32Array = PackedFloat32Array()
		for k: int in 5:
			var a: float = lerpf(lap0 + 0.5, lap1 - 0.5, k / 4.0)
			var back: float = INF
			for h: int in 9:
				back = minf(back, _back_at(tris, along, door.thin, plane, face, a,
					lerpf(door.floor_y + 20.0, head - 20.0, h / 8.0)))
			samples.append(back - STOP_CLEAR - theme.casing_depth)
		var head_depth: float = INF
		for k: int in 9:
			var x: float = lerpf(o1 - 10.0, mid + 10.0, k / 8.0) if right else lerpf(o0 + 10.0, mid - 10.0, k / 8.0)
			head_depth = minf(head_depth, _back_at(tris, along, door.thin, plane, face, x,
				head + HEAD_LAP * 0.5) - STOP_CLEAR - theme.casing_depth)
		var d0: float = INF
		for s: float in samples:
			d0 = minf(d0, s)
		var d1: float = d0
		var near: float = plane + face * theme.casing_depth
		if is_finite(d0) and is_finite(d1) and minf(d0, d1) > 0.05:
			_stop_piece(along, door.thin, face, near, lap0, lap1, door.floor_y, head + HEAD_LAP, d0, d1)
		if is_finite(head_depth) and head_depth > 0.05:
			var h0: float = mid if right else o0
			var h1: float = o1 if right else mid
			_stop_piece(along, door.thin, face, near, h0, h1, head, head + HEAD_LAP, head_depth, head_depth)

## PT22-6: one stop: along `a0`..`a1`, high `y0`..`y1`, its back on the plane
## `near` (the casing's face) and its face `d0` out at a0, `d1` at a1 (toward
## `face`). Its 8 corners go to `_stop_prisms`, its box to `_stop_boxes`.
func _stop_piece(along: int, thin: int, face: float, near: float, a0: float, a1: float, y0: float,
		y1: float, d0: float, d1: float) -> void:
	var corners: PackedVector3Array = PackedVector3Array()
	var box: AABB = AABB()
	for c: int in 8:
		var p: Vector3 = Vector3.ZERO
		p[along] = a1 if (c & 1) != 0 else a0
		p.y = y1 if (c & 2) != 0 else y0
		p[thin] = near + (face * (d1 if (c & 1) != 0 else d0) if (c & 4) != 0 else 0.0)
		corners.append(p)
		box = AABB(p, Vector3.ZERO) if c == 0 else box.expand(p)
	_stop_prisms.append(corners)
	_stop_boxes.append(box)

## PT22-6: `mesh` mirrored through the middle of its box along z, as its own
## mesh: positions and normals mirrored, each tangent mirrored with its sign
## turned (so its normal map still reads right), each triangle wound back.
static func _mirror_z(mesh: Mesh) -> ArrayMesh:
	var mid: float = mesh.get_aabb().get_center().z
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k: int in verts.size():
			verts[k].z = mid * 2.0 - verts[k].z
		arrays[Mesh.ARRAY_VERTEX] = verts
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for k: int in normals.size():
				normals[k].z = -normals[k].z
			arrays[Mesh.ARRAY_NORMAL] = normals
		if arrays[Mesh.ARRAY_TANGENT] != null:
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for k: int in range(0, tangents.size(), 4):
				tangents[k + 2] = -tangents[k + 2]
				tangents[k + 3] = -tangents[k + 3]
			arrays[Mesh.ARRAY_TANGENT] = tangents
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array(range(verts.size()))
		for t: int in range(0, index.size(), 3):
			var keep: int = index[t + 1]
			index[t + 1] = index[t + 2]
			index[t + 2] = keep
		arrays[Mesh.ARRAY_INDEX] = index
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out

## How far off the wall plane `plane` (outward `face`) the nearest of `tris` is
## along the ray square to the wall at (`a` along, `y`), or INF.
static func _back_at(tris: PackedVector3Array, along: int, thin: int, plane: float, face: float,
		a: float, y: float) -> float:
	var from: Vector3 = Vector3.ZERO
	from[along] = a
	from.y = y
	from[thin] = plane
	var to: Vector3 = from
	to[thin] = plane + face * 100.0
	var best: float = INF
	for t: int in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, tris[t], tris[t + 1], tris[t + 2])
		if hit != null:
			best = minf(best, ((hit as Vector3)[thin] - plane) * face)
	return best

## PT22-6: the stops as one mesh per house (`side` of the level's middle), the
## casings' trim, only the faces that can be seen (not the back on the casing,
## not the underside on the floor).
func _stop_meshes(theme: ArtTheme) -> void:
	if _stop_boxes.is_empty():
		return
	var lo: float = INF
	var hi: float = -INF
	for box: AABB in _stop_boxes:
		lo = minf(lo, box.get_center().x)
		hi = maxf(hi, box.get_center().x)
	for half: int in 2:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count: int = 0
		for i: int in _stop_boxes.size():
			if (_stop_boxes[i].get_center().x > (lo + hi) * 0.5) != (half == 1):
				continue
			count += 1
			_prism_faces(tool, _stop_prisms[i])
		if count == 0:
			continue
		tool.generate_tangents()
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "stops_%d" % half
		view.mesh = tool.commit()
		view.material_override = theme.trim
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)

## A stop's faces (`_stop_piece`'s corner order), less its underside on the
## floor and its back on the casing, each wound to face out with its own flat
## normal (Godot's front faces wind clockwise seen from outside, as in
## ShellBuilder._quad).
const PRISM_QUADS: Array = [[4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [2, 3, 7, 6]]

static func _prism_faces(tool: SurfaceTool, corners: PackedVector3Array) -> void:
	var centre: Vector3 = Vector3.ZERO
	for p: Vector3 in corners:
		centre += p / 8.0
	for quad: Array in PRISM_QUADS:
		var f: Array[Vector3] = [corners[quad[0]], corners[quad[1]], corners[quad[2]], corners[quad[3]]]
		var n: Vector3 = (f[1] - f[0]).cross(f[2] - f[0])
		if n.length() < 0.0001:
			n = (f[2] - f[0]).cross(f[3] - f[0])
		n = n.normalized()
		var out: Vector3 = (f[0] + f[1] + f[2] + f[3]) * 0.25 - centre
		if n.dot(out) < 0.0:
			n = -n
		tool.set_normal(n)
		var turning: float = (f[1] - f[0]).cross(f[2] - f[0]).dot(n)
		for k: int in ([0, 2, 1, 0, 3, 2] if turning > 0.0 else [0, 1, 2, 0, 2, 3]):
			tool.set_uv(Vector2(f[k].x + f[k].z, f[k].y) * 0.01)
			tool.add_vertex(f[k])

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
	_glass_material()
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
	# Head track, stretched along the whole frame; jambs at its two ends. PT22-6:
	# both reach back to the wall (they stood the casing's depth off it, a 2 cm
	# slot behind the frame wherever it ran past the casing); over the casing
	# the track's back runs into the casing's head, out of sight.
	var back: float = plane - face * FRAME_SINK
	var frame_depth: float = depth + stand_off + FRAME_SINK
	parts.append([_head, _fit(head_bounds, along, thin, face, frame_lo, frame_hi - frame_lo,
		floor_y, k, back, frame_depth, false)])
	parts.append([_jambs[0], _fit(_jambs[0].get_aabb(), along, thin, face, frame_lo, jamb_w,
		floor_y, k, back, frame_depth, false)])
	parts.append([_jambs[1], _fit(_jambs[1].get_aabb(), along, thin, face, frame_hi - jamb_w, jamb_w,
		floor_y, k, back, frame_depth, false)])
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
	# PT22-7: where each panel is parked, for the clip audit's `panels`.
	for part: Array in parts.slice(3):
		_panel_boxes.append((part[1] as Transform3D) * panel_bounds)
		_panel_owner.append(i)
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
				# PT24-3: the frame's own dark finish -> the library's (model_materials.cfg).
				var library: Material = MaterialLibrary.for_model(SLIDE_PANEL_MODEL, material)
				materials[glass] = glass_material if glass and glass_material != null \
					else (library if library != null else material)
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

## PT30-2: nothing shows through the door in `opening` for a camera at `eye`: its leaves
## are quite shut, solid, and drawn that far off.
func is_shut(opening: AABB, eye: Vector3) -> bool:
	var door: Door = _by_opening.get(opening, null)
	if door == null or eye.distance_to(opening.get_center()) > door.hides_from:
		return false
	return door.leaves.all(func(leaf: Leaf) -> bool: return leaf.amount <= 0.001)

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
		for leaf: Leaf in door.leaves:
			leaf.pivot_for(door.side)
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
