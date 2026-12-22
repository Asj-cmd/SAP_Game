class_name RoomShading
extends RefCounted
## The "Rich" lighting's fake layers (PT15-14): what the Compatibility renderer has
## no ambient occlusion or baked light for.
##
## - Darker seams: a soft dark strip along the foot and the top of every room wall
##   (on the wall and on the floor / ceiling beside it) and down every inside
##   corner where two walls meet.
## - A soft dark patch under every indoor piece of furniture (contact shadow).
## - A faint warm patch of sun on the floor inside every exterior opening that
##   faces the sun (the opening projected along the sun), a fainter cool one
##   inside the others. PT21-6: a doorway with a swinging door (the front door)
##   gets its patch as its own mesh and material, and DoorSwinger fades it with
##   the door (`door_light`), so a shut door lets no light in.
## - PT21-6: a soft warm glow round every lamp (table, desk and floor lamps):
##   on the floor round it and on the top it stands on. Patches, not lights (a
##   real light per lamp costs the Compatibility renderer a redraw per object).
##
## Presentation only: built from what ShellBuilder found in the blockers (wall
## cells, openings) and the level's furniture boxes; nothing here has collision
## or is read by a rule. Two meshes in all, plus one per swinging door: the dark
## layers share one alpha material, the light patches one additive material. Unshaded, no depth write,
## cast nothing. Shown only while the lighting choice is Rich
## (`WorldBackdrop.apply_lighting`), through the node group GROUP.
##
## The soft edges are vertex alpha, not textures: a seam strip runs from its alpha
## at the seam to 0 across, and fades in over TAPER where its wall simply ends (a
## doorway's jamb); a patch is a 3x3 grid, its alpha inside, 0 round the rim.

const GROUP: StringName = &"rich_lighting"

## What a wall cell's end meets, beyond its edge (ShellBuilder._end_kind).
const END_OPEN: int = 0      ## nothing: a doorway, the end of a wall
const END_CONTINUES: int = 1 ## the same wall goes on (a cut in the face)
const END_CORNER: int = 2    ## another wall across it: an inside corner

## Seam strips (units = cm).
## (The first set, about 0.6x these, only showed in a x6 difference image.)
const SEAM_ALPHA: float = 0.55
const CEILING_ALPHA: float = 0.42
const CORNER_ALPHA: float = 0.4
const FOOT_HEIGHT: float = 60.0
const FLOOR_REACH: float = 60.0
const TOP_HEIGHT: float = 45.0
const CEILING_REACH: float = 45.0
const CORNER_WIDTH: float = 50.0
const TAPER: float = 25.0
## A cell shorter than this along its seam (a doorway's reveal, a stair's step)
## gets no seam strips; one lower than this no corner strip.
const MIN_SPAN: float = 60.0
## Off the face it lies on, so it does not fight it (over the skirting for the
## foot strip). Floors: under every rug (2.0-3.2 over the floor, PT10-6).
const WALL_OFF: float = 0.6
const FLOOR_OFF: float = 1.0
## Furniture contact patches: over the rugs, so a bed on a rug still has one;
## grown less than a wall's 30 so none reaches through a wall.
const FURNITURE_ALPHA: float = 0.62
const FURNITURE_GROW: float = 28.0
const FURNITURE_LIFT: float = 3.6
## Window light.
const WINDOW_LIFT: float = 3.8
const SUN_COLOUR: Color = Color(1.0, 0.84, 0.6)
const SUN_ALPHA: float = 0.55
const SKY_COLOUR: Color = Color(0.78, 0.86, 1.0)
const SKY_ALPHA: float = 0.2
## How far into the room a shaded opening's sky patch reaches.
const SKY_REACH: float = 120.0
## The sun patch is the opening projected along the sun, times this.
const SUN_REACH_SCALE: float = 1.0
const BLACK: Color = Color(0.0, 0.0, 0.0)
## PT21-6: the lamps' glow (additive): which props are lamps, its colour, its
## strength on the floor and on the top the lamp stands on, and its reach (cm,
## from the lamp's middle) on each.
const LAMP_MODELS: Array[StringName] = [&"table_lamp", &"desk_lamp", &"floor_lamp"]
const LAMP_COLOUR: Color = Color(1.0, 0.74, 0.45)
## (Round 1, 0.16 / 0.22 fading from the very middle: not seen in the frames.)
const LAMP_FLOOR_ALPHA: float = 0.3
const LAMP_TOP_ALPHA: float = 0.36
const LAMP_FLOOR_REACH: float = 120.0
const LAMP_TOP_REACH: float = 55.0
## The share of each side that fades to the rim (the rest is a full-strength core).
const LAMP_EDGE: float = 0.35
## A table lamp's top counts as the one it stands on within this (cm).
const LAMP_REST: float = 4.0
## PT21-7 (PT21-6 redo): a lamp within LAMP_WALL_NEAR of a room wall also
## lights that wall: a soft square LAMP_WALL_HALF to each side and up/down,
## centred on its shade (LAMP_SHADE: cm over the lamp's foot, per model). The
## top patch alone is a sliver from a standing view.
const LAMP_WALL_NEAR: float = 50.0
const LAMP_WALL_HALF: float = 60.0
const LAMP_WALL_ALPHA: float = 0.3
const LAMP_SHADE: Dictionary[StringName, float] = {&"table_lamp": 38.0, &"desk_lamp": 40.0,
	&"floor_lamp": 135.0}
