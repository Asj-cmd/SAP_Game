extends SceneTree
## PT18-2: the clipping audit. Builds what the game draws (the baked house, the
## shell, every furniture piece, the posed figures, the thrown bundle's arc, the
## lineup and the end sets) and reports every place one drawn thing goes into
## another, one line each:
##   CLIP <check> <where> <x,y,z> <what> hit <what> (<depth> cm)
## then `CLIP_SUMMARY total=N <check>=n ...`. Exit 1 on any finding.
##   node autobuild/clip_audit.mjs [--only=props,doors,bundles,bodies,lineup,ending]
## A measuring tool, not a test; nothing here changes the game.
##
## Tolerances (DECISIONS PT18-2): props 1 cm, skinned bodies 2 cm (skinning and
## decimation noise). Solids are read as COLUMNS: on a 2 cm grid over the floor,
## each cell holds the lowest and highest point of the thing over it, so a table
## is solid only from its top's underside to its top over the knee space, not
## down to the floor. A point is inside when it is deeper than the tolerance in
## its own column and in the columns the tolerance away on every side.

const PROP_TOL: float = 1.0
const BODY_TOL: float = 2.0
const CELL: float = 2.0
const SECTIONS: Array[String] = ["props", "doors", "gaps", "panels", "bundles", "bodies", "lineup", "ending"]
## Wall-hung dressing never stands on anything: PT19-4, the placement's `wall`
## flag (build_house.gd's `_hang` and the coat rack), not a list of names.
static func _hung(piece: Dictionary) -> bool:
	return (piece["p"] as PropPlacement).wall
## Flat on the floor, their edges reach under it on purpose (PT10-6). PT21-2:
## the sheets of papers on the study desk too (1 cm thin: shrunk by PROP_TOL
## their box went negative, 834 engine errors a run).
const FLAT: Array[String] = ["rug", "doormat", "papers"]
## The play clips a body uses in a match (the end-sequence and lineup clips are
## checked in their own scenes). In place: any facing, so the reach all round;
## moving: the reach across the way it goes (moving INTO a wall stops it).
const IN_PLACE: Array[String] = ["idle", "crouch_idle", "grab", "interact", "throw", "jump_start",
	"jump_air", "jump_land", "carry_idle", "carry_crouch_idle", "carry_throw", "carry_jump_air"]
const MOVING: Array[String] = ["walk", "walk_loose", "jog", "crouch_walk", "carry_walk", "carry_jog",
	"carry_crouch_walk"]

var _only: Array[String] = []
var _counts: Dictionary[String, int] = {}
var _total: int = 0
var _level: MatchLevel = null
var _theme: ArtTheme = null
var _blockers: Array[AABB] = []
var _walls: Array[AABB] = []
var _ground: AABB = AABB()
## PT20-4: the patios' boxes (flat `patio` props, drawn by ExteriorBuilder): a
## floor pieces stand on.
var _patios: Array[AABB] = []
## PT22-1: the ground-floor rooms (indoor zones standing on the lot ground),
## where the floor drawn is the shell's finish, ShellBuilder.GROUND_LIFT over
## the ground blocker's top: a piece stood on that finish rests, not floats.
var _indoor_ground: Array[AABB] = []
var _frame: int = 0
var _section: String = ""

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	return false

func _run() -> void:
	var started: int = Time.get_ticks_msec()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only.assign(arg.substr(7).split(","))
	_theme = ArtTheme.current()
	_level = MatchLevel.new()
	var furniture: Dictionary[AABB, bool] = {}
	for box: AABB in _level.level.furniture:
		furniture[box] = true
	for box: AABB in _level.collision.blockers:
		_blockers.append(box)
		if not furniture.has(box):
			_walls.append(box)
	_ground = WorldBackdrop.widest_blocker(_blockers)
	for zone: ZoneDef in _level.level.zones:
		if not zone.outdoor and absf(zone.bounds.position.y - _ground.end.y) < 0.5:
			_indoor_ground.append(zone.bounds)
	if OS.get_cmdline_user_args().has("--write-reach"):
		_write_reach()
	for section: String in SECTIONS:
		if not _only.is_empty() and not _only.has(section):
			continue
		_section = section
		_counts[section] = 0
		var t0: int = Time.get_ticks_msec()
		call("_check_" + section)
		print("CLIP_SECTION %s %d findings %.1f s" % [section, _counts[section],
			float(Time.get_ticks_msec() - t0) / 1000.0])
	var line: String = "CLIP_SUMMARY total=%d" % _total
	for section: String in _counts:
		line += " %s=%d" % [section, _counts[section]]
	line += " seconds=%.0f" % (float(Time.get_ticks_msec() - started) / 1000.0)
	print(line)
	quit(1 if _total > 0 else 0)

func _find(where: String, at: Vector3, what: String, hit: String, depth: float) -> void:
	_counts[_section] += 1
	_total += 1
	print("CLIP %s %s %.0f,%.0f,%.0f %s hit %s (%.1f cm)" % [_section, where, at.x, at.y, at.z,
		what, hit, depth])

# ---- geometry helpers ----

## Every triangle under `node`, in `node`'s parent space times `to_root`, as
## corner triples.
static func _tris(node: Node, to_root: Transform3D, out: PackedVector3Array) -> void:
	var here: Transform3D = to_root
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = to_root * spatial.transform
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null and view.visible:
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				index = arrays[Mesh.ARRAY_INDEX]
			var count: int = index.size() if index.size() > 0 else verts.size()
			for t: int in count:
				out.append(here * verts[index[t] if index.size() > 0 else t])
	for child: Node in node.get_children():
		_tris(child, here, out)

