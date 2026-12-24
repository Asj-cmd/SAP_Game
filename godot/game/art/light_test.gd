class_name LightTest
extends Node3D
## LIGHTING TEST (branch lighting-test only). Swaps the kitchen of both houses for a
## copy whose light was calculated in Blender, and loads as many light images as a
## fully lit pair of houses would need, to measure the cost on a real laptop.
## L switches between the new light and today's. Drawn only: no rule reads this.

## The kitchen of house A in world units: its inner faces, grown a little so the
## skirting, casings and the wall faces themselves are inside. House B is the same
## house turned half round about TURN.
const CROP: AABB = AABB(Vector3(1406, 296, 1406), Vector3(1008, 326, 1008))
const TURN: Vector3 = Vector3(3640, 0, 1860)

static func crop_b() -> AABB:
	var far: Vector3 = CROP.end
	return AABB(Vector3(TURN.x * 2.0 - far.x, CROP.position.y, TURN.z * 2.0 - far.z), CROP.size)

## Every drawn, still mesh under `root` (not doors, lamps' light, shadows, bodies).
static func still_meshes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null or mesh.is_in_group(RoomShading.GROUP):
			continue
		var up: Node = mesh
		var skip: bool = false
		while up != null and up != root:
			if up is LightTest or up.name.begins_with("LightTest") or (up.get_script() != null \
					and String((up.get_script() as Script).resource_path).get_file() in ["door_swinger.gd", "contact_shadows.gd"]):
				skip = true
			up = up.get_parent()
		if not skip:
			found.append(mesh)
	return found

## Writes the kitchen's triangles (world space) and materials for Blender.
static func export_room(root: Node3D, path: String) -> void:
	var groups: Array = []
	var file: FileAccess = FileAccess.open(path + ".bin", FileAccess.WRITE)
	for node: MeshInstance3D in still_meshes(root):
		var at: Transform3D = node.global_transform
		if not (at * node.get_aabb()).intersects(CROP):
			continue
		for s: int in node.mesh.get_surface_count():
			var mat: Material = node.get_active_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			var arrays: Array = node.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_NORMAL] == null:
				print("LIGHTTEST no normals: %s" % node.get_path())
				continue
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
			var col: Variant = arrays[Mesh.ARRAY_COLOR]
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			var count: int = (idx as PackedInt32Array).size() if idx != null and not (idx as PackedInt32Array).is_empty() else v.size()
			var kept: int = 0
			var start: int = file.get_position()
			for t: int in range(0, count - 2, 3):
				var ids: Array[int] = []
				for k: int in 3:
					ids.append((idx as PackedInt32Array)[t + k] if count != v.size() or (idx != null and not (idx as PackedInt32Array).is_empty()) else t + k)
				var mid: Vector3 = at * ((v[ids[0]] + v[ids[1]] + v[ids[2]]) / 3.0)
				if not CROP.has_point(mid):
					continue
				kept += 1
				for i: int in ids:
					var p: Vector3 = at * v[i]
					var q: Vector3 = (at.basis.inverse().transposed() * n[i]).normalized()
					var w: Vector2 = (uv as PackedVector2Array)[i] if uv != null and not (uv as PackedVector2Array).is_empty() else Vector2.ZERO
					var c: Color = (col as PackedColorArray)[i] if col != null and not (col as PackedColorArray).is_empty() else Color.WHITE
					for f: float in [p.x, p.y, p.z, q.x, q.y, q.z, w.x, w.y, c.r, c.g, c.b, c.a]:
						file.store_float(f)
			if kept == 0:
				continue
			var row: Dictionary = {"node": String(root.get_path_to(node)), "visible": node.is_visible_in_tree(), "script": node.get_script() != null, "surface": s, "tris": kept, "offset": start,
				"mat": mat.resource_name if mat != null else "", "class": mat.get_class() if mat != null else ""}
			if mat is BaseMaterial3D:
				var b: BaseMaterial3D = mat
				row.merge({"albedo": [b.albedo_color.r, b.albedo_color.g, b.albedo_color.b, b.albedo_color.a],
					"tex": b.albedo_texture.resource_path if b.albedo_texture != null else "",
					"tex_class": b.albedo_texture.get_class() if b.albedo_texture != null else "",
					"tri": b.uv1_triplanar, "world": b.uv1_world_triplanar, "scale": [b.uv1_scale.x, b.uv1_scale.y, b.uv1_scale.z],
					"offset1": [b.uv1_offset.x, b.uv1_offset.y, b.uv1_offset.z],
					"vc": b.vertex_color_use_as_albedo, "vc_srgb": b.vertex_color_is_srgb, "transparency": b.transparency,
					"shading": b.shading_mode, "blend": b.blend_mode, "cull": b.cull_mode, "rough": b.roughness, "metal": b.metallic,
					"emission": b.emission_enabled, "nor": b.normal_enabled})
			groups.append(row)
	file.close()
	var out: FileAccess = FileAccess.open(path + ".json", FileAccess.WRITE)
	out.store_string(JSON.stringify(groups, " "))
	out.close()
	print("LIGHTTEST exported %d groups" % groups.size())