var lamp_walls: int = 0

var _dark: SurfaceTool = SurfaceTool.new()
var _light: SurfaceTool = SurfaceTool.new()
var _dark_used: bool = false
var _light_used: bool = false
## PT21-6: one light patch per swinging-door doorway, by its box.
var _door_lights: Dictionary[AABB, SurfaceTool] = {}
var seams: int = 0
var patches: int = 0
var windows: int = 0
var sunlit: int = 0
var lamps: int = 0
var lamp_tops: int = 0

func _init() -> void:
	_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_light.begin(Mesh.PRIMITIVE_TRIANGLES)

## One room wall cell (ShellBuilder): the face lies on `plane` across `axis` (0 or
## 2), facing `sign` into its room; it runs `lo`..`hi` along `along` and `low`..
## `high` up. `floor_y` is the drawn floor under its foot (NAN: none), `ceiling`
## whether a ceiling meets its top. `foot_ends` / `top_ends` / `mid_ends` are the
## END_* at its lo / hi ends at foot, top and mid height. `skirting` is how far the
## skirting stands off the wall.
func wall_cell(axis: int, sign: float, plane: float, along: int, lo: float, hi: float,
		low: float, high: float, floor_y: float, ceiling: bool, foot_ends: Vector2i,
		top_ends: Vector2i, mid_ends: Vector2i, skirting: float) -> void:
	var normal: Vector3 = Vector3.ZERO
	normal[axis] = sign
	var run: Vector3 = Vector3.ZERO
	run[along] = 1.0
	var length: float = hi - lo
	var height: float = high - low
	var base: Vector3 = Vector3.ZERO
	base[axis] = plane
	base[along] = lo
	if length >= MIN_SPAN and not is_nan(floor_y):
		var foot: Vector3 = base + normal * (skirting + WALL_OFF)
		foot.y = floor_y
		_strip(_dark, foot, run, Vector3.UP, length, minf(FOOT_HEIGHT, high - floor_y),
			SEAM_ALPHA, BLACK, foot_ends)
		var on_floor: Vector3 = base
		on_floor.y = floor_y + FLOOR_OFF
		_strip(_dark, on_floor, run, normal, length, FLOOR_REACH, SEAM_ALPHA, BLACK, foot_ends)
		seams += 1
	if length >= MIN_SPAN and ceiling:
		var top: Vector3 = base + normal * WALL_OFF
		top.y = high
		_strip(_dark, top, run, Vector3.DOWN, length, minf(TOP_HEIGHT, height), CEILING_ALPHA,
			BLACK, top_ends)
		var under: Vector3 = base
		under.y = high - FLOOR_OFF
		_strip(_dark, under, run, normal, length, CEILING_REACH, CEILING_ALPHA, BLACK, top_ends)
		seams += 1
	if height >= MIN_SPAN:
		for end: int in 2:
			if mid_ends[end] != END_CORNER:
				continue
			var edge: Vector3 = base + normal * WALL_OFF
			edge[along] = lo if end == 0 else hi
			edge.y = low
			var across: Vector3 = run if end == 0 else -run
			_strip(_dark, edge, Vector3.UP, across, height, minf(CORNER_WIDTH, length * 0.5),
				CORNER_ALPHA, BLACK, Vector2i(END_CORNER, END_CORNER))
			seams += 1