static func _box_of(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box: AABB = AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box

## The corners plus points every `step` along each edge.
static func _samples(tris: PackedVector3Array, step: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for t: int in range(0, tris.size(), 3):
		for e: int in 3:
			var a: Vector3 = tris[t + e]
			var b: Vector3 = tris[t + (e + 1) % 3]
			out.append(a)
			var n: int = int(a.distance_to(b) / step)
			for k: int in range(1, n):
				out.append(a.lerp(b, float(k) / float(n)))
	return out

## Column field: cell -> Vector2(lowest, highest).
static func _columns(tris: PackedVector3Array) -> Dictionary:
	var field: Dictionary = {}
	for t: int in range(0, tris.size(), 3):
		var a: Vector3 = tris[t]
		var b: Vector3 = tris[t + 1]
		var c: Vector3 = tris[t + 2]
		var x0: int = floori(minf(a.x, minf(b.x, c.x)) / CELL)
		var x1: int = floori(maxf(a.x, maxf(b.x, c.x)) / CELL)
		var z0: int = floori(minf(a.z, minf(b.z, c.z)) / CELL)
		var z1: int = floori(maxf(a.z, maxf(b.z, c.z)) / CELL)
		var den: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) > 1e-6:
			for i: int in range(x0, x1 + 1):
				for k: int in range(z0, z1 + 1):
					var px: float = (float(i) + 0.5) * CELL
					var pz: float = (float(k) + 0.5) * CELL
					var u: float = ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
					var v: float = ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
					var w: float = 1.0 - u - v
					if u < -1e-4 or v < -1e-4 or w < -1e-4:
						continue
					_column_add(field, Vector2i(i, k), u * a.y + v * b.y + w * c.y)
		# Edges, so a wall-like face (no area seen from above) still counts.
		for e: int in 3:
			var p: Vector3 = tris[t + e]
			var q: Vector3 = tris[t + (e + 1) % 3]
			var n: int = maxi(1, int(p.distance_to(q) / (CELL * 0.5)))
			for s: int in n + 1:
				var r: Vector3 = p.lerp(q, float(s) / float(n))
				_column_add(field, Vector2i(floori(r.x / CELL), floori(r.z / CELL)), r.y)
	return field

static func _column_add(field: Dictionary, cell: Vector2i, y: float) -> void:
	var have: Variant = field.get(cell)
	if have == null:
		field[cell] = Vector2(y, y)
	else:
		var span: Vector2 = have
		field[cell] = Vector2(minf(span.x, y), maxf(span.y, y))

## How deep `p` is inside `field` (beyond `tol` on every side), or -1.
static func _depth_in(field: Dictionary, p: Vector3, tol: float) -> float:
	var cell: Vector2i = Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var reach: int = int(ceil(tol / CELL))
	var depth: float = INF
	for offset: Vector2i in [Vector2i.ZERO, Vector2i(reach, 0), Vector2i(-reach, 0),
			Vector2i(0, reach), Vector2i(0, -reach)]:
		var have: Variant = field.get(cell + offset)
		if have == null:
			return -1.0
		var span: Vector2 = have
		var d: float = minf(p.y - span.x, span.y - p.y)
		if d <= tol:
			return -1.0
		depth = minf(depth, d)
	return depth

## How deep `p` is inside `box`, or 0.
static func _box_depth(p: Vector3, box: AABB) -> float:
	if not box.has_point(p):
		return 0.0
	return minf(minf(minf(p.x - box.position.x, box.end.x - p.x), minf(p.y - box.position.y,
		box.end.y - p.y)), minf(p.z - box.position.z, box.end.z - p.z))

static func _kind(model: StringName) -> String:
	return String(model).get_slice("/", 0)

static func _xyz(p: Vector3) -> String:
	return "%.0f,%.0f,%.0f" % [p.x, p.y, p.z]

# ---- props ----

func _check_props() -> void:
	var pieces: Array[Dictionary] = []
	var ground_y: float = _ground.end.y
	_patios.clear()
	for placement: PropPlacement in _level.level.props:
		if placement.model == FurnitureDresser.PATIO:
			_patios.append(placement.box)
		# PT21-4: the planting bed's soil under a balcony holds its plants.
		if placement.model == FurnitureDresser.BALCONY:
			_patios.append(AABB(placement.box.position, Vector3(placement.box.size.x, ExteriorBuilder.BED_SOIL,
				placement.box.size.z)))
		var built: Node3D = FurnitureDresser.build([placement] as Array[PropPlacement], _theme, false, ground_y)
		var tris: PackedVector3Array = PackedVector3Array()
		_tris(built, Transform3D.IDENTITY, tris)
		built.free()
		if tris.is_empty():
			continue
		var name: String = "%s@%s" % [placement.model, _xyz(placement.box.get_center()
			if placement.box.size.x > 0.0 else placement.box.position)]
		pieces.append({"p": placement, "tris": tris, "box": _box_of(tris), "name": name,
			"kind": _kind(placement.model)})
	print("props: %d pieces drawn" % pieces.size())
	if OS.get_cmdline_user_args().has("--plant"):
		_plant(pieces)
	_prop_blockers(pieces)
	_prop_walls(pieces)
	_prop_pairs(pieces)
	_prop_floating(pieces)
	_prop_doorways(pieces)
	_prop_copies(pieces)
	_prop_body_space(pieces)

## PT19-4 `--plant`: proves the resting-contact check sees. The first two
## nightstands are replaced: one lifted 5 cm ("air"), one tipped 8 degrees about
## its low-x bottom edge, so only that edge touches ("tips").
func _plant(pieces: Array[Dictionary]) -> void:
	var planted: int = 0
	for piece: Dictionary in pieces:
		if (piece["p"] as PropPlacement).model != &"nightstand":
			continue
		var box: AABB = piece["box"]
		var moved: PackedVector3Array = PackedVector3Array()
		var turn: Basis = Basis(Vector3.BACK, deg_to_rad(8.0))
		for p: Vector3 in piece["tris"]:
			moved.append(p + Vector3(0.0, 5.0, 0.0) if planted == 0 else box.position + turn * (p - box.position))
		print("props: planted %s on %s" % ["air" if planted == 0 else "tips", piece["name"]])
		piece["tris"] = moved
		piece["box"] = _box_of(moved)
		piece["name"] = "PLANT-air" if planted == 0 else "PLANT-tips"
		planted += 1
		if planted == 2:
			return

## PT19-3: nothing drawn stands in a doorway's clear zone (LevelDef.doorway_zone:
## the opening's full width, DOORWAY_CLEAR each side of its wall, floor to head),
## by its DRAWN bounds, deeper than PROP_TOL. Rugs and mats are flat and left out;
## the blocking boxes are checked by build_house.gd and match_level_test.
func _prop_doorways(pieces: Array[Dictionary]) -> void:
	var zones: Array[AABB] = []
	for opening: AABB in _level.level.doorways:
		zones.append(LevelDef.doorway_zone(opening))
	var checked: int = 0
	for piece: Dictionary in pieces:
		if FLAT.has(piece["kind"]):
			continue
		checked += 1
		var box: AABB = piece["box"]
		for i: int in zones.size():
			var inside: AABB = box.intersection(zones[i])
			var depth: float = minf(inside.size.x, minf(inside.size.y, inside.size.z))
			if box.intersects(zones[i]) and depth > PROP_TOL:
				_find(piece["name"], inside.get_center(), piece["kind"], "doorway-zone-%s[%s..%s]" % [
					_level.level.doorway_kinds[i], _xyz(zones[i].position), _xyz(zones[i].end)], depth)
	print("props: %d pieces checked against %d doorway clear zones" % [checked, zones.size()])
	# PT20-1: nor in the wall strips a window's open leaves rest against, on
	# either face (LevelDef.doorway_rest_zones; a door's leaves rest inside its
	# clear zone, checked above).
	# PT21-3: one face per opening (LevelDef.rest_strips).
	var owner: Array[int] = []
	var rests: Array[AABB] = _level.level.rest_strips(owner)
	for piece: Dictionary in pieces:
		if FLAT.has(piece["kind"]):
			continue
		var drawn: AABB = piece["box"]
		for r: int in rests.size():
			var under: AABB = drawn.intersection(rests[r])
			var deep: float = minf(under.size.x, minf(under.size.y, under.size.z))
			if drawn.intersects(rests[r]) and deep > PROP_TOL:
				_find(piece["name"], under.get_center(), piece["kind"], "leaf-rest-%s[%s..%s]" % [
					_level.level.doorway_kinds[owner[r]], _xyz(rests[r].position), _xyz(rests[r].end)], deep)
	print("props: %d pieces checked against %d leaf rest strips" % [checked, rests.size()])
	# PT20-4: nor where a body dropping out of an upstairs window lands
	# (LevelDef.landing_zones: under the window's outside face, ground to head).
	var landings: Array[AABB] = _level.level.landing_zones()
	for piece: Dictionary in pieces:
		if FLAT.has(piece["kind"]):
			continue
		var shown: AABB = piece["box"]
		for l: int in landings.size():
			var into: AABB = shown.intersection(landings[l])
			var deepest: float = minf(into.size.x, minf(into.size.y, into.size.z))
			if shown.intersects(landings[l]) and deepest > PROP_TOL:
				_find(piece["name"], into.get_center(), piece["kind"], "landing-zone[%s..%s]" % [
					_xyz(landings[l].position), _xyz(landings[l].end)], deepest)
	print("props: %d pieces checked against %d landing zones" % [checked, landings.size()])

## PT20-2: how near (cm, between footprints) two pieces of the same model in one
## room may stand before they read as copy-pasted.
const COPY_REACH: float = 100.0
## PT20-2 (REVIEW): the deliberate sets the copy rule allows: the fitted kitchen
## units, dining chairs, washer and dryer, and (only in a room with a bed) the
## matching nightstands and their lamps either side of it.
const COPY_SETS: Array[StringName] = [&"kitchen_counter", &"kitchen_sink", &"kitchen_stove",
	&"kitchen_drawers", &"kitchen_drawers_oak", &"dining_chair", &"washer", &"dryer", &"desk"]
## PT21-2: the study's two desks are one workstation (the user's deliberate pair).
const COPY_BED_SETS: Array[StringName] = [&"nightstand", &"table_lamp"]

## PT20-2: no two pieces of the same model (the theme's file when it has one,
## else the full id: three monstera ids are one model, art/0 and art/1 two)
## within COPY_REACH of each other, footprint to footprint, in one room (the
## highest-priority zone over the piece's middle). Rugs count too.
func _prop_copies(pieces: Array[Dictionary]) -> void:
	var rooms: Array[int] = []
	var models: Array[String] = []
	var bed_rooms: Dictionary = {}
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		var box: AABB = piece["box"]
		var at: Vector3 = box.get_center()
		at.y = box.position.y + 5.0
		var room: int = -1
		for z: int in _level.level.zones.size():
			var zone: ZoneDef = _level.level.zones[z]
			if zone.bounds.has_point(at) and (room < 0 or zone.priority > _level.level.zones[room].priority):
				room = z
		rooms.append(room)
		models.append(_theme.furniture_models.get(placement.model, String(placement.model)))
		if String(placement.model).begins_with("bed"):
			bed_rooms[room] = true
	var pairs: int = 0
	var exempt: int = 0
	for i: int in pieces.size():
		for j: int in range(i + 1, pieces.size()):
			if models[i] != models[j] or rooms[i] != rooms[j]:
				continue
			var a: AABB = pieces[i]["box"]
			var b: AABB = pieces[j]["box"]
			var gap_x: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
			var gap_z: float = maxf(0.0, maxf(a.position.z - b.end.z, b.position.z - a.end.z))
			var gap: float = Vector2(gap_x, gap_z).length()
			if gap >= COPY_REACH:
				continue
			pairs += 1
			var model: StringName = (pieces[i]["p"] as PropPlacement).model
			if COPY_SETS.has(model) or (COPY_BED_SETS.has(model) and bed_rooms.has(rooms[i])):
				exempt += 1
				continue
			_find(pieces[i]["name"], a.get_center(), pieces[i]["kind"], "copy-of[%s, %.0f cm apart]" % [
				pieces[j]["name"], gap], COPY_REACH - gap)
	print("props: %d same-model pairs within %.0f cm in one room, %d of them allowed sets" % [
		pairs, COPY_REACH, exempt])

## Every blocking piece has its box blocker (build_house.gd's table): fitted,
## not dressing. Runs share one box; the pen is several.
func _prop_blockers(pieces: Array[Dictionary]) -> void:
	var checked: int = 0
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		if not placement.fit or FurnitureDresser.is_dressing(placement.model) or placement.box.size.x <= 0.0 \
				or _hung(piece):
			continue
		checked += 1
		var found: bool = false
		for box: AABB in _level.level.furniture:
			if placement.model == &"jail_pen":
				found = found or placement.box.grow(0.5).encloses(box)
			elif box.grow(0.5).encloses(placement.box):
				found = true
				break
		var listed: bool = false
		for box: AABB in _blockers:
			if box.grow(0.5).encloses(placement.box) or (placement.model == &"jail_pen"
					and placement.box.grow(0.5).encloses(box)):
				listed = true
				break
		if not found or not listed:
			_find(piece["name"], placement.box.get_center(), String(placement.model), "no-blocker-box", 0.0)
	print("props: %d blocking pieces have their blocker checked" % checked)

## Drawn points inside walls, floors and ceilings (the level's blockers less the
## furniture boxes) deeper than PROP_TOL. Rugs and mats reach under the floor on
## purpose (PT10-6) and are left out.
func _prop_walls(pieces: Array[Dictionary]) -> void:
	var points: int = 0
	for piece: Dictionary in pieces:
		if FLAT.has(piece["kind"]):
			continue
		var box: AABB = piece["box"]
		var near: Array[AABB] = []
		for wall: AABB in _walls:
			if wall.intersects(box):
				near.append(wall)
		if near.is_empty():
			continue
		var worst: float = 0.0
		var worst_at: Vector3 = Vector3.ZERO
		var worst_wall: AABB = AABB()
		for p: Vector3 in _samples(piece["tris"], 4.0):
			points += 1
			for wall: AABB in near:
				var d: float = _box_depth(p, wall)
				if d > worst:
					worst = d
					worst_at = p
					worst_wall = wall
		if worst > PROP_TOL:
			_find(piece["name"], worst_at, piece["kind"], "wall/floor[%s..%s]" % [_xyz(worst_wall.position),
				_xyz(worst_wall.end)], worst)
	print("props: %d drawn points tested against %d walls/floors" % [points, _walls.size()])

## Two pieces' drawn solids inside each other. Rugs and mats are left out (a
## piece stands on a rug).
func _prop_pairs(pieces: Array[Dictionary]) -> void:
	var fields: Dictionary = {}
	var pairs: int = 0
	for i: int in pieces.size():
		for k: int in pieces.size():
			if i == k:
				continue
			var a: Dictionary = pieces[i]
			var b: Dictionary = pieces[k]
			if FLAT.has(a["kind"]) or FLAT.has(b["kind"]):
				continue
			if not (a["box"] as AABB).grow(-PROP_TOL).intersects((b["box"] as AABB).grow(-PROP_TOL)):
				continue
			pairs += 1
			if not fields.has(k):
				fields[k] = _columns(b["tris"])
			var worst: float = 0.0
			var worst_at: Vector3 = Vector3.ZERO
			var inside: AABB = (b["box"] as AABB).grow(-PROP_TOL)
			for p: Vector3 in _samples(a["tris"], 2.0):
				if not inside.has_point(p):
					continue
				var d: float = _depth_in(fields[k], p, PROP_TOL)
				if d > worst:
					worst = d
					worst_at = p
			if worst > PROP_TOL:
				var span: Vector2 = fields[k].get(Vector2i(floori(worst_at.x / CELL), floori(worst_at.z / CELL)), Vector2.ZERO)
				_find(a["name"], worst_at, a["kind"], "%s[%.0f..%.0f]" % [b["name"], span.x, span.y], worst)
	print("props: %d overlapping pairs looked at" % pairs)

## PT19-4, resting contact: nothing floats or tips. A standing piece's BASE is
## its drawn points within PROP_TOL of its lowest; every base point must rest on
## a floor or a top (a blocker's top, which a fitted piece's drawn top is, or
## another drawn piece) within PROP_TOL ("air", the worst gap), and the base
## points that rest must surround the middle of the piece's drawn surface
## seen from above (`_centroid`; "tips", how far the middle is outside them), so a piece touching down at
## one edge or one corner is a finding. Wall-hung pieces (the placement's
## `wall` flag) and rugs and mats are left out.
func _prop_floating(pieces: Array[Dictionary]) -> void:
	var checked: int = 0
	var base_points: int = 0
	for piece: Dictionary in pieces:
		if _hung(piece) or FLAT.has(piece["kind"]):
			continue
		checked += 1
		var box: AABB = piece["box"]
		var worst: float = 0.0
		var worst_at: Vector3 = box.position
		var rest: Rect2 = Rect2()
		var resting: int = 0
		var seen: Dictionary = {}
		for p: Vector3 in piece["tris"]:
			if p.y > box.position.y + PROP_TOL or seen.has(p):
				continue
			seen[p] = true
			base_points += 1
			var gap: float = p.y - _support_top(p, piece, pieces)
			if gap > worst:
				worst = gap
				worst_at = p
			if gap <= PROP_TOL:
				var flat: Vector2 = Vector2(p.x, p.z)
				rest = Rect2(flat, Vector2.ZERO) if resting == 0 else rest.expand(flat)
				resting += 1
		if worst > PROP_TOL:
			_find(piece["name"], worst_at, piece["kind"], "air", worst)
			continue
		if ROOTED.has(piece["kind"]):
			continue
		var middle: Vector2 = _centroid(piece["tris"])
		var off: float = Vector2(middle.x - clampf(middle.x, rest.position.x, rest.end.x),
			middle.y - clampf(middle.y, rest.position.y, rest.end.y)).length()
		if off > PROP_TOL:
			_find(piece["name"], Vector3(middle.x, box.position.y, middle.y), piece["kind"], "tips[rests %s..%s]" % [
				"%.0f,%.0f" % [rest.position.x, rest.position.y], "%.0f,%.0f" % [rest.end.x, rest.end.y]], off)
	print("props: %d standing pieces checked for resting contact (%d base points)" % [checked, base_points])

## Plants grow where they stand: a shrub's crown leans off its stem, which the
## soil or its pot holds, so only "air" applies to them, not "tips".
## PT21-2: the arm desk lamp too: its foot is a desk clamp (a 2 x 4 cm screw
## under a 5 cm jaw), which holds the leaning arm as a pot holds a crown.
const ROOTED: Array[String] = ["shrub", "shrub_potted", "desk_lamp", "bed_shrub"]

## The drawn surface's area-weighted middle, seen from above (for a shell of
## even thickness, near the centre of mass; a box's middle is not: a TV's
## panel overhangs its foot's box).
static func _centroid(tris: PackedVector3Array) -> Vector2:
	var sum: Vector3 = Vector3.ZERO
	var area: float = 0.0
	for t: int in range(0, tris.size(), 3):
		var a: float = (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t]).length() * 0.5
		sum += (tris[t] + tris[t + 1] + tris[t + 2]) / 3.0 * a
		area += a
	if area <= 0.0:
		return Vector2(tris[0].x, tris[0].z)
	return Vector2(sum.x / area, sum.z / area)

