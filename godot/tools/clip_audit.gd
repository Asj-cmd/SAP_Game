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
const SECTIONS: Array[String] = ["props", "doors", "bundles", "bodies", "lineup", "ending"]
## Wall-hung dressing: never stands on anything.
const HUNG: Array[String] = ["art", "clock", "curtains", "portrait", "certificate", "shelf", "coat_rack"]
## Flat on the floor, their edges reach under it on purpose (PT10-6).
const FLAT: Array[String] = ["rug", "doormat"]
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
	for placement: PropPlacement in _level.level.props:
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
	_prop_blockers(pieces)
	_prop_walls(pieces)
	_prop_pairs(pieces)
	_prop_floating(pieces)
	_prop_body_space(pieces)

## Every blocking piece has its box blocker (build_house.gd's table): fitted,
## not dressing. Runs share one box; the pen is several.
func _prop_blockers(pieces: Array[Dictionary]) -> void:
	var checked: int = 0
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		if not placement.fit or FurnitureDresser.is_dressing(placement.model) or placement.box.size.x <= 0.0:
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

## Nothing floats: the lowest points of a standing piece rest on a floor or a
## top (a blocker's top, which a fitted piece's drawn top is) within PROP_TOL.
func _prop_floating(pieces: Array[Dictionary]) -> void:
	var checked: int = 0
	for piece: Dictionary in pieces:
		if HUNG.has(piece["kind"]) or FLAT.has(piece["kind"]):
			continue
		checked += 1
		var box: AABB = piece["box"]
		var best: float = INF
		var at: Vector3 = box.position
		for p: Vector3 in piece["tris"]:
			if p.y > box.position.y + PROP_TOL:
				continue
			var top: float = -INF
			for blocker: AABB in _blockers:
				if p.x < blocker.position.x or p.x > blocker.end.x or p.z < blocker.position.z \
						or p.z > blocker.end.z or blocker.end.y > p.y + PROP_TOL:
					continue
				top = maxf(top, blocker.end.y)
			if p.y - top < best:
				best = p.y - top
				at = p
		if best > PROP_TOL:
			_find(piece["name"], at, piece["kind"], "air", best)
	print("props: %d standing pieces checked for support" % checked)

