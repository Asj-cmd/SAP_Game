class_name ContactShadows
extends MultiMeshInstance3D
## A soft dark disc on the floor under every figure and every loose cash bundle
## (STYLE §4, P3-5): what puts a body ON the floor rather than pasted over it,
## where the one shadow map is too coarse or the sun does not reach (indoors).
##
## Presentation only. The floor under a point is read from the level's blocker
## boxes (the highest top at or below the feet), so a jumping body's disc stays
## on the floor below and fades and widens with height. One MultiMesh, so every
## disc together is one draw call; unshaded, no depth write, casts nothing.
##
## Each frame: `begin()`, `add()` per body, `finish()`.

const MAX_DISCS: int = 64
## Off the floor, so the disc does not fight it.
const LIFT: float = 1.5
## Horizontal grid for the floor lookup, units.
const CELL: float = 250.0
## A point counts as on a top this far above it (a body's feet sit on the top
## exactly; a drawn position eases a little).
const SNAP: float = 4.0

var _theme: ArtTheme = null
var _blockers: Array[AABB] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _count: int = 0

static func make(blockers: Array[AABB], theme: ArtTheme) -> ContactShadows:
	var made: ContactShadows = ContactShadows.new()
	made.name = "contact_shadows"
	made._theme = theme
	made._blockers = blockers
	made._index()
	var disc: PlaneMesh = PlaneMesh.new()
	disc.size = Vector2(1.0, 1.0)
	var falloff: Gradient = Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	falloff.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = falloff
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	look.albedo_texture = texture
	look.vertex_color_use_as_albedo = true
	look.disable_receive_shadows = true
	disc.material = look
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = disc
	many.instance_count = MAX_DISCS
	many.visible_instance_count = 0
	made.multimesh = many
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Out of the room lamps' reach (WorldBackdrop.OUTDOOR_LAYER): unlit anyway.
	made.layers = WorldBackdrop.OUTDOOR_LAYER
	return made

func begin() -> void:
	_count = 0

## A disc under `feet` (the bottom of a body or a bundle), `radius` across when
## standing on the floor.
func add(feet: Vector3, radius: float) -> void:
	if _count >= MAX_DISCS or _theme == null or _theme.contact_shadow_alpha <= 0.0:
		return
	var ground: float = floor_below(feet)
	if ground == -INF:
		return
	var fade: float = maxf(_theme.contact_shadow_fade_height, 1.0)
	var height: float = maxf(feet.y - ground, 0.0)
	if height >= fade:
		return
	var up: float = height / fade
	var size: float = radius * 2.0 * (1.0 + 0.4 * up)
	var placed: Transform3D = Transform3D(Basis.from_scale(Vector3(size, 1.0, size)),
		Vector3(feet.x, ground + LIFT, feet.z))
	multimesh.set_instance_transform(_count, placed)
	multimesh.set_instance_color(_count, Color(1.0, 1.0, 1.0,
		_theme.contact_shadow_alpha * (1.0 - up) * (1.0 - up)))
	_count += 1

func finish() -> void:
	multimesh.visible_instance_count = _count

## PT18-2: the highest floor under any of `point` and the four points `reach`
## from it along the axes (a drawn bundle's footprint); -INF over nothing.
func floor_under(point: Vector3, reach: float) -> float:
	var best: float = floor_below(point)
	for step: Vector3 in [Vector3(reach, 0, 0), Vector3(-reach, 0, 0), Vector3(0, 0, reach), Vector3(0, 0, -reach)]:
		best = maxf(best, floor_below(point + step))
	return best

## PT18-2: how far to move a drawn box (a loose bundle's, in world space) so it
## is out of every blocker near it, presentation only. The sim treats a bundle as
## a point, so its 50 cm drawing poked up to 25 cm through a wall or a jamb's
## corner beside a throw. Each blocker the box is in is left by its shallowest
## way: sideways (x or z), or down out of a ceiling; never up (the floor under
## the bundle, `floor_y`, and anything at or under it lifts it elsewhere).
## Three passes for a corner; each axis capped at `cap`.
func push_box_out(box: AABB, floor_y: float, cap: float) -> Vector3:
	var near: Array[AABB] = []
	var seen: Dictionary[int, bool] = {}
	for i: int in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for k: int in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
			for index: int in _cells.get(Vector2i(i, k), PackedInt32Array()):
				if not seen.has(index):
					seen[index] = true
					near.append(_blockers[index])
	return push_out(near, box, floor_y, cap)