## The highest floor or top at or under `p` (within PROP_TOL over it): the
## blockers, and (PT19-2) other drawn pieces, a lamp on a nightstand or a shrub
## IN its pot (a point inside another piece's box rests at its own height).
func _support_top(p: Vector3, piece: Dictionary, pieces: Array[Dictionary]) -> float:
	var top: float = -INF
	for blocker: AABB in _blockers:
		if p.x < blocker.position.x or p.x > blocker.end.x or p.z < blocker.position.z \
				or p.z > blocker.end.z or blocker.end.y > p.y + PROP_TOL:
			continue
		var lift: float = 0.0
		if blocker == _ground:
			for room: AABB in _indoor_ground:
				if p.x >= room.position.x and p.x <= room.end.x and p.z >= room.position.z and p.z <= room.end.z:
					lift = ShellBuilder.GROUND_LIFT
					break
		top = maxf(top, blocker.end.y + lift)
	# PT20-4: the patios' drawn slabs (ExteriorBuilder; no blocker, no piece).
	for patio: AABB in _patios:
		if p.x < patio.position.x or p.x > patio.end.x or p.z < patio.position.z \
				or p.z > patio.end.z or patio.end.y > p.y + PROP_TOL:
			continue
		top = maxf(top, patio.end.y)
	for other: Dictionary in pieces:
		var under: AABB = other["box"]
		if is_same(other, piece) or _hung(other) or p.x < under.position.x or p.x > under.end.x \
				or p.z < under.position.z or p.z > under.end.z or under.position.y > p.y + PROP_TOL:
			continue
		top = maxf(top, minf(under.end.y, p.y))
	return top

## Drawn parts a body can walk into: things that block nothing hung at body
## height (wall shelves, coats, curtains, pictures) and the parts of a fitted
## piece that rise over its box (pillows on a bed you stand on). The body is
## measured (`_profile`): per 10 cm band over the feet, the furthest any member
## reaches standing still (all round) or walking (across its way), centred on
## every walkable node and the middle of each level edge, drawn off the walls by
## ContactShadows.wall_nudge as MatchRender does. Loose decor standing on a floor
## or a top (plants, lamps, a toaster, shoes, books) blocks nothing BY DESIGN
## (WORLD_AUTHORING thresholds: a piece blocks at 120 or from 210): a body walks
## through it; listed as CLIP_INFO, not a finding (DECISIONS PT18-2, REVIEW).
const LOOSE: Array[String] = ["boxes", "basket", "shoes", "fruit", "books"]

func _prop_body_space(pieces: Array[Dictionary]) -> void:
	var surface: WalkableSurfaceDef = _level.surface
	var radius: float = _level.tuning.actor_radius
	var bands: PackedFloat32Array = _standing_bands()
	var tall: float = float(bands.size()) * 10.0
	var outer: float = 0.0
	for r: float in bands:
		outer = maxf(outer, r)
	var buckets: Dictionary = {}
	var bucket: float = 100.0
	for n: int in surface.nodes.size():
		var key: Vector2i = Vector2i(floori(surface.nodes[n].x / bucket), floori(surface.nodes[n].z / bucket))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(n)
	var tested: int = 0
	var loose: int = 0
	var on_top: int = 0
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		var blocking: bool = placement.fit and not FurnitureDresser.is_dressing(placement.model) \
			and placement.box.size.x > 0.0
		if FLAT.has(piece["kind"]) or placement.model == &"jail_pen":
			continue
		var is_loose: bool = (not placement.fit and not _hung(piece)) or LOOSE.has(piece["kind"])
		var outside: PackedVector3Array = PackedVector3Array()
		for p: Vector3 in _samples(piece["tris"], 4.0):
			if blocking and placement.box.grow(PROP_TOL).has_point(p):
				continue
			# PT19-4: no body is ever inside a furniture blocker, so a drawn point
			# in one (the laundry worktop over its machines) is in no body's way.
			if _in_furniture(p):
				continue
			outside.append(p)
		if outside.is_empty():
			continue
		tested += 1
		var box: AABB = _box_of(outside).grow(outer + 40.0)
		var worst: float = 0.0
		var worst_at: Vector3 = Vector3.ZERO
		var worst_node: Vector3 = Vector3.ZERO
		var own_top: float = 0.0
		var own_top_at: Vector3 = Vector3.ZERO
		var own_top_node: Vector3 = Vector3.ZERO
		var centres: Array[Vector3] = []
		for i: int in range(floori(box.position.x / bucket), floori(box.end.x / bucket) + 1):
			for k: int in range(floori(box.position.z / bucket), floori(box.end.z / bucket) + 1):
				for n: int in buckets.get(Vector2i(i, k), []):
					var node: Vector3 = surface.nodes[n]
					if node.y - radius > box.end.y or node.y - radius + tall < box.position.y:
						continue
					if Vector2(node.x - clampf(node.x, box.position.x, box.end.x),
							node.z - clampf(node.z, box.position.z, box.end.z)).length() > 0.0:
						continue
					var a: int = surface.edge_offsets[n]
					var b: int = surface.edge_offsets[n + 1] if n + 1 < surface.edge_offsets.size() \
						else surface.edge_targets.size()
					centres.append(node)
					for e: int in range(a, b):
						var other: Vector3 = surface.nodes[surface.edge_targets[e]]
						if absf(other.y - node.y) < 1.0:
							centres.append(node.lerp(other, 0.5))
		for centre: Vector3 in centres:
			var feet: float = centre.y - radius
			var close: PackedVector3Array = PackedVector3Array()
			for p: Vector3 in outside:
				if p.y >= feet + PROP_TOL and p.y < feet + tall \
						and Vector2(p.x - centre.x, p.z - centre.z).length() < outer + 40.0:
					close.append(p)
			if close.is_empty():
				continue
			# As MatchRender draws it: each clip's reach nudged off the walls for
			# its facing (idle any of 8 ways, walking along the 4 axes).
			for clip: String in _BODY_SPACE_CLIPS:
				var shape: Array = _clip_bands(clip)
				for turn: int in 8:
					if clip != "idle" and turn % 2 == 1:
						continue
					var facing: Basis = Basis(Vector3.UP, TAU * float(turn) / 8.0)
					var nudge_key: String = "%s|%s|%d" % [_xyz(centre), clip, turn]
					if not _nudges.has(nudge_key):
						_nudges[nudge_key] = ContactShadows.body_reach(_level.collision,
							Vector3(centre.x, feet, centre.z), 180.0, radius, _reach_of(clip), facing,
							_theme.figure_wall_clearance)
					var drawn: Vector3 = centre + (_nudges[nudge_key] as Vector3)
					var to_body: Basis = facing.inverse()
					for p: Vector3 in close:
						var band: int = int((p.y - feet) / 10.0)
						if band >= shape.size():
							continue
						var local: Vector3 = to_body * Vector3(p.x - drawn.x, 0.0, p.z - drawn.z)
						var flat: float = Vector2(local.x, local.z).length()
						var dir: Vector3 = local / flat if flat > 0.001 else Vector3.BACK
						# Sunk into a top it stands on counts only as deep as it is over the feet.
						var d: float = minf(ContactShadows.reach_toward(shape[band], dir) - flat, p.y - feet)
						# PT19-4 (REVIEW): a body standing ON a fitted piece's own top
						# walks over what that piece carries above it (a bed's pillows
						# and headboard, a table's cloth and bowl, a garden set's chair
						# backs), as it walks through loose decor (PT18-2): info.
						if blocking and _stands_on(centre, feet, placement.box, radius):
							if d > own_top:
								own_top = d
								own_top_at = p
								own_top_node = centre
							continue
						if d > worst:
							worst = d
							worst_at = p
							worst_node = centre
		if own_top > BODY_TOL:
			on_top += 1
			print("CLIP_INFO on-its-own-top %s %s by a body standing on it at %s (%.1f cm)" % [piece["name"],
				_xyz(own_top_at), _xyz(own_top_node), own_top])
		# A body against a prop: the skinned body's tolerance (DECISIONS PT18-2).
		if worst <= BODY_TOL:
			continue
		if is_loose:
			loose += 1
			print("CLIP_INFO walk-through %s %s by a body at %s (%.1f cm)" % [piece["name"], _xyz(worst_at),
				_xyz(worst_node), worst])
		else:
			_find(piece["name"], worst_at, piece["kind"], "body-standing-at%s" % _xyz(worst_node), worst)
	print(("props: %d pieces with parts in body space checked (%d loose decor a body walks through, by design;"
		+ " %d with what they carry over a body standing on them)") % [tested, loose, on_top])

## A furniture blocker holds `p` (within PROP_TOL, as a fitted piece's own box).
func _in_furniture(p: Vector3) -> bool:
	for box: AABB in _level.level.furniture:
		if box.grow(PROP_TOL).has_point(p):
			return true
	return false

## A body centred at `centre` with its feet at `feet` stands on `box`'s top: its
## feet at the top (within PROP_TOL) and its centre over the box.
static func _stands_on(centre: Vector3, feet: float, box: AABB, radius: float) -> bool:
	return absf(feet - box.end.y) <= PROP_TOL and centre.x >= box.position.x - radius \
		and centre.x <= box.end.x + radius and centre.z >= box.position.z - radius \
		and centre.z <= box.end.z + radius

const _BODY_SPACE_CLIPS: Array[String] = ["idle", "walk", "jog"]
var _clip_band_cache: Dictionary = {}
var _nudges: Dictionary = {}

## Per 10 cm band over the feet, the widest member's reach in `clip` as
## Vector3(side, front, back); a moving clip's side all round (its front and back
## are its travel).
func _clip_bands(clip: String) -> Array:
	if _clip_band_cache.has(clip):
		return _clip_band_cache[clip]
	var out: Array = []
	out.resize(19)
	out.fill(Vector3.ZERO)
	var profile: Dictionary = _profile()
	for id: StringName in profile:
		if not profile[id].has(clip):
			continue
		var row: Dictionary = profile[id][clip]
		for band: int in out.size():
			var side: float = row["across"][band]
			var r: Vector3 = Vector3(side, side, side) if MOVING.has(clip) \
				else Vector3(side, row["front"][band], row["back"][band])
			out[band] = (out[band] as Vector3).max(r)
	_clip_band_cache[clip] = out
	return out

## Per 10 cm band over the feet: the furthest any member reaches from its centre
## line standing still (idle, all round) or walking (walk / jog, across).
func _standing_bands() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(19)
	out.fill(0.0)
	var profile: Dictionary = _profile()
	for id: StringName in profile:
		for clip: String in ["idle", "walk", "jog"]:
			if not profile[id].has(clip):
				continue
			var row: Dictionary = profile[id][clip]
			var use: PackedFloat32Array = row["round"] if clip == "idle" else row["across"]
			for band: int in mini(out.size(), use.size()):
				out[band] = maxf(out[band], use[band])
	return out

## Every member's reach, measured once: member id -> clip -> {"round": per band
## all round, "across": per band |x|, "front": per band +z, "top": highest point,
## "worst": per band the time of the widest sample}. The figure is posed in the
## clip at 10 samples and skinned on the CPU; the body's origin is its feet.
var _profiles: Dictionary = {}

func _profile() -> Dictionary:
	if not _profiles.is_empty():
		return _profiles
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	for member: FamilyMember in _theme.family:
		var art: Node3D = _theme.member_scene(member).instantiate() as Node3D
		_theme.shape_figure(art, member)
		holder.add_child(art)
		var player: AnimationPlayer = FigureAnimation.attach(art)
		var bones: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var clips: Dictionary = {}
		if player != null:
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for clip: String in _audited_clips(player):
				if not player.has_animation(clip):
					continue
				var length: float = player.get_animation(clip).length
				var round: PackedFloat32Array = PackedFloat32Array()
				var across: PackedFloat32Array = PackedFloat32Array()
				var front: PackedFloat32Array = PackedFloat32Array()
				var back: PackedFloat32Array = PackedFloat32Array()
				for arr: PackedFloat32Array in [round, across, front, back]:
					arr.resize(22)
					arr.fill(0.0)
				var top: float = 0.0
				var when: String = ""
				player.play(clip)
				for s: int in 10:
					var t: float = length * float(s) / 10.0
					player.seek(t, true)
					for p: Vector3 in _skinned(art, bones, holder.global_transform.affine_inverse()):
						var band: int = clampi(int(p.y / 10.0), 0, 21)
						round[band] = maxf(round[band], Vector2(p.x, p.z).length())
						across[band] = maxf(across[band], absf(p.x))
						front[band] = maxf(front[band], p.z)
						back[band] = maxf(back[band], -p.z)
						if p.y > top:
							top = p.y
							when = "%s@%.2f" % [clip, t]
				clips[clip] = {"round": round, "across": across, "front": front, "back": back, "top": top,
					"when": when}
		_profiles[member.id] = clips
		art.free()
	holder.free()
	return _profiles