## Drawn parts a standing body can walk into: everything that blocks nothing
## (hung shelves, coats, decor) and the parts of a fitted piece that rise over
## its box (a headboard over a bed you stand on). A body is the sim's 20-radius
## column, 180 tall, centred on any walkable node or edge, drawn up to
## figure_wall_clearance - 20 off the walls (ContactShadows.wall_nudge).
func _prop_body_space(pieces: Array[Dictionary]) -> void:
	var surface: WalkableSurfaceDef = _level.surface
	var radius: float = _level.tuning.actor_radius
	var tall: float = 180.0
	var buckets: Dictionary = {}
	var bucket: float = 100.0
	for n: int in surface.nodes.size():
		var key: Vector2i = Vector2i(floori(surface.nodes[n].x / bucket), floori(surface.nodes[n].z / bucket))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(n)
	var feet_drop: float = radius # node = body centre, 20 over the feet
	var heights: Dictionary = {}
	for node: Vector3 in surface.nodes:
		var key: int = int(round(node.y))
		heights[key] = int(heights.get(key, 0)) + 1
	var keys: Array = heights.keys()
	keys.sort()
	var line: String = "props: walkable node heights:"
	for key: int in keys:
		if int(heights[key]) >= 20:
			line += " %d:%d" % [key, heights[key]]
	print(line)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--nodes-in="):
			var r: PackedFloat64Array = PackedFloat64Array(Array(arg.substr(11).split(",")).map(func(s: String) -> float: return float(s)))
			for node: Vector3 in surface.nodes:
				if node.x >= r[0] and node.x <= r[2] and node.z >= r[1] and node.z <= r[3]:
					print("  node %s" % node)
	var tested: int = 0
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		var blocking: bool = placement.fit and not FurnitureDresser.is_dressing(placement.model) \
			and placement.box.size.x > 0.0
		if FLAT.has(piece["kind"]):
			continue
		var outside: PackedVector3Array = PackedVector3Array()
		for p: Vector3 in _samples(piece["tris"], 4.0):
			if blocking and placement.box.grow(PROP_TOL).has_point(p):
				continue
			if blocking and placement.model == &"jail_pen":
				continue
			outside.append(p)
		if outside.is_empty():
			continue
		tested += 1
		var box: AABB = _box_of(outside).grow(radius + 40.0)
		var worst: float = 0.0
		var worst_at: Vector3 = Vector3.ZERO
		var worst_node: Vector3 = Vector3.ZERO
		var centres: Array[Vector3] = []
		for i: int in range(floori(box.position.x / bucket), floori(box.end.x / bucket) + 1):
			for k: int in range(floori(box.position.z / bucket), floori(box.end.z / bucket) + 1):
				for n: int in buckets.get(Vector2i(i, k), []):
					var node: Vector3 = surface.nodes[n]
					if not box.has_point(node):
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
			var feet: float = centre.y - feet_drop
			var chest: Vector3 = Vector3(centre.x, feet + tall * 0.6, centre.z)
			var drawn: Vector3 = centre + ContactShadows.wall_nudge(_level.collision, chest, radius,
				_theme.figure_wall_clearance)
			for p: Vector3 in outside:
				if p.y < feet + PROP_TOL or p.y > feet + tall - PROP_TOL:
					continue
				var d: float = radius - Vector2(p.x - drawn.x, p.z - drawn.z).length()
				if d > worst:
					worst = d
					worst_at = p
					worst_node = centre
		if OS.get_cmdline_user_args().has("--verbose"):
			print("  body space %s: %d points, %d centres, worst %.1f" % [piece["name"], outside.size(), centres.size(), worst])
		if worst > PROP_TOL:
			_find(piece["name"], worst_at, piece["kind"], "body-standing-at%s" % _xyz(worst_node), worst)
	print("props: %d pieces with parts in body space checked against %d nodes" % [tested, surface.nodes.size()])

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
	for shell: MeshInstance3D in shells:
		var tris: PackedVector3Array = PackedVector3Array()
		_tris(shell, Transform3D.IDENTITY, tris)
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
	var push: Vector3 = ContactShadows.wall_nudge(_level.collision, Vector3(p.x, mid_y, p.z), 0.0, half)
	var c: Vector3 = Vector3(p.x, mid_y, p.z) + push
	var drawn: AABB
	if resting:
		drawn = AABB(Vector3(c.x - half, p.y, c.z - half), Vector3(half * 2.0, cash.size.y, half * 2.0))
	else:
		var r: float = (cash.size * 0.5).length()
		drawn = AABB(c - Vector3(half, r, half), Vector3(half * 2.0, r * 2.0, half * 2.0))
		# Lifted, never sunk (MatchRender._tumble_bundle): its lowest point is
		# kept on the floor under the sim's point.
		var under: float = -INF
		for box: AABB in _blockers:
			if p.x >= box.position.x and p.x <= box.end.x and p.z >= box.position.z and p.z <= box.end.z \
					and box.end.y <= p.y + 0.5:
				under = maxf(under, box.end.y)
		if drawn.position.y < under:
			drawn.position.y = under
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