static func push_out(blockers: Array[AABB], box: AABB, floor_y: float, cap: float) -> Vector3:
	var push: Vector3 = Vector3.ZERO
	for _pass: int in 3:
		var moved: AABB = AABB(box.position + push, box.size)
		var step: Vector3 = Vector3.ZERO
		for blocker: AABB in blockers:
			if blocker.end.y <= floor_y + SNAP or not blocker.intersects(moved):
				continue
			var mid: Vector3 = moved.get_center() - blocker.get_center()
			var ox: float = minf(moved.end.x - blocker.position.x, blocker.end.x - moved.position.x)
			var oz: float = minf(moved.end.z - blocker.position.z, blocker.end.z - moved.position.z)
			# Down only out of something whose underside is above the box's middle
			# (a ceiling, a lintel); never down beside a counter.
			var oy: float = moved.end.y - blocker.position.y \
				if blocker.position.y > moved.get_center().y else INF
			if ox <= 0.0 or oz <= 0.0:
				continue
			if oy <= ox and oy <= oz:
				step.y = minf(step.y, -oy)
			elif ox <= oz:
				var sx: float = signf(mid.x) if mid.x != 0.0 else 1.0
				step.x = maxf(step.x, ox) if sx > 0.0 else minf(step.x, -ox)
			else:
				var sz: float = signf(mid.z) if mid.z != 0.0 else 1.0
				step.z = maxf(step.z, oz) if sz > 0.0 else minf(step.z, -oz)
		if step == Vector3.ZERO:
			break
		push += step
	return Vector3(clampf(push.x, -cap, cap), clampf(push.y, -cap, 0.0), clampf(push.z, -cap, cap))

## Bisection steps for `wall_nudge`'s reach in one direction (a 30-unit probe
## to about 0.1 unit).
const NUDGE_STEPS: int = 8
const _NUDGE_DIRECTIONS: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]

## How far to draw a body off the walls around it (PT9-2). Presentation only.
##
## The sim body is a sphere of `sim_radius` (20); the drawn figure's shoulders
## and arms reach further, so a body standing flush against a wall showed its
## elbow through it. `chest` is a point at the figure's chest height over the
## sim centre. In each of the four axis directions (the houses are axis-aligned
## and mirrored by a half turn, so four are exact) the free distance to the
## first blocker within `drawn_radius` is bisected, and the body is pushed the
## other way by what is missing. Each axis is capped at `drawn_radius -
## sim_radius`, so a corner pushes on both and a narrow gap (both sides short)
## cancels out. Returns the horizontal offset; zero on open floor.
static func wall_nudge(collision: WorldCollisionDef, chest: Vector3, sim_radius: float,
		drawn_radius: float) -> Vector3:
	var cap: float = drawn_radius - sim_radius
	if collision == null or cap <= 0.0:
		return Vector3.ZERO
	var push: Vector3 = Vector3.ZERO
	for direction: Vector3 in _NUDGE_DIRECTIONS:
		if not collision.blocks_segment(chest, chest + direction * drawn_radius):
			continue
		var free: float = 0.0
		var hit: float = drawn_radius
		for i: int in NUDGE_STEPS:
			var middle: float = (free + hit) * 0.5
			if collision.blocks_segment(chest, chest + direction * middle):
				hit = middle
			else:
				free = middle
		push -= direction * (drawn_radius - free)
	return Vector3(clampf(push.x, -cap, cap), 0.0, clampf(push.z, -cap, cap))