# ---- doors: the ground floor's drawn finish across every doorway ----

## The thin green strings (PT18-2): the lawn (ExteriorBuilder, +0.3 over the
## ground) shows wherever the ground floor's drawn finish (+1.2) has a gap. In
## every ground-floor opening and 60 either side of it, sampled 0.2 across each
## way, a point with no floor face over it (and no wall standing on it) is a gap.
func _check_doors() -> void:
	var skip: int = _blockers.find(_ground)
	var shells: Array[MeshInstance3D] = ShellBuilder.build(_level, _theme, skip)
	var floor_y: float = _ground.end.y + ShellBuilder.GROUND_LIFT
	var faces: PackedVector3Array = PackedVector3Array()
	var everything: PackedVector3Array = PackedVector3Array()
	for shell: MeshInstance3D in shells:
		var tris: PackedVector3Array = PackedVector3Array()
		_tris(shell, Transform3D.IDENTITY, tris)
		everything.append_array(tris)
		_collect_flat(shell)
		for t: int in range(0, tris.size(), 3):
			var n: Vector3 = (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t])
			if n.length() <= 0.0 or absf(n.normalized().y) < 0.9:
				continue
			var y: float = (tris[t].y + tris[t + 1].y + tris[t + 2].y) / 3.0
			if absf(y - floor_y) < 0.6:
				faces.append(tris[t])
				faces.append(tris[t + 1])
				faces.append(tris[t + 2])
		shell.free()
	var buckets: Dictionary = {}
	for t: int in range(0, faces.size(), 3):
		var lo: Vector3 = faces[t].min(faces[t + 1]).min(faces[t + 2])
		var hi: Vector3 = faces[t].max(faces[t + 1]).max(faces[t + 2])
		for i: int in range(floori(lo.x / 20.0), floori(hi.x / 20.0) + 1):
			for k: int in range(floori(lo.z / 20.0), floori(hi.z / 20.0) + 1):
				var key: Vector2i = Vector2i(i, k)
				if not buckets.has(key):
					buckets[key] = []
				(buckets[key] as Array).append(t)
	var houses: Array[Rect2] = []
	for zone: ZoneDef in _level.zones:
		if zone.outdoor or zone.owner_team == &"":
			continue
		var flat: Rect2 = Rect2(zone.bounds.position.x, zone.bounds.position.z, zone.bounds.size.x,
			zone.bounds.size.z).grow(30.0)
		var merged: bool = false
		for h: int in houses.size():
			if houses[h].grow(1.0).intersects(flat):
				houses[h] = houses[h].merge(flat)
				merged = true
		if not merged:
			houses.append(flat)
	var doors: int = 0
	var samples: int = 0
	for box: AABB in _walls:
		if box.size.y > 300.0 or minf(box.size.x, box.size.z) > 31.0:
			continue
		var under: Vector3 = box.get_center()
		under.y = box.position.y - 1.0
		if _solid(under):
			continue
		var floor_top: float = -INF
		for other: AABB in _blockers:
			if other.end.y <= box.position.y and other.position.x < under.x and other.end.x > under.x \
					and other.position.z < under.z and other.end.z > under.z:
				floor_top = maxf(floor_top, other.end.y)
		if absf(floor_top - _ground.end.y) > 0.5 or box.position.y - floor_top < 100.0:
			continue
		doors += 1
		var thin: int = 0 if box.size.x < box.size.z else 2
		var along: int = 2 if thin == 0 else 0
		var region: AABB = box
		region.position[thin] -= 60.0
		region.size[thin] += 120.0
		var gaps: Array[Vector3] = []
		for pass_axis: int in [thin, along]:
			var other_axis: int = along if pass_axis == thin else thin
			var a: float = region.position[pass_axis]
			while a <= region.end[pass_axis]:
				var b: float = region.position[other_axis] + 2.5
				while b <= region.end[other_axis]:
					var p: Vector3 = Vector3.ZERO
					p[pass_axis] = a
					p[other_axis] = b
					p.y = _ground.end.y + 0.5
					b += 5.0
					samples += 1
					if _solid(p) or not _in_any(houses, p):
						continue
					if not _covered(faces, buckets, p):
						gaps.append(p)
				a += 0.2
		if not gaps.is_empty():
			var lo: Vector3 = gaps[0]
			var hi: Vector3 = gaps[0]
			for g: Vector3 in gaps:
				lo = lo.min(g)
				hi = hi.max(g)
			_find("doorway%s" % _xyz(box.get_center()), lo, "floor-gap-%d-points" % gaps.size(),
				"lawn(to %s)" % _xyz(hi), maxf(hi.x - lo.x, hi.z - lo.z))
	print("doors: %d ground-floor openings, %d samples, %d floor faces" % [doors, samples, faces.size() / 3])
	_wall_slits(everything)
	_fighting()

## Two drawn faces in one plane, facing the same way, overlapping: the depth
## buffer cannot order them and they flicker in thin stripes (z-fighting). Every
## axis-aligned triangle of the shell, by plane (to 0.05 cm); overlap sampled on
## a 6 x 6 grid over the two triangles' common box, over 2 cm^2.
var _planes: Dictionary = {}
var _surface_names: Array[String] = []

func _collect_flat(shell: MeshInstance3D) -> void:
	var mesh: Mesh = shell.mesh
	for s: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(s)
		var label: String = "surface%d" % s
		var standard: StandardMaterial3D = material as StandardMaterial3D
		if standard != null:
			label = "%s#%s" % [standard.resource_name if standard.resource_name != "" else "mat",
				standard.albedo_color.to_html(false)]
		var id: int = _surface_names.size()
		_surface_names.append("%s/%s" % [shell.name, label])
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			index = arrays[Mesh.ARRAY_INDEX]
		var count: int = index.size() if index.size() > 0 else verts.size()
		for t: int in range(0, count, 3):
			var a: Vector3 = shell.transform * verts[index[t] if index.size() > 0 else t]
			var b: Vector3 = shell.transform * verts[index[t + 1] if index.size() > 0 else t + 1]
			var c: Vector3 = shell.transform * verts[index[t + 2] if index.size() > 0 else t + 2]
			var n: Vector3 = (b - a).cross(c - a)
			if n.length() < 0.01:
				continue
			n = n.normalized()
			var axis: int = -1
			for k: int in 3:
				if absf(n[k]) > 0.999:
					axis = k
			if axis < 0:
				continue
			var u: int = (axis + 1) % 3
			var w: int = (axis + 2) % 3
			var key: String = "%d|%d|%d" % [axis, int(signf(n[axis])), roundi(a[axis] * 20.0)]
			if not _planes.has(key):
				_planes[key] = []
			(_planes[key] as Array).append([Vector2(a[u], a[w]), Vector2(b[u], b[w]), Vector2(c[u], c[w]), id, a[axis]])

func _fighting() -> void:
	var found: Dictionary = {}
	var compared: int = 0
	for key: String in _planes:
		var list: Array = _planes[key]
		var axis: int = int(key.get_slice("|", 0))
		for i: int in list.size():
			var ta: Array = list[i]
			var ba: Rect2 = Rect2(ta[0], Vector2.ZERO).expand(ta[1]).expand(ta[2])
			for k: int in range(i + 1, list.size()):
				var tb: Array = list[k]
				var bb: Rect2 = Rect2(tb[0], Vector2.ZERO).expand(tb[1]).expand(tb[2])
				var common: Rect2 = ba.intersection(bb)
				if common.size.x <= 0.2 or common.size.y <= 0.2:
					continue
				var shared: int = 0
				for p: Vector2 in [ta[0], ta[1], ta[2]]:
					for q: Vector2 in [tb[0], tb[1], tb[2]]:
						if p.distance_to(q) < 0.01:
							shared += 1
				# One material over itself draws the same colour: no visible flicker.
				if ta[3] == tb[3] or _surface_names[ta[3]].get_slice("/", 1) == _surface_names[tb[3]].get_slice("/", 1):
					continue
				compared += 1
				var inside: int = 0
				for gx: int in 6:
					for gy: int in 6:
						var p: Vector2 = common.position + common.size * Vector2((float(gx) + 0.5) / 6.0,
							(float(gy) + 0.5) / 6.0)
						if _in_tri(p, ta) and _in_tri(p, tb):
							inside += 1
				var area: float = common.get_area() * float(inside) / 36.0
				if area <= 2.0:
					continue
				var u: int = (axis + 1) % 3
				var w: int = (axis + 2) % 3
				var at: Vector3 = Vector3.ZERO
				at[axis] = ta[4]
				at[u] = common.get_center().x
				at[w] = common.get_center().y
				var label: String = "%s vs %s" % [_surface_names[ta[3]], _surface_names[tb[3]]]
				var spot: String = "%s|%s" % [label, _xyz((at / 50.0).round() * 50.0)]
				if not found.has(spot) or (found[spot] as Array)[1] < area:
					found[spot] = [at, area, label]
	for spot: String in found:
		var row: Array = found[spot]
		_find("shell", row[0], "coplanar-face", "%s (%.0f cm2)" % [row[2], row[1]], 0.0)
	print("doors: %d coplanar triangle pairs compared in %d planes" % [compared, _planes.size()])

static func _in_tri(p: Vector2, t: Array) -> bool:
	var a: Vector2 = t[0]
	var b: Vector2 = t[1]
	var c: Vector2 = t[2]
	var d1: float = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2: float = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3: float = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0.0 or d2 < 0.0 or d3 < 0.0) and (d1 > 0.0 or d2 > 0.0 or d3 > 0.0))

## See-through slits round every opening, every floor: looking straight through
## the wall (along its thin axis) beside and over the opening, a line of sight
## that meets no drawn face between the wall's two sides (casings included) is a
## slit, where the wall is solid (a face missing) or where two wall pieces leave
## a gap of air under 4 cm. Sampled 0.2 across the slit's way, 5 along it, both
## ways (vertical and horizontal slits).
func _wall_slits(tris: PackedVector3Array) -> void:
	var openings: int = 0
	var samples: int = 0
	for box: AABB in _walls:
		if box.size.y > 300.0 or minf(box.size.x, box.size.z) > 31.0:
			continue
		var under: Vector3 = box.get_center()
		under.y = box.position.y - 1.0
		if _solid(under):
			continue
		var floor_top: float = -INF
		for other: AABB in _blockers:
			if other.end.y <= box.position.y and other.position.x < under.x and other.end.x > under.x \
					and other.position.z < under.z and other.end.z > under.z:
				floor_top = maxf(floor_top, other.end.y)
		if floor_top == -INF or box.position.y - floor_top < 100.0:
			continue
		openings += 1
		var thin: int = 0 if box.size.x < box.size.z else 2
		var along: int = 2 if thin == 0 else 0
		var lo: float = box.position[thin] - (ShellBuilder.GROUND_LIFT + 2.5)
		var hi: float = box.end[thin] + 2.5
		var region: Rect2 = Rect2(box.position[along] - 60.0, floor_top + 2.0, box.size[along] + 120.0,
			box.end.y - floor_top - 4.0)
		# The faces that look along `thin` inside the wall's span, as (along, y) triangles.
		var flat: PackedVector2Array = PackedVector2Array()
		for t: int in range(0, tris.size(), 3):
			var n: Vector3 = (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t])
			if n.length() <= 0.0 or absf(n.normalized()[thin]) < 0.9:
				continue
			var c: float = tris[t][thin]
			if c < lo or c > hi:
				continue
			var tri: PackedVector2Array = PackedVector2Array([Vector2(tris[t][along], tris[t].y),
				Vector2(tris[t + 1][along], tris[t + 1].y), Vector2(tris[t + 2][along], tris[t + 2].y)])
			var bound: Rect2 = Rect2(tri[0], Vector2.ZERO).expand(tri[1]).expand(tri[2])
			if bound.intersects(region, true):
				flat.append_array(tri)
		var near: Array[AABB] = []
		var reach: AABB = box.grow(70.0)
		reach = reach.merge(AABB(Vector3(reach.position.x, floor_top - 5.0, reach.position.z), Vector3.ZERO))
		for other: AABB in _blockers:
			if other != _ground and other.intersects(reach):
				near.append(other)
		var gaps: Array[Vector3] = []
		var mid: float = (box.position[thin] + box.end[thin]) * 0.5
		for fine_along: bool in [true, false]:
			var a: float = region.position.x
			while a <= region.end.x:
				var y: float = region.position.y
				while y <= region.end.y:
					var here: Vector2 = Vector2(a, y)
					if fine_along:
						y += 10.0
					else:
						y += 0.2
					samples += 1
					# The opening's own air.
					if a > box.position[along] + 0.5 and a < box.end[along] - 0.5 and here.y < box.position.y - 0.5:
						continue
					var p: Vector3 = Vector3.ZERO
					p[thin] = mid
					p[along] = here.x
					p.y = here.y
					var solid: bool = _solid_in(near, p)
					if not solid:
						var step: Vector3 = Vector3.ZERO
						if fine_along:
							step[along] = 2.0
						else:
							step.y = 2.0
						if not (_solid_in(near, p + step) and _solid_in(near, p - step)):
							continue
					if not _flat_covered(flat, here):
						gaps.append(p)
				a += 0.2 if fine_along else 10.0
		if not gaps.is_empty():
			var g0: Vector3 = gaps[0]
			var g1: Vector3 = gaps[0]
			for g: Vector3 in gaps:
				g0 = g0.min(g)
				g1 = g1.max(g)
			_find("opening%s" % _xyz(box.get_center()), g0, "see-through-%d-points" % gaps.size(),
				"wall-slit(to %s)" % _xyz(g1), maxf(maxf(g1.x - g0.x, g1.z - g0.z), g1.y - g0.y))
	print("doors: %d openings on every floor, %d wall samples for slits" % [openings, samples])