const ROOM: String = "res://art/lighttest/kitchen.res"
const LIGHT: String = "res://art/lighttest/kitchen_light.png"
## Rooms with their own light image in a fully lit pair of houses, the two kitchens
## included: each gets a real image of its own, kept in use by a tiny drawn square.
const ROOMS: int = 18
const SETTLE: float = 3.0
## Frame times are counted in half-millisecond steps up to 200 ms.
const BUCKETS: int = 400

var _swaps: Array[Dictionary] = []  # node, old mesh, cut mesh
var _baked: Node3D = null
var _on: bool = true
var _label: Label = null
var _since: float = 0.0
var _quiet: float = SETTLE
static var _stats: Dictionary[String, Array] = {}
var _tick: float = 0.0
var _seat: SubViewport = null # the player's picture is drawn in here

static func start(root: Node3D) -> void:
	if not ResourceLoader.exists(ROOM):
		return
	var test: LightTest = LightTest.new()
	test.name = "LightTest"
	root.add_child(test)
	test._setup.call_deferred(root)

func _setup(root: Node3D) -> void:
	var began: int = Time.get_ticks_msec()
	var crops: Array[AABB] = [CROP, crop_b()]
	var nodes: Array[MeshInstance3D] = still_meshes(root)
	for node: Node in get_tree().get_nodes_in_group(RoomShading.GROUP):
		if node is MeshInstance3D and root.is_ancestor_of(node):
			nodes.append(node)
	for node: MeshInstance3D in nodes:
		var cut: ArrayMesh = _without(node, crops)
		if cut != null:
			_swaps.append({"node": node, "old": node.mesh, "cut": cut})
	_baked = Node3D.new()
	add_child(_baked)
	var room: ArrayMesh = load(ROOM)
	for turned: bool in [false, true]:
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.mesh = room
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if turned:
			copy.transform = Transform3D(Basis(Vector3.UP, PI), TURN * 2.0)
		_baked.add_child(copy)
	var source: Image = (load(LIGHT) as Texture2D).get_image()
	source.decompress()
	for i: int in ROOMS - 1:
		var other: Image = source.duplicate()
		other.set_pixel(i, 0, Color.BLACK)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = ImageTexture.create_from_image(other)
		var dot: MeshInstance3D = MeshInstance3D.new()
		var square: QuadMesh = QuadMesh.new()
		square.size = Vector2(1, 1)
		square.material = mat
		dot.mesh = square
		dot.position = Vector3(CROP.position.x + i * 3.0, -40.0, CROP.position.z)
		dot.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_baked.add_child(dot)
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--lighttest=off":
			_on = false
	_apply()
	if not OS.get_cmdline_user_args().has("--capture-clean"):
		_make_label()
	print("LIGHTTEST ready: %d meshes cut, %d light images of %d px, %d ms" % [_swaps.size(), ROOMS, source.get_width(), Time.get_ticks_msec() - began])