## A soft dark patch under each indoor piece of furniture. `floor_lift` is what
## the drawn floor adds on the lot's ground (`lot_top`): ShellBuilder.GROUND_LIFT.
func furniture(boxes: Array[AABB], zones: Array[ZoneDef], lot_top: float, floor_lift: float) -> void:
	for box: AABB in boxes:
		var middle: Vector3 = box.get_center()
		var indoors: bool = false
		for zone: ZoneDef in zones:
			if not zone.outdoor and zone.bounds.has_point(middle):
				indoors = true
				break
		if not indoors:
			continue
		var floor_y: float = box.position.y + (floor_lift if absf(box.position.y - lot_top) < 1.0 else 0.0)
		var corner: Vector3 = Vector3(box.position.x, floor_y + FURNITURE_LIFT, box.position.z)
		_soft_patch(_dark, corner, Vector3(box.size.x, 0.0, 0.0), Vector3(0.0, 0.0, box.size.z),
			FURNITURE_GROW / maxf(box.size.x, 1.0), FURNITURE_GROW / maxf(box.size.z, 1.0),
			true, FURNITURE_ALPHA, BLACK, Rect2())
		patches += 1

## The light through one exterior opening onto the floor of its room: the
## opening runs `o0`..`o1` along `along` in the wall's inner face `plane`
## (across `thin`), `inward` (+1 / -1 along `thin`) into the room, from the drawn
## floor `floor_y` up to `head`. `room` is the room's footprint (x, z); the patch
## is kept inside it. `door_box`, when not empty, is the doorway's box: it has a
## swinging door, so its patch goes into that doorway's own mesh (PT21-6).
func window(o0: float, o1: float, along: int, thin: int, plane: float, inward: float,
		floor_y: float, head: float, room: Rect2, door_box: AABB = AABB()) -> void:
	var into: Vector3 = Vector3.ZERO
	into[thin] = inward
	var start: Vector3 = Vector3.ZERO
	start[thin] = plane
	start[along] = o0
	start.y = floor_y + WINDOW_LIFT
	var width: Vector3 = Vector3.ZERO
	width[along] = o1 - o0
	var sun: Vector3 = sun_direction()
	var travel: Vector3 = Vector3(sun.x, 0.0, sun.z) / maxf(-sun.y, 0.05)
	var reach: Vector3 = into * SKY_REACH
	var colour: Color = SKY_COLOUR
	var alpha: float = SKY_ALPHA
	if travel.dot(into) > 0.05:
		reach = travel * (head - floor_y) * SUN_REACH_SCALE
		colour = SUN_COLOUR
		alpha = SUN_ALPHA
		sunlit += 1
	var tool: SurfaceTool = _light
	if door_box.size != Vector3.ZERO:
		if not _door_lights.has(door_box):
			_door_lights[door_box] = SurfaceTool.new()
			_door_lights[door_box].begin(Mesh.PRIMITIVE_TRIANGLES)
		tool = _door_lights[door_box]
	_soft_patch(tool, start, width, reach, minf(0.25, 40.0 / maxf(o1 - o0, 1.0)), 0.3,
		false, alpha, colour, room)
	windows += 1

## PT21-6: a soft warm glow round each lamp among `props`: on the floor of its
## room and on the top it stands on (a blocking piece among `boxes` whose top is
## the lamp's foot; a floor lamp stands on the floor). Each is kept inside the
## room it is in. `lot_top` / `floor_lift` as for `furniture`.
func lamp_glow(props: Array[PropPlacement], boxes: Array[AABB], zones: Array[ZoneDef],
		lot_top: float, floor_lift: float) -> void:
	for prop: PropPlacement in props:
		if not LAMP_MODELS.has(prop.model):
			continue
		var middle: Vector3 = prop.box.get_center()
		var room: ZoneDef = null
		for zone: ZoneDef in zones:
			if not zone.outdoor and zone.bounds.has_point(middle):
				room = zone
				break
		if room == null:
			continue
		var clip: Rect2 = Rect2(room.bounds.position.x, room.bounds.position.z,
			room.bounds.size.x, room.bounds.size.z)
		var foot: float = prop.box.position.y
		var floor_y: float = foot
		for box: AABB in boxes:
			if absf(box.end.y - foot) <= LAMP_REST and middle.x >= box.position.x \
					and middle.x <= box.end.x and middle.z >= box.position.z and middle.z <= box.end.z:
				floor_y = box.position.y
				_glow(Vector3(middle.x, foot + FURNITURE_LIFT, middle.z), LAMP_TOP_REACH,
					LAMP_TOP_ALPHA, clip)
				lamp_tops += 1
				break
		if absf(floor_y - lot_top) < 1.0:
			floor_y += floor_lift
		_glow(Vector3(middle.x, floor_y + WINDOW_LIFT, middle.z), LAMP_FLOOR_REACH,
			LAMP_FLOOR_ALPHA, clip)
		_wall_glow(Vector3(middle.x, foot + float(LAMP_SHADE.get(prop.model, 40.0)), middle.z), clip)
		lamps += 1