static func _solid_in(boxes: Array[AABB], p: Vector3) -> bool:
	for box: AABB in boxes:
		if box.has_point(p):
			return true
	return false

static func _flat_covered(flat: PackedVector2Array, p: Vector2) -> bool:
	for t: int in range(0, flat.size(), 3):
		var a: Vector2 = flat[t]
		var b: Vector2 = flat[t + 1]
		var c: Vector2 = flat[t + 2]
		var d1: float = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
		var d2: float = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
		var d3: float = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
		if not ((d1 < 0.0 or d2 < 0.0 or d3 < 0.0) and (d1 > 0.0 or d2 > 0.0 or d3 > 0.0)):
			return true
	return false

func _solid(p: Vector3) -> bool:
	for box: AABB in _blockers:
		if box.has_point(p) and box != _ground:
			return true
	return false

static func _in_any(rects: Array[Rect2], p: Vector3) -> bool:
	for r: Rect2 in rects:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false

static func _covered(faces: PackedVector3Array, buckets: Dictionary, p: Vector3) -> bool:
	for t: int in buckets.get(Vector2i(floori(p.x / 20.0), floori(p.z / 20.0)), []):
		var a: Vector3 = faces[t]
		var b: Vector3 = faces[t + 1]
		var c: Vector3 = faces[t + 2]
		var d1: float = (p.x - b.x) * (a.z - b.z) - (a.x - b.x) * (p.z - b.z)
		var d2: float = (p.x - c.x) * (b.z - c.z) - (b.x - c.x) * (p.z - c.z)
		var d3: float = (p.x - a.x) * (c.z - a.z) - (c.x - a.x) * (p.z - a.z)
		var neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
		var pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
		if not (neg and pos):
			return true
	return false

# ---- gaps: a shut door against its frame and wall (PT22-6) ----

const DOORS_SCRIPT: GDScript = preload("res://game/art/door_swinger.gd")
## No gap wider than this between a shut leaf, its frame and the wall.
const GAP_TOL: float = 0.5
## A sample line runs this far either side of the edge it crosses, this finely.
const GAP_REACH: float = 12.0
const GAP_STEP: float = 0.1
## Rays run along the wall's thin axis from this far in front of either face.
const GAP_FRONT: float = 60.0

## Every doorway, shut, measured with rays square to the wall, from both sides,
## through what is DRAWN (the shell's walls and casings, the leaves, the sliding
## frames):
## - `through`: a straight sight line past a shut leaf at a jamb, the head or
##   the meeting edge (light from the next room);
## - `slot`: where a leaf (or a sliding frame) is the nearest thing seen, the air
##   behind it before the frame or wall (a dark slot, seen at an angle);
## - `casing`: wall showing between the opening's edge and its casing;
## - `swing`: how deep a leaf goes into a wall, a casing or a stop on its way
##   open (every allowed side, 20 steps).
## One `GAP <door> <where> <cm>` line per measure over 0.05 cm; a measure over
## GAP_TOL is a finding. The floor gap under a leaf is not part of the rule.
func _check_gaps() -> void:
	var skip: int = _blockers.find(_ground)
	var shell: PackedVector3Array = PackedVector3Array()
	for view: MeshInstance3D in ShellBuilder.build(_level, _theme, skip):
		_tris(view, Transform3D.IDENTITY, shell)
		view.free()
	var swinger: Node3D = DOORS_SCRIPT.build(_level, _theme)
	# The stops behind the inside leaves are frame, like the casings.
	for half: int in 2:
		var stop_view: MeshInstance3D = swinger.get_node_or_null("stops_%d" % half) as MeshInstance3D
		if stop_view != null:
			_tris(stop_view, Transform3D.IDENTITY, shell)
	var cells: Dictionary = {}
	for t: int in range(0, shell.size(), 3):
		var lo: Vector3 = shell[t].min(shell[t + 1]).min(shell[t + 2])
		var hi: Vector3 = shell[t].max(shell[t + 1]).max(shell[t + 2])
		for i: int in range(floori(lo.x / 200.0), floori(hi.x / 200.0) + 1):
			for k: int in range(floori(lo.z / 200.0), floori(hi.z / 200.0) + 1):
				var key: Vector2i = Vector2i(i, k)
				if not cells.has(key):
					cells[key] = PackedInt32Array()
				var list: PackedInt32Array = cells[key]
				list.append(t)
				cells[key] = list
	var doors: Array = swinger.get(&"_doors")
	var stops: Array[AABB] = []
	stops.assign(swinger.get(&"_stop_boxes") if swinger.get(&"_stop_boxes") != null else [])
	var defs: LevelDef = _level.level
	var measured: int = 0
	for i: int in defs.doorways.size():
		var box: AABB = defs.doorways[i]
		var kind: StringName = defs.doorway_kinds[i] if i < defs.doorway_kinds.size() else &"interior"
		var thin: int = 0 if box.size.x < box.size.z else 2
		var along: int = 2 - thin
		var lintel: AABB = AABB()
		for wall: AABB in _walls:
			if absf(wall.position.y - box.end.y) < 0.5 and wall.position[along] <= box.get_center()[along] \
					and wall.end[along] >= box.get_center()[along] and wall.position[thin] <= box.get_center()[thin] \
					and wall.end[thin] >= box.get_center()[thin]:
				lintel = wall
				break
		var label: String = "%s%s" % [kind, _xyz(box.get_center())]
		if lintel.size == Vector3.ZERO:
			print("GAP %s no-lintel" % label)
			continue
		measured += 1
		var g: Dictionary = {"thin": thin, "along": along, "lo_t": lintel.position[thin] - GAP_FRONT,
			"hi_t": lintel.end[thin] + GAP_FRONT, "label": label}
		var o0: float = lintel.position[along]
		var o1: float = lintel.end[along]
		var head: float = lintel.position.y
		var floor_y: float = box.position.y
		_gap_note(label, "box-vs-opening", maxf(maxf(absf(box.position[along] - o0), absf(box.end[along] - o1)),
			absf(box.end.y - head)))
		# Candidates: shell triangles near the doorway (object 0), then the door's own.
		var region: AABB = lintel
		region.position[along] -= 40.0
		region.size[along] += 80.0
		region.position.y = floor_y - 5.0
		region.size.y = head - floor_y + 45.0
		region.position[thin] -= GAP_FRONT
		region.size[thin] += GAP_FRONT * 2.0
		var tris: PackedVector3Array = PackedVector3Array()
		var objects: PackedInt32Array = PackedInt32Array()
		var seen: Dictionary = {}
		for ci: int in range(floori(region.position.x / 200.0), floori(region.end.x / 200.0) + 1):
			for ck: int in range(floori(region.position.z / 200.0), floori(region.end.z / 200.0) + 1):
				for t: int in cells.get(Vector2i(ci, ck), PackedInt32Array()):
					if seen.has(t):
						continue
					seen[t] = true
					var tb: AABB = _box_of(PackedVector3Array([shell[t], shell[t + 1], shell[t + 2]]))
					if tb.grow(0.01).intersects(region):
						tris.append_array([shell[t], shell[t + 1], shell[t + 2]])
						objects.append(0)
		var door: Object = null
		for d: Object in doors:
			if (d.get(&"box") as AABB).is_equal_approx(box):
				door = d
		var slider: MeshInstance3D = swinger.get_node_or_null("slider_%d" % i) as MeshInstance3D
		if door != null:
			var n: int = 1
			for leaf: Object in door.get(&"leaves"):
				var own: PackedVector3Array = PackedVector3Array()
				_tris(leaf.get(&"pivot") as Node3D, Transform3D.IDENTITY, own)
				tris.append_array(own)
				for t: int in own.size() / 3:
					objects.append(n)
				n += 1
		elif slider != null:
			var own: PackedVector3Array = _solid_tris(slider)
			tris.append_array(own)
			for t: int in own.size() / 3:
				objects.append(1)
		g["tris"] = tris
		g["objects"] = objects
		var mid_y: float = (floor_y + head) * 0.5
		var mid: float = (o0 + o1) * 0.5
		# Wall showing between the opening's edge and its casing, both faces.
		for s: int in [-1, 1]:
			var face: float = lintel.end[thin] if s > 0 else lintel.position[thin]
			var bands: Array = [[o0, -1.0, along, mid_y], [o1, 1.0, along, mid_y], [head, 1.0, 1, mid]]
			for band: Array in bands:
				var width: float = 0.0
				var step: float = 0.05
				while step < GAP_REACH:
					var at: float = float(band[0]) + float(band[1]) * step
					var hits: Array = _gap_hits(g, at if int(band[2]) == along else float(band[3]),
						at if int(band[2]) == 1 else float(band[3]), true)
					var depth: float = -1.0
					if not hits.is_empty():
						var first: float = float(hits[hits.size() - 1][0]) if s > 0 else float(hits[0][0])
						depth = (first - face) * float(s)
					if depth >= _theme.casing_depth - 0.05:
						break
					width = step
					step += GAP_STEP
				_gap_note(label, "casing%s-%s" % ["+" if s > 0 else "-",
					["jamb_lo", "jamb_hi", "head"][bands.find(band)]], width)
		if door == null and slider == null:
			continue
		var edges: Array = []
		if door != null:
			var q0: float = o0 + (o1 - o0) * 0.25
			var q1: float = o1 - (o1 - o0) * 0.25
			edges = [["jamb_lo", along, o0, [floor_y + 40.0, mid_y, head - 40.0]],
				["jamb_hi", along, o1, [floor_y + 40.0, mid_y, head - 40.0]],
				["meet", along, mid, [floor_y + 40.0, mid_y, head - 40.0]],
				["head", 1, head, [q0, q1]]]
		else:
			# A sliding frame's track and jambs are hollow, open-backed profiles (a
			# ray square to the wall meets only their faces), so what is measured is
			# how far the back edges of each piece stand off the wall face.
			var frame: AABB = slider.get_aabb()
			var track: float = box.end.y + float(DOORS_SCRIPT.get_script_constant_map()["TRACK_LIFT"])
			var face: float = defs.doorway_rest_face(i)
			var wall_face: float = lintel.end[thin] if face > 0.0 else lintel.position[thin]
			var backs: Array[float] = [INF, INF, INF]
			for t: int in range(0, tris.size(), 3):
				if objects[t / 3] != 1:
					continue
				var c: Vector3 = (tris[t] + tris[t + 1] + tris[t + 2]) / 3.0
				var piece: int = 0 if c.y > track - 0.5 else (1 if c[along] < frame.position[along] + 1.5 \
					else (2 if c[along] > frame.end[along] - 1.5 else -1))
				if piece < 0:
					continue
				for k: int in 3:
					backs[piece] = minf(backs[piece], (tris[t + k][thin] - wall_face) * face)
			for piece: int in 3:
				_gap_note(label, "frame-%s-off-wall" % ["track", "jamb_lo", "jamb_hi"][piece],
					maxf(backs[piece], 0.0) if backs[piece] != INF else 99.0)
			continue
		for edge: Array in edges:
			var reach: float = float(edge[4]) if edge.size() > 4 else GAP_REACH
			var through: float = 0.0
			var through_at: Vector2 = Vector2.ZERO
			var slots: Array[float] = [0.0, 0.0]
			var slot_at: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
			var in_wall: int = 0
			for fixed: float in edge[3]:
				var run: float = 0.0
				var v: float = float(edge[2]) - reach
				while v <= float(edge[2]) + reach:
					var a: float = v if int(edge[1]) == along else fixed
					var h: float = v if int(edge[1]) == 1 else fixed
					v += GAP_STEP
					var hits: Array = _gap_hits(g, a, h, false)
					if hits.is_empty():
						run += GAP_STEP
						if run > through:
							through = run
							through_at = Vector2(a, h)
						continue
					run = 0.0
					for side: int in 2:
						var slot: float = _gap_slot(hits, side == 1)
						if slot > 0.0 and slider != null:
							# A frame end inside a wall (a corner it runs into) is not a
							# gap: it is PT22-7's overlap check.
							var first: Array = hits[hits.size() - 1] if side == 1 else hits[0]
							var p: Vector3 = Vector3.ZERO
							p[along] = a
							p.y = h
							p[thin] = float(first[0])
							if _solid(p):
								in_wall += 1
								continue
						if slot > slots[side]:
							slots[side] = slot
							slot_at[side] = Vector2(a, h)
			if door != null:
				_gap_note(label, "%s-through" % edge[0], through, through_at)
			if in_wall > 0:
				print("GAP_INFO %s %s: %d samples of the frame inside a wall" % [label, edge[0], in_wall])
			if OS.get_cmdline_user_args().has("--gap-debug") and kind == &"front" and edge[0] == "meet":
				for off: float in [-4.0, -3.0, -2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0, 3.0, 4.0]:
					print("  meet %+.1f: %s" % [off, _gap_hits(g, mid + off, mid_y, false)])
			if OS.get_cmdline_user_args().has("--gap-debug") and maxf(slots[0], slots[1]) > GAP_TOL:
				var at: Vector2 = slot_at[0] if slots[0] >= slots[1] else slot_at[1]
				print("  hits at %s: %s" % [at, _gap_hits(g, at.x, at.y, false)])
			for side: int in 2:
				_gap_note(label, "%s-slot%s" % [edge[0], "+" if side == 1 else "-"], slots[side],
					slot_at[side])
		if door != null:
			_gap_swing(label, door, stops, lintel, thin, along)
	print("gaps: %d doorways measured, %d stops" % [measured, stops.size()])
	swinger.free()

