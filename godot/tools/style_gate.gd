extends SceneTree
## PT24-4: the style gate. Builds what the 3v3 match draws (both houses' shell,
## every furniture piece one by one, the doors, the exterior: garden, fences,
## street, cars) plus the menu backdrop's passing car, and holds every mesh to
## LOOK.md:
##   L3  soft edges (props, furniture, dressing, doors, the car; the shell, the
##       exterior's merged big surfaces, fences, paving and hedges are exempt)
##   L4  HSL saturation of flat colours and vertex colours <= 0.35 (family
##       pieces and cash exempt)
##   L5  texture density in px/m (props 256-768, big surfaces 128-384)
##   L7  triangles per piece (2,000; 6,000 hero) and material from the library
##       or kept in `model_materials.cfg` ("L7mat")
##   L8  resting within 0.5 cm of what it stands on or hangs from
## One line per problem:
##   STYLE: <rule> <node> <model path or builder> <measured> (limit <x>)
## and last `STYLE: <n> problems`. Exit 1 when n > 0. A rule that cannot apply
## to a piece is waived in the cfg only: `exempt = ["L5: why", ...]` in the
## model's section (code-built pieces: `[code:<builder>]`).
##   node autobuild/run_tool.mjs style_gate [-- --shares]
## `--shares` also prints every piece's hard-edge share (L3) and triangles.

const SP: GDScript = preload("res://tools/style_predicates.gd")
const DOOR_SWINGER: GDScript = preload("res://game/art/door_swinger.gd")

var _theme: ArtTheme = null
var _level: MatchLevel = null
var _problems: int = 0
var _counts: Dictionary[String, int] = {}
var _shares: bool = false
var _frame: int = 0
var _blockers: Array[AABB] = []
var _walls: Array[AABB] = []
var _ground: AABB = AABB()
var _indoor_ground: Array[AABB] = []
var _patios: Array[AABB] = []
var _checked: Dictionary[String, int] = {}

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	return false

func _run() -> void:
	var started: int = Time.get_ticks_msec()
	_shares = OS.get_cmdline_user_args().has("--shares")
	_theme = ArtTheme.current()
	_level = MatchLevel.new()
	if not _level.is_loaded():
		print("STYLE: no baked level")
		quit(2)
		return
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
	_check_furniture()
	_check_doors()
	_check_shell()
	_check_exterior()
	_check_menu()
	var line: String = "STYLE_SUMMARY"
	for rule: String in _counts:
		line += " %s=%d" % [rule, _counts[rule]]
	for what: String in _checked:
		line += " %s_checked=%d" % [what, _checked[what]]
	print(line + " seconds=%.0f" % (float(Time.get_ticks_msec() - started) / 1000.0))
	print("STYLE: %d problems" % _problems)
	quit(1 if _problems > 0 else 0)

func _problem(rule: String, node: String, source: String, measured: String, limit: String) -> void:
	if _exempt(source, rule):
		return
	_problems += 1
	_counts[rule] = _counts.get(rule, 0) + 1
	print("STYLE: %s %s %s %s (limit %s)" % [rule, node, source, measured, limit])

## The cfg's `exempt` list for `source` names `rule` (before the ":").
func _exempt(source: String, rule: String) -> bool:
	for line: String in MaterialLibrary.model_map().get_value(source, "exempt", []):
		if line.get_slice(":", 0).strip_edges() == rule:
			return true
	return false

func _hero(source: String) -> bool:
	return MaterialLibrary.model_map().get_value(source, "hero", false) == true

# ---- walking meshes ----

## Every MeshInstance3D under `node` with its transform into the root's space.
static func _views(node: Node, to_root: Transform3D, out: Array[Array]) -> void:
	var here: Transform3D = to_root
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = to_root * spatial.transform
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null and view.visible:
		out.append([view, here])
	for child: Node in node.get_children():
		_views(child, here, out)