## PT21-7: the glow on the nearest wall of the room (`clip`) when the lamp at
## `shade` (its shade's middle) stands within LAMP_WALL_NEAR of it.
func _wall_glow(shade: Vector3, clip: Rect2) -> void:
	# [distance, axis across the wall, the wall's plane, which way is into the room]
	var walls: Array[Array] = [
		[shade.x - clip.position.x, 0, clip.position.x, 1.0],
		[clip.end.x - shade.x, 0, clip.end.x, -1.0],
		[shade.z - clip.position.y, 2, clip.position.y, 1.0],
		[clip.end.y - shade.z, 2, clip.end.y, -1.0],
	]
	var best: Array = walls[0]
	for wall: Array in walls:
		if float(wall[0]) < float(best[0]):
			best = wall
	if float(best[0]) < 0.0 or float(best[0]) > LAMP_WALL_NEAR:
		return
	var axis: int = int(best[1])
	var along: int = 2 if axis == 0 else 0
	var corner: Vector3 = shade
	corner[axis] = float(best[2]) + float(best[3]) * WALL_OFF
	corner[along] -= LAMP_WALL_HALF
	corner.y -= LAMP_WALL_HALF
	var run: Vector3 = Vector3.ZERO
	run[along] = LAMP_WALL_HALF * 2.0
	_soft_patch(_light, corner, run, Vector3(0.0, LAMP_WALL_HALF * 2.0, 0.0), LAMP_EDGE, LAMP_EDGE,
		false, LAMP_WALL_ALPHA, LAMP_COLOUR, clip)
	lamp_walls += 1

## A soft square of lamp light centred on `centre`, `reach` to each side, its
## alpha falling to 0 at the rim from the middle.
func _glow(centre: Vector3, reach: float, alpha: float, clip: Rect2) -> void:
	_soft_patch(_light, centre - Vector3(reach, 0.0, reach), Vector3(reach * 2.0, 0.0, 0.0),
		Vector3(0.0, 0.0, reach * 2.0), LAMP_EDGE, LAMP_EDGE, false, alpha, LAMP_COLOUR, clip)

## Where the match sun's light travels (WorldBackdrop.SUN_ROTATION_DEG, the
## rotation a Node3D applies: Y, then X, then Z).
static func sun_direction() -> Vector3:
	var turn: Basis = Basis.from_euler(WorldBackdrop.SUN_ROTATION_DEG * (PI / 180.0))
	return turn * Vector3.FORWARD

## The finished layers, hidden unless the lighting is Rich. Empty when nothing
## was added.
func nodes() -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for pair: Array in [[_dark, _dark_used, false, "room_shading_dark"],
			[_light, _light_used, true, "room_shading_light"]]:
		if not bool(pair[1]):
			continue
		var tool: SurfaceTool = pair[0]
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = String(pair[3])
		view.mesh = tool.commit()
		view.material_override = _material(bool(pair[2]))
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Out of the room lamps' reach (unlit anyway), like ContactShadows.
		view.layers = WorldBackdrop.OUTDOOR_LAYER
		view.add_to_group(GROUP)
		view.visible = WorldBackdrop.rich_lighting
		made.append(view)
	# PT21-6: one per swinging door, its own material (DoorSwinger.follow_lights
	# sets its alpha from the leaves); full strength until a door takes it.
	for box: AABB in _door_lights:
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "room_shading_door_light"
		view.mesh = _door_lights[box].commit()
		view.material_override = _material(true)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.layers = WorldBackdrop.OUTDOOR_LAYER
		view.set_meta(&"doorway", box)
		view.add_to_group(GROUP)
		view.visible = WorldBackdrop.rich_lighting
		made.append(view)
	return made