## PT22-7: every sliding panel where it is parked (DoorSwinger._panel_boxes),
## shrunk by PROP_TOL, must be in no blocker (a wall it runs into, a stair step,
## furniture) and no standing or hung prop, over no other opening of its wall
## (with its casing), and over floor all the way (not a stairwell's well).
## `--plant-panels` also checks three planted panels (on a stair, in the air, over
## another opening) and prints how many it saw, without counting them.
func _check_panels() -> void:
	var swinger: Node3D = DOORS_SCRIPT.build(_level, _theme)
	var boxes: Array[AABB] = []
	boxes.assign(swinger.get(&"_panel_boxes"))
	var owners: Array[int] = []
	owners.assign(swinger.get(&"_panel_owner"))
	swinger.free()
	var defs: LevelDef = _level.level
	for n: int in boxes.size():
		_panel_clashes(boxes[n], owners[n], true)
	print("panels: %d sliding panels parked, at %d doorways" % [boxes.size(), _unique(owners)])
	if OS.get_cmdline_user_args().has("--plant-panels"):
		var seen: int = 0
		# On stair B's steps (house A, ground), over stair B's well beside
		# Landing B's door (U5: where its panels were parked before PT22-7), and
		# over the kitchen wall's window (G2) as if the side door (G4) put it there.
		var g2: AABB = AABB()
		var g4: int = -1
		var u5: int = 0
		for i: int in defs.doorways.size():
			if defs.doorway_kinds[i] == &"outer" and defs.doorways[i].position.x < 2500.0 \
					and defs.doorways[i].position.y > 400.0:
				u5 = i
			if defs.doorway_kinds[i] == &"window" and defs.doorways[i].position.x > 2000.0 \
					and defs.doorways[i].position.x < 2500.0 and defs.doorways[i].position.y < 400.0:
				g2 = defs.doorways[i]
			if defs.doorway_kinds[i] == &"outer" and defs.doorways[i].position.x > 2000.0 \
					and defs.doorways[i].position.x < 2500.0:
				g4 = i
		var over_window: AABB = g2
		over_window.position.x -= 14.0
		over_window.size.x = 4.0
		for plant: Array in [[AABB(Vector3(400.0, 301.0, 1800.0), Vector3(120.0, 200.0, 4.0)), 0],
				[AABB(Vector3(636.0, 661.0, 2390.0), Vector3(120.0, 200.0, 4.0)), u5],
				[over_window, g4]]:
			if _panel_clashes(plant[0], plant[1], false) > 0:
				seen += 1
		print("PANELS_PLANT seen=%d of 3" % seen)

## The clashes of one parked panel `box` (of doorway `owner`), printed; counted
## as findings when `count`. Returns how many.
func _panel_clashes(box: AABB, owner: int, count: bool) -> int:
	var defs: LevelDef = _level.level
	var label: String = "%s%s" % [defs.doorway_kinds[owner], _xyz(defs.doorways[owner].get_center())]
	var inner: AABB = box.grow(-PROP_TOL)
	var hits: PackedStringArray = PackedStringArray()
	for blocker: AABB in _blockers:
		if blocker.intersects(inner):
			var part: AABB = blocker.intersection(inner)
			hits.append("blocker %s (%.1f cm)" % [blocker, minf(part.size.x, part.size.z)])
	for placement: PropPlacement in defs.props:
		if FLAT.has(_kind(placement.model)):
			continue
		var pbox: AABB = placement.box
		if pbox.size.x <= 0.0 and pbox.size.z <= 0.0:
			pbox = AABB(pbox.position - Vector3(LevelDef.DOORWAY_POINT_REACH, 0.0, LevelDef.DOORWAY_POINT_REACH),
				Vector3(LevelDef.DOORWAY_POINT_REACH * 2.0, maxf(pbox.size.y, 1.0), LevelDef.DOORWAY_POINT_REACH * 2.0))
		if pbox.intersects(inner):
			hits.append("prop %s %s" % [placement.model, placement.box])
	var own: AABB = defs.doorways[owner]
	var thin: int = 0 if own.size.x < own.size.z else 2
	var along: int = 2 - thin
	for k: int in defs.doorways.size():
		var other: AABB = defs.doorways[k]
		if k == owner or (0 if other.size.x < other.size.z else 2) != thin \
				or absf(other.get_center()[thin] - own.get_center()[thin]) > own.size[thin]:
			continue
		var reach: float = _theme.casing_width
		if other.position[along] - reach < inner.end[along] and other.end[along] + reach > inner.position[along] \
				and other.position.y - reach < inner.end.y and other.end.y + reach > inner.position.y:
			hits.append("opening %s %s" % [defs.doorway_kinds[k], _xyz(other.get_center())])
	# Floor all the way under it, at its owner's floor.
	var floor_y: float = own.position.y
	var bare: int = 0
	var nx: int = maxi(1, ceili(box.size.x / 10.0))
	var nz: int = maxi(1, ceili(box.size.z / 10.0))
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			var p: Vector3 = Vector3(lerpf(box.position.x + 0.5, box.end.x - 0.5, float(ix) / nx), floor_y - 1.0,
				lerpf(box.position.z + 0.5, box.end.z - 0.5, float(iz) / nz))
			var under: bool = false
			for blocker: AABB in _blockers:
				if blocker.has_point(p) and absf(blocker.end.y - floor_y) < 1.5:
					under = true
					break
			if not under:
				bare += 1
	if bare > 0:
		hits.append("no floor under %d of %d points (a stairwell?)" % [bare, (nx + 1) * (nz + 1)])
	for hit: String in hits:
		if count:
			_find(label, box.get_center(), "parked panel %s" % box, hit, 0.0)
		else:
			print("  plant %s %s: %s" % [label, box, hit])
	return hits.size()

static func _unique(values: Array[int]) -> int:
	var seen: Dictionary = {}
	for v: int in values:
		seen[v] = true
	return seen.size()

## Rays square to the wall at (`a` along, `h` high): [thin coordinate, object]
## for every candidate triangle hit, sorted along thin.
func _gap_hits(g: Dictionary, a: float, h: float, shell_only: bool) -> Array:
	var thin: int = g["thin"]
	var along: int = g["along"]
	var tris: PackedVector3Array = g["tris"]
	var objects: PackedInt32Array = g["objects"]
	var from: Vector3 = Vector3.ZERO
	from[along] = a
	from.y = h
	from[thin] = g["lo_t"]
	var to: Vector3 = from
	to[thin] = g["hi_t"]
	var hits: Array = []
	for t: int in objects.size():
		if shell_only and objects[t] != 0:
			break
		var p: Vector3 = tris[t * 3]
		var q: Vector3 = tris[t * 3 + 1]
		var r: Vector3 = tris[t * 3 + 2]
		if a < minf(p[along], minf(q[along], r[along])) or a > maxf(p[along], maxf(q[along], r[along])) \
				or h < minf(p.y, minf(q.y, r.y)) or h > maxf(p.y, maxf(q.y, r.y)):
			continue
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, p, q, r)
		if hit != null:
			hits.append([(hit as Vector3)[thin], objects[t]])
	hits.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	return hits

## Seen from the low (or `high`) side: when the nearest thing is a leaf or a
## frame (object > 0), the air between the end of its span along the ray and the
## start of the next thing's span (0 when they overlap, or nothing follows).
static func _gap_slot(hits: Array, high: bool) -> float:
	var spans: Dictionary = {}
	for hit: Array in hits:
		var d: float = -float(hit[0]) if high else float(hit[0])
		var obj: int = hit[1]
		if not spans.has(obj):
			spans[obj] = Vector2(d, d)
		else:
			var s: Vector2 = spans[obj]
			spans[obj] = Vector2(minf(s.x, d), maxf(s.y, d))
	var first: int = -1
	for obj: int in spans:
		if first < 0 or (spans[obj] as Vector2).x < (spans[first] as Vector2).x:
			first = obj
	if first <= 0:
		return 0.0
	var end: float = (spans[first] as Vector2).y
	var next: float = INF
	for obj: int in spans:
		if obj != first and (spans[obj] as Vector2).x > (spans[first] as Vector2).x:
			next = minf(next, (spans[obj] as Vector2).x)
	if next == INF:
		return 0.0
	return maxf(next - end, 0.0)