func _apply() -> void:
	for swap: Dictionary in _swaps:
		if is_instance_valid(swap.node):
			(swap.node as MeshInstance3D).mesh = swap.cut if _on else swap.old
	_baked.visible = _on
	_quiet = SETTLE

## The node's mesh without the triangles whose middle is in one of `crops`, or null
## if it has none there.
func _without(node: MeshInstance3D, crops: Array[AABB]) -> ArrayMesh:
	var at: Transform3D = node.global_transform
	var box: AABB = at * node.get_aabb()
	if not crops.any(func(c: AABB) -> bool: return c.intersects(box)):
		return null
	var made: ArrayMesh = ArrayMesh.new()
	var changed: bool = false
	for s: int in node.mesh.get_surface_count():
		var mat: Material = node.get_active_material(s)
		var arrays: Array = node.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			idx = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		var keep: PackedInt32Array = PackedInt32Array()
		var skip: bool = not node.is_in_group(RoomShading.GROUP) and (arrays[Mesh.ARRAY_NORMAL] == null \
			or (mat is BaseMaterial3D and (mat as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED))
		if skip:
			keep = idx
		else:
			for t: int in range(0, idx.size() - 2, 3):
				var mid: Vector3 = at * ((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0)
				if crops[0].has_point(mid) or crops[1].has_point(mid):
					changed = true
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, mat)
	return made if changed else null

func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_L and _baked != null:
		_on = not _on
		_apply()
		_show()

func _make_label() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 119
	add_child(layer)
	_label = Label.new()
	_label.add_theme_font_override("font", ThemeDB.fallback_font)
	_label.position = Vector2(16, 190)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)

## Frame rates by place and light, so one screenshot carries the whole answer.
func _process(delta: float) -> void:
	if _label == null:
		return
	_quiet = maxf(_quiet - delta, 0.0)
	if not is_instance_valid(_seat):
		for node: Node in get_tree().root.find_children("*", "SubViewport", true, false):
			var seat: SubViewport = node as SubViewport
			if seat.get_camera_3d() != null and seat.get_camera_3d().get_world_3d() == get_world_3d():
				_seat = seat
				RenderingServer.viewport_set_measure_render_time(seat.get_viewport_rid(), true)
				break
	var camera: Camera3D = _seat.get_camera_3d() if is_instance_valid(_seat) else null
	if camera != null and _quiet <= 0.0 and delta < 0.5:
		var here: Vector3 = camera.global_position
		var place: String = "kitchen" if CROP.has_point(here) or crop_b().has_point(here) else "elsewhere"
		var key: String = "%s, %s light" % [place, "NEW" if _on else "OLD"]
		if not _stats.has(key):
			var empty: Array = []
			empty.resize(BUCKETS + 2)
			empty.fill(0.0)
			_stats[key] = empty
		_stats[key][mini(int(delta * 2000.0), BUCKETS - 1)] += 1.0
		_stats[key][BUCKETS] += 1.0
		_stats[key][BUCKETS + 1] += delta
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_show()

func _show() -> void:
	if _label == null:
		return
	var text: String = "LIGHT TEST: %s light is on (press L to swap)\nNow %d FPS, graphics card %.1f ms, %d MB used" % [
		"NEW" if _on else "OLD", roundi(Engine.get_frames_per_second()),
		RenderingServer.viewport_get_measured_render_time_gpu(_seat.get_viewport_rid()) if is_instance_valid(_seat) else 0.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576]
	for key: String in ["kitchen, NEW light", "kitchen, OLD light", "elsewhere, NEW light", "elsewhere, OLD light"]:
		if not _stats.has(key):
			text += "\n%s: not measured yet" % key
			continue
		var all: Array = _stats[key]
		var total: float = all[BUCKETS + 1]
		if total < 1.0:
			continue
		var left: float = all[BUCKETS] * 0.01
		var slow: int = BUCKETS - 1
		while slow > 0 and left > all[slow]:
			left -= all[slow]
			slow -= 1
		text += "\n%s: average %d, dips to %d (%d s)" % [key, roundi(all[BUCKETS] / total), roundi(2000.0 / (slow + 1.0)), roundi(total)]
	_label.text = text