static func _material(additive: bool) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	look.disable_receive_shadows = true
	look.disable_fog = true
	return look

## A strip from `origin`, `length` along `run`, `width` across `out`: `alpha` on
## the seam side, 0 on the far side. An END_OPEN end (`ends` x = the origin end,
## y = the far end) fades in over TAPER.
func _strip(tool: SurfaceTool, origin: Vector3, run: Vector3, out: Vector3, length: float,
		width: float, alpha: float, colour: Color, ends: Vector2i) -> void:
	if length <= 0.0 or width <= 0.0:
		return
	var taper: float = minf(TAPER, length * 0.5)
	var stops: Array[float] = [0.0]
	if ends.x == END_OPEN:
		stops.append(taper)
	if ends.y == END_OPEN:
		stops.append(length - taper)
	stops.append(length)
	for i: int in stops.size() - 1:
		var s0: float = stops[i]
		var s1: float = stops[i + 1]
		if s1 - s0 < 0.01:
			continue
		var a0: float = alpha * _fade(s0, length, taper, ends)
		var a1: float = alpha * _fade(s1, length, taper, ends)
		var p0: Vector3 = origin + run * s0
		var p1: Vector3 = origin + run * s1
		_quad(tool, [p0, p1, p1 + out * width, p0 + out * width],
			[a0, a1, 0.0, 0.0], colour)
	_mark(tool)

static func _fade(s: float, length: float, taper: float, ends: Vector2i) -> float:
	var f: float = 1.0
	if ends.x == END_OPEN and s < taper:
		f = minf(f, s / taper)
	if ends.y == END_OPEN and s > length - taper:
		f = minf(f, (length - s) / taper)
	return clampf(f, 0.0, 1.0)

## A soft parallelogram `corner` + u * `side_u` + v * `side_v`, as a 3x3 grid:
## `alpha` inside, 0 round the rim. `grown`: the rim lies OUTSIDE the
## parallelogram by `edge_u` / `edge_v` of a side (a contact patch); else inside
## it. A non-empty `clip` (x, z) holds every point inside it.
func _soft_patch(tool: SurfaceTool, corner: Vector3, side_u: Vector3, side_v: Vector3,
		edge_u: float, edge_v: float, grown: bool, alpha: float, colour: Color, clip: Rect2) -> void:
	var us: Array[float] = [0.0, edge_u, 1.0 - edge_u, 1.0]
	var vs: Array[float] = [0.0, edge_v, 1.0 - edge_v, 1.0]
	if grown:
		us = [-edge_u, 0.0, 1.0, 1.0 + edge_u]
		vs = [-edge_v, 0.0, 1.0, 1.0 + edge_v]
	var points: Array[Vector3] = []
	var alphas: Array[float] = []
	for j: int in 4:
		for i: int in 4:
			var p: Vector3 = corner + side_u * us[i] + side_v * vs[j]
			if clip.size.x > 0.0:
				p.x = clampf(p.x, clip.position.x, clip.end.x)
				p.z = clampf(p.z, clip.position.y, clip.end.y)
			points.append(p)
			alphas.append(alpha if i in [1, 2] and j in [1, 2] else 0.0)
	for j: int in 3:
		for i: int in 3:
			var k: Array[int] = [j * 4 + i, j * 4 + i + 1, (j + 1) * 4 + i + 1, (j + 1) * 4 + i]
			_quad(tool, [points[k[0]], points[k[1]], points[k[2]], points[k[3]]],
				[alphas[k[0]], alphas[k[1]], alphas[k[2]], alphas[k[3]]], colour)
	_mark(tool)

func _mark(tool: SurfaceTool) -> void:
	if tool == _dark:
		_dark_used = true
	elif tool == _light:
		_light_used = true

## Two triangles; the diagonal through the corner with the most alpha, so a
## corner cell of a patch fades evenly instead of along a crease.
static func _quad(tool: SurfaceTool, corners: Array[Vector3], alphas: Array[float],
		colour: Color) -> void:
	var start: int = 0
	for i: int in 4:
		if alphas[i] > alphas[start]:
			start = i
	var order: Array[int] = [start, (start + 1) % 4, (start + 2) % 4,
		start, (start + 2) % 4, (start + 3) % 4]
	for index: int in order:
		tool.set_color(Color(colour.r, colour.g, colour.b, alphas[index]))
		tool.add_vertex(corners[index])