## A sliding frame's triangles in world space, its glass left out.
static func _solid_tris(view: MeshInstance3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var place: Transform3D = view.transform
	for s: int in view.mesh.get_surface_count():
		var material: Material = view.mesh.surface_get_material(s)
		if material != null and material.resource_name == "slide_glass":
			continue
		var arrays: Array = view.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array(range(verts.size()))
		for k: int in index:
			out.append(place * verts[k])
	return out

## How deep each leaf of `door` goes into a wall, the casing or a stop on its way
## open, every allowed side, 20 steps; reported per leaf.
func _gap_swing(label: String, door: Object, stops: Array[AABB], lintel: AABB, thin: int,
		along: int) -> void:
	var solids: Array[AABB] = []
	var reach: AABB = lintel.grow(200.0)
	for wall: AABB in _walls:
		if wall.intersects(reach):
			solids.append(wall.grow(-GAP_TOL))
	for stop: AABB in stops:
		if stop.intersects(reach):
			solids.append(stop.grow(-GAP_TOL))
	var width: float = _theme.casing_width
	var depth: float = _theme.casing_depth
	var o0: float = lintel.position[along]
	var o1: float = lintel.end[along]
	var floor_y: float = (door.get(&"floor_y") as float)
	var head: float = lintel.position.y
	for s: int in [-1, 1]:
		var plane: float = lintel.end[thin] if s > 0 else lintel.position[thin]
		for piece: Vector4 in [Vector4(o0 - width, o0, floor_y, head + width),
				Vector4(o1, o1 + width, floor_y, head + width), Vector4(o0, o1, head, head + width)]:
			var at: Vector3 = Vector3.ZERO
			var size: Vector3 = Vector3.ZERO
			at[along] = piece.x
			size[along] = piece.y - piece.x
			at.y = piece.z
			size.y = piece.w - piece.z
			at[thin] = plane if s > 0 else plane - depth
			size[thin] = depth
			solids.append(AABB(at, size).grow(-GAP_TOL))
	var allowed: Array = door.get(&"allowed")
	var n: int = 0
	for leaf: Object in door.get(&"leaves"):
		var pivot: Node3D = leaf.get(&"pivot")
		for side: int in 2:
			if not allowed[side]:
				continue
			var worst: float = 0.0
			# PT22-6: a front leaf turns about the face it opens toward.
			if leaf.has_method(&"pivot_for"):
				leaf.call(&"pivot_for", side)
			if OS.get_cmdline_user_args().has("--gap-debug"):
				print("  pivot %s leaf%d side%d: %s at %s (pivots %s)" % [label, n, side,
					leaf.has_method(&"pivot_for"), pivot.position, leaf.get(&"pivots")])
			var corners: PackedVector3Array = PackedVector3Array()
			_tris(pivot, pivot.transform.affine_inverse(), corners)
			var unique: Dictionary = {}
			for p: Vector3 in corners:
				unique[p.snapped(Vector3.ONE * 0.1)] = p
			var at: Vector3 = pivot.position
			for step: int in range(1, 21):
				var amount: float = float(step) / 20.0
				var turn: float = (leaf.get(&"base") as float) + amount * (leaf.get(&"sweep") as float) \
					* ((leaf.get(&"swing") as Array)[side] as float)
				var place: Transform3D = Transform3D(Basis(Vector3.UP, turn), at)
				for p: Vector3 in unique.values():
					var w: Vector3 = place * p
					for solid: AABB in solids:
						var into: float = _box_depth(w, solid)
						if into > worst:
							worst = into
							if OS.get_cmdline_user_args().has("--gap-debug"):
								print("  swing %s leaf%d side%d at %.2f: %s in %s" % [label, n, side, amount, w, solid])
			_gap_note(label, "swing-leaf%d-side%d" % [n, side], worst)
		n += 1

func _gap_note(label: String, where: String, cm: float, at: Vector2 = Vector2.INF) -> void:
	if cm <= 0.05:
		return
	var over: bool = cm > GAP_TOL
	print("GAP %s %s %.2f%s%s" % [label, where, cm, " FAIL" if over else "",
		"" if at == Vector2.INF else " (along %.1f, y %.1f)" % [at.x, at.y]])
	if over:
		_counts[_section] += 1
		_total += 1

# ---- bundles: thrown through the sim's own flight ----

## From a body flush against each wall face near every opening (and from each
## jamb's corner), thrown 8 ways, each arc run through CarrySystem's own flight
## tick by tick. The DRAWN bundle (the cash model's box round the sim's point,
## its footprint's half diagonal, lifted off the floor as MatchRender draws it,
## pushed off walls by the same nudge) is swept along every tick's segment in
## 5 cm steps; any blocker it enters deeper than PROP_TOL is a finding.
func _check_bundles() -> void:
	var scene: PackedScene = load(GameMain.CASH_MODEL) as PackedScene
	var cash: AABB = AABB(Vector3(-25, 0, -25), Vector3(50, 25, 50))
	if scene != null:
		var made: Node3D = scene.instantiate() as Node3D
		var tris: PackedVector3Array = PackedVector3Array()
		_tris(made, Transform3D.IDENTITY, tris)
		made.free()
		cash = _box_of(tris)
	var half: float = Vector2(cash.size.x, cash.size.z).length() * 0.5
	print("bundles: drawn box %s, footprint half diagonal %.1f" % [cash, half])
	var starts: Array[Vector3] = _throw_starts()
	var carry: CarrySystem = CarrySystem.new()
	var throws: int = 0
	var reported: Dictionary = {}
	for start: Vector3 in starts:
		for turn: int in 8:
			var aim: Vector3 = Vector3(cos(TAU * float(turn) / 8.0), 0.0, sin(TAU * float(turn) / 8.0))
			var world: SimWorld = SimWorld.new()
			world.collision = _level.collision
			world.tuning = _level.tuning
			var bundle: SimEntity = SimEntity.new()
			bundle.kind = SimEntity.Kind.CARRIABLE
			world.add_entity(bundle)
			bundle.position = start
			bundle.in_flight = true
			var speed: float = _level.tuning.throw_speed
			bundle.velocity = aim * speed + Vector3.UP * (speed * _level.tuning.throw_lift)
			throws += 1
			var last: Vector3 = start
			for tick: int in 240:
				carry.step(world)
				var now: Vector3 = bundle.position
				var steps: int = maxi(1, int(last.distance_to(now) / 5.0))
				for s: int in steps + 1:
					var p: Vector3 = last.lerp(now, float(s) / float(steps))
					var depth: Array = _bundle_depth(p, half, cash, not bundle.in_flight and s == steps)
					if float(depth[0]) > PROP_TOL:
						var key: String = "%s" % _xyz((depth[1] as AABB).get_center())
						if not reported.has(key) or float(reported[key][0]) < float(depth[0]):
							reported[key] = [depth[0], p, start, aim]
				last = now
				if not bundle.in_flight:
					break
	for key: String in reported:
		var row: Array = reported[key]
		_find("thrown-from%s-aim%.1f,%.1f" % [_xyz(row[2]), (row[3] as Vector3).x, (row[3] as Vector3).z],
			row[1], "bundle", "blocker%s" % key, row[0])
	print("bundles: %d throws from %d stances" % [throws, starts.size()])

## Depth of the drawn bundle at sim point `p` in the deepest blocker, and that
## blocker. In flight it spins about its middle (a ball of the box's half
## diagonal); at rest it lies on the point.
func _bundle_depth(p: Vector3, half: float, cash: AABB, resting: bool) -> Array:
	var mid_y: float = p.y + cash.size.y * 0.5
	var c: Vector3 = Vector3(p.x, mid_y, p.z)
	var drawn: AABB
	# The floor under the drawn footprint (ContactShadows.floor_under).
	var under: float = -INF
	for q: Vector3 in [p, p + Vector3(half, 0, 0), p - Vector3(half, 0, 0), p + Vector3(0, 0, half),
			p - Vector3(0, 0, half)]:
		for box: AABB in _blockers:
			if q.x >= box.position.x and q.x <= box.end.x and q.z >= box.position.z and q.z <= box.end.z \
					and box.end.y <= q.y + ContactShadows.SNAP:
				under = maxf(under, box.end.y)
	if resting:
		drawn = AABB(Vector3(c.x - half, p.y, c.z - half), Vector3(half * 2.0, cash.size.y, half * 2.0))
	else:
		var r: float = (cash.size * 0.5).length()
		drawn = AABB(c - Vector3(half, r, half), Vector3(half * 2.0, r * 2.0, half * 2.0))
		# Lifted, never sunk (MatchRender._tumble_bundle): its lowest point is
		# kept on the floor under the sim's point.
		if drawn.position.y < under:
			drawn.position.y = under
	# Then out of the walls and jambs beside it, as MatchRender draws it (PT18-2).
	drawn.position += ContactShadows.push_out(_blockers, drawn, under if under > -INF else drawn.position.y, half)
	var worst: float = 0.0
	var hit: AABB = AABB()
	for box: AABB in _blockers:
		if not box.intersects(drawn):
			continue
		var o: AABB = box.intersection(drawn)
		# A box the bundle lies or slides on top of is its floor, not a clip.
		var d: float = minf(o.size.x, minf(o.size.y, o.size.z))
		if d > worst:
			worst = d
			hit = box
	return [worst, hit]

## Body centres (20 over the floor) flush against wall faces beside every
## opening on both floors, both sides, and at each jamb's corner.
func _throw_starts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var radius: float = _level.tuning.actor_radius + 0.5
	for box: AABB in _walls:
		if box.size.y > 300.0 or minf(box.size.x, box.size.z) > 31.0:
			continue
		var under: Vector3 = box.get_center()
		under.y = box.position.y - 1.0
		if _solid(under):
			continue
		var floor_top: float = -INF
		for other: AABB in _blockers:
			if other.end.y <= box.position.y and other.position.x < under.x and other.end.x > under.x \
					and other.position.z < under.z and other.end.z > under.z:
				floor_top = maxf(floor_top, other.end.y)
		if floor_top == -INF or box.position.y - floor_top < 150.0:
			continue
		var thin: int = 0 if box.size.x < box.size.z else 2
		var along: int = 2 if thin == 0 else 0
		var y: float = floor_top + _level.tuning.actor_radius
		for side: float in [-1.0, 1.0]:
			var face: float = box.end[thin] + radius if side > 0.0 else box.position[thin] - radius
			for end: float in [-1.0, 1.0]:
				var jamb: float = box.end[along] if end > 0.0 else box.position[along]
				# At the jamb's corner, just inside the opening's span.
				var p: Vector3 = Vector3(0.0, y, 0.0)
				p[thin] = face
				p[along] = jamb - end * 2.0
				# Flush against the wall beside the opening, 60 past the jamb.
				var q: Vector3 = p
				q[along] = jamb + end * 60.0
				for at: Vector3 in [p, q]:
					if _clear(at, radius - 0.5):
						out.append(at)
			# In the opening, against a jamb's side.
			var r: Vector3 = Vector3(0.0, y, 0.0)
			r[thin] = (box.position[thin] + box.end[thin]) * 0.5
			r[along] = box.position[along] + radius if side < 0.0 else box.end[along] - radius
			if _clear(r, radius - 0.5):
				out.append(r)
	return out

## No blocker within `r` of `p` (a sphere, as the sim's body).
func _clear(p: Vector3, r: float) -> bool:
	for box: AABB in _blockers:
		var dx: float = maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0)
		var dy: float = maxf(maxf(box.position.y - p.y, p.y - box.end.y), 0.0)
		var dz: float = maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0)
		if dx * dx + dy * dy + dz * dz < r * r:
			return false
	return true

# ---- bodies: every member in every play clip by walls, jambs and low heads ----

## Each member's reach (`_profile`) at real spots: flush against each opening's
## wall faces, at each jamb's corner, in the opening against a jamb. The drawn
## body is the sim centre plus the wall nudge MatchRender gives it
## (`ContactShadows.body_reach` with the clip's reach from the table and the
## body's facing). Per 10 cm band over the knee the body is the ellipse of its
## side / front / back reach (16 points round), turned to the facing: 8 facings
## for the in-place clips (they can face the wall); for the moving ones the 4
## along the axes that are not walking into a blocker (moving INTO a wall stops
## it, and a stopped body is in an in-place clip), with the side reach all round
## (a moving clip's front and back are its travel). Then head room: the tallest
## standing pose under every node a standing body fits, the tallest crouched
## pose where only a crouch fits.
func _check_bodies() -> void:
	var profile: Dictionary = _profile()
	if profile.is_empty():
		print("bodies: no figures")
		return
	for id: StringName in profile:
		var line: String = "bodies: %s reach side/front/back per clip (over the knee):" % id
		for clip: String in profile[id]:
			var r: Vector3 = _member_reach(profile[id][clip], clip)
			line += " %s %.0f/%.0f/%.0f" % [clip, r.x, r.y, r.z]
		print(line)
	var starts: Array[Vector3] = _throw_starts()
	var radius: float = _level.tuning.actor_radius
	var reported: Dictionary = {}
	var tests: int = 0
	for start: Vector3 in starts:
		var feet: float = start.y - radius
		var chest: Vector3 = Vector3(start.x, feet + 180.0 * 0.6, start.z)
		var near: Array[AABB] = []
		for box: AABB in _blockers:
			if box.grow(100.0).has_point(chest):
				near.append(box)
		for id: StringName in profile:
			for clip: String in profile[id]:
				var row: Dictionary = profile[id][clip]
				var moving: bool = MOVING.has(clip)
				for turn: int in 8:
					if moving and turn % 2 == 1:
						continue
					var yaw: float = TAU * float(turn) / 8.0
					var facing: Basis = Basis(Vector3.UP, yaw)
					if moving and _level.collision.blocks_segment(chest, chest + facing.z * 30.0):
						continue
					tests += 1
					var c: Vector3 = start + ContactShadows.body_reach(_level.collision,
						Vector3(start.x, feet, start.z), 180.0, radius, _reach_of(clip), facing,
						_theme.figure_wall_clearance)
					for band: int in range(3, (row["across"] as PackedFloat32Array).size()):
						var reach: Vector3 = Vector3(row["across"][band], row["front"][band], row["back"][band])
						if moving:
							reach = Vector3(reach.x, reach.x, reach.x)
						if reach.x <= 0.0 and reach.y <= 0.0 and reach.z <= 0.0:
							continue
						var y: float = feet + (float(band) + 0.5) * 10.0
						for k: int in 16:
							var a: float = TAU * float(k) / 16.0
							var local: Vector3 = Vector3(sin(a), 0.0, cos(a))
							var p: Vector3 = c + facing * (local * ContactShadows.reach_toward(reach, local))
							p.y = y
							for box: AABB in near:
								var d: float = _box_depth(p, box)
								if d > BODY_TOL:
									var key: String = "%s-in-%s" % [id, clip]
									if not reported.has(key) or float(reported[key][0]) < d:
										reported[key] = [d, p, box, start]
	for key: String in reported:
		var row: Array = reported[key]
		_find("member-%s-standing-at%s" % [key, _xyz(row[3])], row[1], "body",
			"blocker[%s..%s]" % [_xyz((row[2] as AABB).position), _xyz((row[2] as AABB).end)], row[0])
	print("bodies: %d stances by openings and jambs, %d member-clip-facing tests (feet bands left out)" % [
		starts.size(), tests])
	_low_heads(profile)