static func _tri_count(views: Array[Array]) -> int:
	var tris: int = 0
	for pair: Array in views:
		var mesh: Mesh = (pair[0] as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			tris += ((index as PackedInt32Array).size() if index != null else
				(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris

## Surface `s` as a triangle list in root space: [points, normals, uvs, colours].
static func _soup(mesh: Mesh, s: int, xf: Transform3D) -> Array:
	var arrays: Array = mesh.surface_get_arrays(s)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count: int = index.size() if index.size() > 0 else verts.size()
	var p: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var u: PackedVector2Array = PackedVector2Array()
	p.resize(count)
	n.resize(count)
	if not uvs.is_empty():
		u.resize(count)
	var normal_basis: Basis = xf.basis.inverse().transposed()
	for t: int in count:
		var i: int = index[t] if index.size() > 0 else t
		p[t] = xf * verts[i]
		n[t] = (normal_basis * normals[i]).normalized() if not normals.is_empty() else Vector3.UP
		if not uvs.is_empty():
			u[t] = uvs[i]
	return [p, n, u, colours]

## A piece: every mesh under `root` held to L3, L4, L5, L7 and the material rule.
## `soft` false skips L3; `budget` false skips L7.
func _check_piece(label: String, source: String, root: Node, soft: bool, budget: bool,
		big: bool, family: bool) -> PackedVector3Array:
	var views: Array[Array] = []
	_views(root, Transform3D.IDENTITY, views)
	var all_points: PackedVector3Array = PackedVector3Array()
	if views.is_empty():
		return all_points
	_checked[_section] = _checked.get(_section, 0) + 1
	var hero: bool = _hero(source)
	if budget:
		var tris: int = _tri_count(views)
		if tris > SP.tri_budget(hero):
			_problem("L7", label, source, "%d triangles" % tris, str(SP.tri_budget(hero)))
	var hard: Vector2i = Vector2i.ZERO
	var max_sat: float = 0.0
	var sat_name: String = ""
	for pair: Array in views:
		var view: MeshInstance3D = pair[0]
		var xf: Transform3D = pair[1]
		var mesh: Mesh = view.mesh
		for s: int in mesh.get_surface_count():
			var material: Material = view.get_active_material(s)
			var soup: Array = _soup(mesh, s, xf)
			var points: PackedVector3Array = soup[0]
			all_points.append_array(points)
			if soft:
				hard += SP.hard_edges(points, soup[1])
			if material == null:
				continue
			var name: String = material.resource_name
			if not _material_ok(material, source):
				_problem("L7mat", label, source, "material '%s'" % name, "library or kept")
			var base: BaseMaterial3D = material as BaseMaterial3D
			if base == null:
				continue
			if not family:
				if base.vertex_color_use_as_albedo:
					var colours: PackedColorArray = soup[3]
					for c: Color in colours:
						var mixed: Color = c * base.albedo_color
						var sat: float = SP.saturation(mixed)
						if sat > max_sat:
							max_sat = sat
							sat_name = "%s vertex colour %s" % [name, mixed.to_html(false)]
				elif base.albedo_texture == null:
					var sat2: float = SP.saturation(base.albedo_color)
					if sat2 > max_sat:
						max_sat = sat2
						sat_name = "%s %s" % [name, base.albedo_color.to_html(false)]
			_check_density(label, source, base, soup, big)
	if max_sat > SP.MAX_SATURATION + 1e-4:
		_problem("L4", label, source, "saturation %.2f (%s)" % [max_sat, sat_name], "%.2f" % SP.MAX_SATURATION)
	if soft:
		if _shares:
			print("SHARE %s %s %.2f of %d edges, %d triangles" % [label, source, SP.hard_share(hard), hard.y,
				_tri_count(views)])
		if not SP.soft_ok(hard):
			_problem("L3", label, source, "%.0f%% hard edges (%d of %d)" % [SP.hard_share(hard) * 100.0, hard.x, hard.y],
				"%.0f%%" % (SP.MAX_HARD_SHARE * 100.0))
	return all_points

var _section: String = ""

func _material_ok(material: Material, source: String) -> bool:
	if MaterialLibrary.is_library(material):
		return true
	if MaterialLibrary.kept_names(source).has(material.resource_name):
		return true
	# A kept texture's graded copy (only MaterialLibrary.for_model makes those).
	var base: BaseMaterial3D = material as BaseMaterial3D
	return base != null and base.albedo_texture != null \
		and base.albedo_texture.resource_path.ends_with("_graded.png")

func _check_density(label: String, source: String, base: BaseMaterial3D, soup: Array, big_default: bool) -> void:
	if base.albedo_texture == null:
		return
	var tex: Texture2D = base.albedo_texture
	var size: Vector2 = Vector2(tex.get_width(), tex.get_height())
	if size.x <= 0.0:
		return
	var big: bool = big_default
	if MaterialLibrary.is_library(base):
		big = MaterialLibrary.kind(StringName(base.resource_path.get_file().get_basename().trim_suffix("_world"))) == &"big"
	var density: float = 0.0
	if base.uv1_triplanar:
		density = SP.triplanar_density(size.x, base.uv1_scale.x)
	else:
		var points: PackedVector3Array = soup[0]
		var uvs: PackedVector2Array = soup[2]
		if uvs.is_empty():
			return
		var uv_area: float = 0.0
		var world_area: float = 0.0
		var scale: Vector2 = Vector2(base.uv1_scale.x, base.uv1_scale.y)
		for t: int in range(0, points.size(), 3):
			var ua: Vector2 = (uvs[t + 1] - uvs[t]) * scale
			var ub: Vector2 = (uvs[t + 2] - uvs[t]) * scale
			var area_uv: float = absf(ua.x * ub.y - ua.y * ub.x) * 0.5
			if area_uv < 1e-9:
				continue # a face sampling one texel (a plain colour)
			uv_area += area_uv
			world_area += (points[t + 1] - points[t]).cross(points[t + 2] - points[t]).length() * 0.5
		if world_area < 1.0:
			return
		density = SP.planar_density(size, uv_area, world_area)
	if not SP.density_ok(density, big):
		var span: Vector2 = SP.density_range(big)
		_problem("L5", label, source, "%.0f px/m on '%s' (%s)" % [density, base.resource_name,
			"big" if big else "prop"], "%.0f-%.0f" % [span.x, span.y])

# ---- sources ----

func _source_of(placement: PropPlacement) -> String:
	if FurnitureDresser.is_dressing(placement.model) or placement.model in [&"plinth", &"tv_foot"]:
		return "code:dressing"
	if placement.family != &"":
		var kind: String = String(_theme.yard_kind(placement.family, placement.model))
		return kind if kind.begins_with("res://") else "code:yard"
	match placement.model:
		&"safe":
			return String(_theme.furniture_models.get(&"safe_model", "code:safe"))
		&"jail_pen":
			return "code:jail_pen"
	if FurnitureDresser.KITCHEN_UNITS.has(placement.model):
		return "code:kitchen_unit"
	var path: String = _theme.furniture_models.get(placement.model, "")
	return path if path != "" else "code:stand_in"

func _check_furniture() -> void:
	_section = "furniture"
	var pieces: Array[Dictionary] = []
	for placement: PropPlacement in _level.level.props:
		if placement.model == FurnitureDresser.PATIO:
			_patios.append(placement.box)
		if placement.model == FurnitureDresser.BALCONY:
			_patios.append(AABB(placement.box.position, Vector3(placement.box.size.x, ExteriorBuilder.BED_SOIL,
				placement.box.size.z)))
	for placement: PropPlacement in _level.level.props:
		var built: Node3D = FurnitureDresser.build([placement] as Array[PropPlacement], _theme, false, _ground.end.y)
		var source: String = _source_of(placement)
		var centre: Vector3 = placement.box.get_center() if placement.box.size.x > 0.0 else placement.box.position
		var label: String = "%s@%.0f,%.0f,%.0f" % [placement.model, centre.x, centre.y, centre.z]
		# The safe's plaque is a family item: checked with the safe for L3/L7, not L4.
		var points: PackedVector3Array = _check_piece(label, source, built, true, true, false,
			placement.family != &"" or placement.model == &"safe")
		built.free()
		if points.is_empty():
			continue
		var box: AABB = AABB(points[0], Vector3.ZERO)
		for p: Vector3 in points:
			box = box.expand(p)
		pieces.append({"p": placement, "points": points, "box": box, "label": label, "source": source})
	_check_floating(pieces)

## L8: a hanging piece's drawn box within MAX_GAP of a wall or ceiling; a
## standing piece's lowest points within MAX_GAP of a floor or top under them.
## Flat rugs and mats reach under the floor on purpose (PT10-6) and pass.
func _check_floating(pieces: Array[Dictionary]) -> void:
	for piece: Dictionary in pieces:
		var placement: PropPlacement = piece["p"]
		var box: AABB = piece["box"]
		var kind: String = String(placement.model).get_slice("/", 0)
		if kind in ["rug", "doormat", "papers"]:
			continue
		if placement.wall:
			var gap: float = SP.hang_gap(box, _walls)
			if not SP.gap_ok(gap):
				_problem("L8", piece["label"], piece["source"], "%.1f cm off the wall" % gap, "%.1f" % SP.MAX_GAP)
			continue
		var best: float = INF
		for p: Vector3 in piece["points"]:
			if p.y > box.position.y + SP.MAX_GAP:
				continue
			best = minf(best, p.y - _support_top(p, piece, pieces))
		if not SP.gap_ok(best):
			_problem("L8", piece["label"], piece["source"], "%.1f cm over its support" % best, "%.1f" % SP.MAX_GAP)

## The highest floor or top at or under `p` (as clip_audit's `_support_top`).
func _support_top(p: Vector3, piece: Dictionary, pieces: Array[Dictionary]) -> float:
	var top: float = -INF
	var tol: float = SP.MAX_GAP
	for blocker: AABB in _blockers:
		if p.x < blocker.position.x or p.x > blocker.end.x or p.z < blocker.position.z \
				or p.z > blocker.end.z or blocker.end.y > p.y + tol:
			continue
		var lift: float = 0.0
		if blocker == _ground:
			for room: AABB in _indoor_ground:
				if p.x >= room.position.x and p.x <= room.end.x and p.z >= room.position.z and p.z <= room.end.z:
					lift = ShellBuilder.GROUND_LIFT
					break
		top = maxf(top, blocker.end.y + lift)
	for patio: AABB in _patios:
		if p.x < patio.position.x or p.x > patio.end.x or p.z < patio.position.z \
				or p.z > patio.end.z or patio.end.y > p.y + tol:
			continue
		top = maxf(top, patio.end.y)
	for other: Dictionary in pieces:
		var under: AABB = other["box"]
		if is_same(other, piece) or (other["p"] as PropPlacement).wall or p.x < under.position.x \
				or p.x > under.end.x or p.z < under.position.z or p.z > under.end.z or under.position.y > p.y + tol:
			continue
		top = maxf(top, minf(under.end.y, p.y))
	return top

func _check_doors() -> void:
	_section = "doors"
	var doors: Node3D = DOOR_SWINGER.build(_level, _theme)
	if doors == null:
		return
	for child: Node in doors.get_children():
		var source: String = String(child.get_meta(&"model", "code:doors"))
		_check_piece("door:%s" % child.name, source, child, true, true, false, false)
	doors.free()

func _check_shell() -> void:
	_section = "shell"
	var lot: int = _blockers.find(_ground)
	for shell: MeshInstance3D in ShellBuilder.build(_level, _theme, lot):
		_check_piece("shell:%s" % shell.name, "code:shell", shell, false, false, true, false)
		shell.free()

func _check_exterior() -> void:
	_section = "exterior"
	for part: Node3D in ExteriorBuilder.build(_level, _theme, _ground.end.y):
		var source: String = String(part.get_meta(&"model", "code:exterior"))
		# The merged exterior (lawn, paving, fences, hedges, street) is big surfaces
		# and rows of pieces: L4, L5 and the material rule only. Single models
		# (cars, trees) are whole pieces.
		var single: bool = source != "code:exterior"
		_check_piece("exterior:%s" % part.name, source, part, single, single, not single, false)
		part.free()

func _check_menu() -> void:
	_section = "menu"
	var paints: Array[Color] = ExteriorBuilder.car_paints(_theme)
	if paints.is_empty():
		return
	var car: Node3D = Node3D.new()
	for piece: MeshInstance3D in ExteriorBuilder.car_pieces(paints[0], Transform3D.IDENTITY, 0.0):
		car.add_child(piece)
	_check_piece("menu_car", ExteriorBuilder.SILVER_CAR, car, true, true, false, true)
	car.free()