## Each member posed in each play clip at ~10 samples, skinned on the CPU. Per
## 10 cm height band, its reach from the body's centre line: all round for the
## in-place clips, across the way it moves for the moving ones. Then at real
## spots - flush against each opening's wall faces, at each jamb's corner, and
## under the lowest heads over the walkable floor - the drawn body (sim centre
## plus the wall nudge) is the circle of that reach per band, tested against
## the blockers at that band's height.
func _check_bodies() -> void:
	var library: AnimationLibrary = FigureAnimation.library()
	if library == null:
		print("bodies: no animation library")
		return
	var reach: Dictionary = {} # member -> Array of per-band [reach, clip]
	var tops: Dictionary = {} # member -> [standing top, clip, crouched top, clip]
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	for member: FamilyMember in _theme.family:
		var art: Node3D = _theme.member_scene(member).instantiate() as Node3D
		_theme.shape_figure(art, member)
		holder.add_child(art)
		var player: AnimationPlayer = FigureAnimation.attach(art)
		var bones: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var bands: Array = []
		for i: int in 22:
			bands.append([0.0, ""])
		var top: Array = [0.0, "", 0.0, ""]
		for clip: String in IN_PLACE + MOVING:
			if player == null or not player.has_animation(clip):
				continue
			var length: float = player.get_animation(clip).length
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play(clip)
			for s: int in 10:
				var t: float = length * float(s) / 10.0
				player.seek(t, true)
				var pts: PackedVector3Array = _skinned(art, bones, holder.global_transform.affine_inverse())
				var crouched: bool = clip.contains("crouch")
				for p: Vector3 in pts:
					var band: int = clampi(int(p.y / 10.0), 0, 21)
					var r: float = absf(p.x) if MOVING.has(clip) else Vector2(p.x, p.z).length()
					if r > float(bands[band][0]):
						bands[band] = [r, "%s@%.2f" % [clip, t]]
					var slot: int = 2 if crouched else 0
					if p.y > float(top[slot]):
						top[slot] = p.y
						top[slot + 1] = "%s@%.2f" % [clip, t]
		reach[member.id] = bands
		tops[member.id] = top
		art.free()
	holder.free()
	for id: StringName in reach:
		var line: String = "bodies: %s reach per 20 cm:" % id
		var bands: Array = reach[id]
		for i: int in range(0, 22, 2):
			line += " %.0f" % maxf(float(bands[i][0]), float(bands[i + 1][0]))
		print(line + "  top %.0f (%s) crouched %.0f (%s)" % [tops[id][0], tops[id][1], tops[id][2], tops[id][3]])
	var starts: Array[Vector3] = _throw_starts()
	var radius: float = _level.tuning.actor_radius
	var reported: Dictionary = {}
	for start: Vector3 in starts:
		var feet: float = start.y - radius
		for id: StringName in reach:
			var bands: Array = reach[id]
			var chest: Vector3 = Vector3(start.x, feet + 180.0 * 0.6, start.z)
			var c: Vector3 = start + ContactShadows.wall_nudge(_level.collision, chest, radius,
				_theme.figure_wall_clearance)
			for band: int in bands.size():
				var r: float = float(bands[band][0])
				if r <= 0.0:
					continue
				var y: float = feet + (float(band) + 0.5) * 10.0
				for box: AABB in _blockers:
					if y < box.position.y + BODY_TOL or y > box.end.y - BODY_TOL:
						continue
					var dx: float = maxf(maxf(box.position.x - c.x, c.x - box.end.x), 0.0)
					var dz: float = maxf(maxf(box.position.z - c.z, c.z - box.end.z), 0.0)
					var d: float = r - Vector2(dx, dz).length()
					if d > BODY_TOL:
						var key: String = "%s %s" % [id, bands[band][1]]
						if not reported.has(key) or float(reported[key][0]) < d:
							reported[key] = [d, Vector3(c.x, y, c.z), box]
	for key: String in reported:
		var row: Array = reported[key]
		_find("member-%s" % key.replace(" ", "-in-"), row[1], "body", "blocker%s" % _xyz((row[2] as AABB).get_center()), row[0])
	print("bodies: %d stances by openings, %d members" % [starts.size(), reach.size()])
	_low_heads(tops)

## Under the lowest heads over the walkable floor: the drawn top of the tallest
## pose (standing) against the head room over each node.
func _low_heads(tops: Dictionary) -> void:
	var surface: WalkableSurfaceDef = _level.surface
	var radius: float = _level.tuning.actor_radius
	var tallest: float = 0.0
	var who: String = ""
	for id: StringName in tops:
		if float(tops[id][0]) > tallest:
			tallest = float(tops[id][0])
			who = "%s-%s" % [id, tops[id][1]]
	var lowest: float = INF
	var lowest_at: Vector3 = Vector3.ZERO
	var count: int = 0
	for n: int in surface.nodes.size():
		var node: Vector3 = surface.nodes[n]
		var feet: float = node.y - radius
		var head: float = INF
		for box: AABB in _blockers:
			if box.position.y < feet + 30.0:
				continue
			var dx: float = maxf(maxf(box.position.x - node.x, node.x - box.end.x), 0.0)
			var dz: float = maxf(maxf(box.position.z - node.z, node.z - box.end.z), 0.0)
			if dx * dx + dz * dz < radius * radius:
				head = minf(head, box.position.y - feet)
		if head < lowest:
			lowest = head
			lowest_at = node
		if head + BODY_TOL < tallest:
			count += 1
			if count <= 5:
				_find("headroom-node%s" % _xyz(node), Vector3(node.x, feet + head, node.z), who, "head-room-%.0f" % head, tallest - head)
	print("bodies: tallest drawn top %.0f (%s); lowest head room over a node %.0f at %s; %d nodes too low" % [
		tallest, who, lowest, _xyz(lowest_at), count])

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

func _check_lineup() -> void:
	print("lineup: not built yet")

func _check_ending() -> void:
	print("ending: not built yet")