## A member's reach over the knee in a clip: side, front, back. A moving clip's
## front and back are its travel, so its side reach is used all round.
static func _member_reach(row: Dictionary, clip: String) -> Vector3:
	var side: float = _over_knee(row["across"])
	if MOVING.has(clip):
		return Vector3(side, side, side)
	return Vector3(side, _over_knee(row["front"]), _over_knee(row["back"]))

## The play clips and every emote (`emote_*`), in a fixed order.
static func _audited_clips(player: AnimationPlayer) -> Array[String]:
	var out: Array[String] = []
	out.assign(IN_PLACE + MOVING)
	var emotes: Array[String] = []
	for name: StringName in player.get_animation_list():
		if String(name).begins_with("emote_"):
			emotes.append(String(name))
	emotes.sort()
	out.append_array(emotes)
	return out

## What MatchRender's wall nudge uses for a clip (`ContactShadows.clip_reach`,
## the table); measured here when the table lacks it.
func _reach_of(clip: StringName) -> Vector3:
	var table: Vector3 = ContactShadows.clip_reach(clip)
	if table != Vector3.ZERO:
		return table
	return _measured_reach(String(clip))

## The widest member's reach in a clip, per side / front / back.
func _measured_reach(clip: String) -> Vector3:
	var r: Vector3 = Vector3.ZERO
	var profile: Dictionary = _profile()
	for id: StringName in profile:
		if profile[id].has(clip):
			r = r.max(_member_reach(profile[id][clip], clip))
	return r

## `--write-reach`: the table MatchRender reads (ContactShadows.REACH_PATH),
## each clip's [side, front, back] rounded up to the cm.
func _write_reach() -> void:
	var file: ConfigFile = ConfigFile.new()
	var profile: Dictionary = _profile()
	var clips: Array[String] = []
	for id: StringName in profile:
		for clip: String in profile[id]:
			if not clips.has(clip):
				clips.append(clip)
	for clip: String in clips:
		var r: Vector3 = _measured_reach(clip)
		file.set_value("reach", clip, [ceilf(r.x), ceilf(r.y), ceilf(r.z)])
	file.save(ContactShadows.REACH_PATH)
	ContactShadows._reach_read = false
	ContactShadows._reach = {}
	print("reach: %d clips written to %s" % [clips.size(), ContactShadows.REACH_PATH])

## The widest reach over the knee (30 cm up): what the wall nudge must clear.
static func _over_knee(bands: PackedFloat32Array) -> float:
	var r: float = 0.0
	for band: int in range(3, bands.size()):
		r = maxf(r, bands[band])
	return r

const STAND_CLIPS: Array[String] = ["idle", "walk", "walk_loose", "jog", "grab", "interact", "throw"]
const CROUCH_CLIPS: Array[String] = ["crouch_idle", "crouch_walk", "carry_crouch_idle", "carry_crouch_walk"]

## Head room over each walkable node (the lowest blocker underside within the
## body's radius): where a standing body fits (>= actor_height), the tallest
## standing pose; where only a crouch fits, the tallest crouched pose.
func _low_heads(profile: Dictionary) -> void:
	var surface: WalkableSurfaceDef = _level.surface
	var radius: float = _level.tuning.actor_radius
	var stand: float = _level.tuning.actor_height
	var tops: Array = [0.0, "", 0.0, ""]
	for id: StringName in profile:
		for clip: String in profile[id]:
			var slot: int = -1
			if STAND_CLIPS.has(clip):
				slot = 0
			elif CROUCH_CLIPS.has(clip):
				slot = 2
			if slot >= 0 and float(profile[id][clip]["top"]) > float(tops[slot]):
				tops[slot] = profile[id][clip]["top"]
				tops[slot + 1] = "%s-%s" % [id, profile[id][clip]["when"]]
	var low: Array = [INF, INF]
	var found: int = 0
	for n: int in surface.nodes.size():
		var node: Vector3 = surface.nodes[n]
		var feet: float = node.y - radius
		var head: float = INF
		for box: AABB in _blockers:
			if box.position.y < feet + 30.0 or box.position.y > feet + 260.0:
				continue
			var dx: float = maxf(maxf(box.position.x - node.x, node.x - box.end.x), 0.0)
			var dz: float = maxf(maxf(box.position.z - node.z, node.z - box.end.z), 0.0)
			if dx * dx + dz * dz < radius * radius:
				head = minf(head, box.position.y - feet)
		var standing: bool = head >= stand
		var top: float = float(tops[0] if standing else tops[2])
		low[0 if standing else 1] = minf(low[0 if standing else 1], head)
		if top > head + BODY_TOL:
			found += 1
			if found <= 8:
				_find("headroom-node%s" % _xyz(node), Vector3(node.x, feet + head, node.z),
					String(tops[1] if standing else tops[3]), "head-room-%.0f" % head, top - head)
	print("bodies: tallest standing pose %.0f (%s), crouched %.0f (%s); lowest head room standing %.0f, crouched %.0f; %d nodes too low" % [
		tops[0], tops[1], tops[2], tops[3], low[0], low[1], found])

## The figure's vertices skinned on the CPU, in `to_holder` space.
static func _skinned(art: Node3D, bones: Skeleton3D, to_holder: Transform3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = found as MeshInstance3D
		if view.mesh == null or not view.visible:
			continue
		if view.skin == null:
			var tris: PackedVector3Array = PackedVector3Array()
			_tris(view, to_holder * view.get_parent().global_transform if view.get_parent() is Node3D else to_holder, tris)
			out.append_array(tris)
			continue
		var skin: Skin = view.skin
		var mats: Array[Transform3D] = []
		for i: int in skin.get_bind_count():
			var b: int = skin.get_bind_bone(i)
			if b < 0:
				b = bones.find_bone(skin.get_bind_name(i))
			mats.append(to_holder * bones.global_transform * bones.get_bone_global_pose(b) * skin.get_bind_pose(i))
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = ix.size() / maxi(verts.size(), 1)
			for v: int in verts.size():
				var p: Vector3 = Vector3.ZERO
				for k: int in per:
					var weight: float = w[v * per + k]
					if weight > 0.0:
						p += (mats[ix[v * per + k]] * verts[v]) * weight
				out.append(p)
	return out

# ---- lineup and ending: later in this file ----

## Raid 1's lineup at 4v4 as GameMain stages it (`_update_lineup`): each family's
## row STAGE_OUT from the lot's middle, spaced as its spawns, facing the other
## family, every member taunting (PT18-5: FamilyLineup.taunt_at / pose_taunt) on
## the wide shot's clock (the other family OTHER_LAG behind). Sampled 10 times a
## second over LINEUP_CLOCK s: body into body (ClipGeometry parts) and body into
## the level's blockers, past BODY_TOL.
const LINEUP_CLOCK: float = 5.0

func _check_lineup() -> void:
	var size: int = 4
	var radius: float = _level.tuning.actor_radius
	var middles: Dictionary = {}
	var spacing: float = 250.0
	for team: TeamDef in _level.teams:
		var spawns: Array[Vector3] = []
		for slot: int in size:
			spawns.append(team.spawn_point_for_slot(slot))
		spacing = spawns[0].distance_to(spawns[1])
		var indoors: Vector3 = Vector3.ZERO
		for point: Vector3 in team.cash_points:
			indoors += point
		if not team.cash_points.is_empty():
			indoors /= float(team.cash_points.size())
		middles[team.id] = FamilyLineup.frame(spawns, indoors, radius)[0]
	var teams: Array[TeamDef] = _level.teams
	var a: Vector3 = middles[teams[0].id]
	var b: Vector3 = middles[teams[1].id]
	var centre: Vector3 = (a + b) * 0.5
	var apart: Vector3 = a - b
	var normal: Vector3 = Vector3(1.0, 0.0, 0.0) if absf(apart.x) > absf(apart.z) else Vector3(0.0, 0.0, 1.0)
	var cast: Array[Dictionary] = []
	for team: TeamDef in teams:
		var side: float = signf((middles[team.id] - centre).dot(normal))
		var stand: Vector3 = centre + normal * side * FamilyLineup.STAGE_OUT
		var face: Vector3 = -normal * side
		var along: Vector3 = face.cross(Vector3.UP)
		for slot: int in size:
			var member: FamilyMember = _theme.member_of(team.id, slot)
			if member == null:
				continue
			var holder: Node3D = Node3D.new()
			holder.position = stand + along * (float(slot) - float(size - 1) * 0.5) * spacing
			holder.rotation = Vector3(0.0, atan2(face.x, face.z), 0.0)
			root.add_child(holder)
			var art: Node3D = _theme.member_scene(member).instantiate() as Node3D
			_theme.shape_figure(art, member)
			holder.add_child(art)
			var player: AnimationPlayer = FigureAnimation.attach(art)
			if player == null or not player.has_animation(&"idle"):
				holder.free()
				continue
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play(&"idle")
			player.seek(0.5, true)
			cast.append({"holder": holder, "art": art, "team": team.id, "slot": slot, "facing": face,
				"first": team == teams[0], "rig": FamilyLineup.rig_for(art, player),
				"lag": 0.0 if team == teams[0] else FamilyLineup.OTHER_LAG,
				"who": "%s/%s" % [team.id, member.id]})
	# PT18-5: the taunts loop for the whole lineup; the own family's close shot
	# (up to LINEUP_CLOCK into its clock) covers every cycle either shot shows.
	var length: float = LINEUP_CLOCK + FamilyLineup.OTHER_LAG
	var reported: Dictionary = {}
	var samples: int = 0
	var t: float = 0.0
	while t <= length + 0.001:
		samples += 1
		var bodies: Array[Dictionary] = []
		for one: Dictionary in cast:
			FamilyLineup.pose_taunt(one["rig"], FamilyLineup.taunt_at(int(one["slot"]), bool(one["first"]),
				t - float(one["lag"])))
			bodies.append(ClipGeometry.solids(ClipGeometry.skinned_parts(one["art"], Transform3D.IDENTITY)))
		for i: int in cast.size():
			for k: int in cast.size():
				if k == i or cast[k]["team"] != cast[i]["team"]:
					continue
				var hit: Array = ClipGeometry.solids_hit(bodies[i], bodies[k], BODY_TOL)
				_lineup_note(reported, "%s %s" % [cast[i]["who"], hit[2]], "%s %s" % [cast[k]["who"], hit[3]],
					hit, t)
			for part: String in bodies[i]:
				var box: AABB = bodies[i][part]["box"]
				for blocker: AABB in _blockers:
					if blocker == _ground or not blocker.intersects(box):
						continue
					var worst: float = 0.0
					var at: Vector3 = Vector3.ZERO
					for p: Vector3 in bodies[i][part]["points"]:
						var d: float = _box_depth(p, blocker)
						if d > worst:
							worst = d
							at = p
					if worst > BODY_TOL:
						_lineup_note(reported, "%s %s" % [cast[i]["who"], part], "blocker[%s..%s]" % [
							_xyz(blocker.position), _xyz(blocker.end)], [worst, at], t)
		t += 0.1
	for key: String in reported:
		var row: Array = reported[key]
		_find(row[3], row[1], "body", "%s at %.1f s" % [row[4], row[2]], row[0])
	for one: Dictionary in cast:
		(one["holder"] as Node3D).free()
	print("lineup: %d figures, %d samples over %.1f s, spacing %.0f" % [cast.size(), samples, length, spacing])

func _lineup_note(reported: Dictionary, where: String, what: String, hit: Array, t: float) -> void:
	if float(hit[0]) <= BODY_TOL:
		return
	var key: String = where + "|" + what
	if not reported.has(key) or float(reported[key][0]) < float(hit[0]):
		reported[key] = [hit[0], hit[1], t, where, what]

## The ending runs in the game itself (EndClipProbe, `--clip-audit-end`), from
## autobuild/clip_audit.mjs; nothing to do in this tool.
func _check_ending() -> void:
	print("ending: run by autobuild/clip_audit.mjs in the game (EndClipProbe)")