## PT18-2 / PT19-12: how far to draw a body off the blockers around it, for a
## pose that reaches `reach` from its centre line (x to the side, y to the
## front, z to the back: the clip's, from `clip_reach`), facing `facing` (+z of
## that basis is the figure's front). Feet at `feet` (its centre's x, z),
## `height` tall. Presentation only.
##
## The pose's outline is REACH_POINTS points round the centre, point k at
## `reach_toward` of its direction (what the clip audit samples), never closer
## than `clearance`, plus DRESSING_GAP. Every blocker spanning the waist to the
## chest (0.35 to 0.6 of the height: a 120 counter, a wall, a jamb; not a
## stair step under the waist) is met at its nearest point to the centre: the
## box lies wholly beyond the line through that point square to the way to it,
## so pushing the outline back until its furthest point that way is on the line
## clears the whole box - a face and an OUTER corner (a jamb's edge, a counter's
## end) alike. PT18-2 probed eight fixed directions from the chest and the
## waist instead, and an arm reaching between two of them went 2-13 cm into a
## counter end or a jamb (28 audit findings). Per axis the largest push each way
## is kept (two boxes of one wall do not push twice) and the two ways added (a
## narrow gap cancels out), each capped at the widest reach less `sim_radius`.
## Zero reach = plain `clearance` all round.
static func body_reach(collision: WorldCollisionDef, feet: Vector3, height: float, sim_radius: float,
		reach: Vector3, facing: Basis, clearance: float) -> Vector3:
	if collision == null:
		return Vector3.ZERO
	var to_world: Basis = facing.orthonormalized()
	var outline: PackedVector2Array = PackedVector2Array()
	var widest: float = clearance
	for k: int in REACH_POINTS:
		var angle: float = TAU * float(k) / float(REACH_POINTS)
		var local: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		var drawn: float = maxf(reach_toward(reach, local) + DRESSING_GAP, clearance)
		widest = maxf(widest, drawn)
		var world: Vector3 = to_world * (local * drawn)
		outline.append(Vector2(world.x, world.z))
	var cap: float = widest - sim_radius
	if cap <= 0.0:
		return Vector3.ZERO
	var low: float = feet.y + height * 0.35
	var high: float = feet.y + height * 0.6
	var centre: Vector2 = Vector2(feet.x, feet.z)
	var plus: Vector2 = Vector2.ZERO
	var minus: Vector2 = Vector2.ZERO
	for index: int in collision.blockers_near(Vector3(feet.x - widest, low, feet.z - widest),
			Vector3(feet.x + widest, high, feet.z + widest)):
		var box: AABB = collision.blockers[index]
		if box.end.y < low or box.position.y > high:
			continue
		var nearest: Vector2 = Vector2(clampf(centre.x, box.position.x, box.end.x),
			clampf(centre.y, box.position.z, box.end.z))
		var away: Vector2 = nearest - centre
		var gap: float = away.length()
		if gap < 0.001 or gap >= widest:
			continue
		var toward: Vector2 = away / gap
		var furthest: float = 0.0
		for point: Vector2 in outline:
			furthest = maxf(furthest, point.dot(toward))
		if furthest <= gap:
			continue
		var push: Vector2 = -toward * (furthest - gap)
		plus = plus.max(push)
		minus = minus.min(push)
	var total: Vector2 = plus + minus
	return Vector3(clampf(total.x, -cap, cap), 0.0, clampf(total.y, -cap, cap))

## `body_reach`'s outline points; the clip audit samples the same sixteen.
const REACH_POINTS: int = 16

## PT18-2: a reaching pose stops this far off a wall face, so the 4 cm picture
## frames, the certificate and the coat rack hung flush on it are not brushed.
const DRESSING_GAP: float = 3.0

## How far a pose reaching `reach` (side, front, back) reaches along `local`, a
## direction in the body's own frame (+z front): the ellipse through them.
static func reach_toward(reach: Vector3, local: Vector3) -> float:
	var flat: Vector2 = Vector2(local.x, local.z).normalized()
	var ahead: float = reach.y if flat.y >= 0.0 else reach.z
	return Vector2(flat.x * reach.x, flat.y * ahead).length()

## PT18-2: how far each play clip's pose reaches from the body's centre line
## above the knee (side, front, back), the widest member's; written by
## `tools/clip_audit.gd --write-reach`. Zero for a clip it does not list.
const REACH_PATH: String = "res://content/figure_reach.cfg"
static var _reach: Dictionary = {}
static var _reach_read: bool = false

static func clip_reach(clip: StringName) -> Vector3:
	if not _reach_read:
		_reach_read = true
		var file: ConfigFile = ConfigFile.new()
		if file.load(REACH_PATH) == OK and file.has_section("reach"):
			for key: String in file.get_section_keys("reach"):
				var row: Variant = file.get_value("reach", key, [])
				if row is Array and (row as Array).size() == 3:
					_reach[StringName(key)] = Vector3(float(row[0]), float(row[1]), float(row[2]))
	return _reach.get(clip, Vector3.ZERO)

## The highest blocker top at or just above-below `point` whose footprint holds
## it: the floor a body there stands on, or would land on. -INF over nothing.
func floor_below(point: Vector3) -> float:
	var best: float = -INF
	var cell: Vector2i = Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	for index: int in _cells.get(cell, PackedInt32Array()):
		var box: AABB = _blockers[index]
		if point.x < box.position.x or point.x > box.end.x \
				or point.z < box.position.z or point.z > box.end.z:
			continue
		var top: float = box.end.y
		if top <= point.y + SNAP and top > best:
			best = top
	return best

func _index() -> void:
	for index: int in _blockers.size():
		var box: AABB = _blockers[index]
		for x: int in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for z: int in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
				var key: Vector2i = Vector2i(x, z)
				var held: PackedInt32Array = _cells.get(key, PackedInt32Array())
				held.append(index)
				_cells[key] = held
