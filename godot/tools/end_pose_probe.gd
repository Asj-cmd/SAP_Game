extends SceneTree
## PT14-3: the drawn extents of the end-sequence bodies, measured. Each member
## (slots 0-3, team_a) is posed in a clip at a time (FigureAnimation.pose) and
## its mesh skinned on the CPU; prints, in the holder's space (feet at the
## origin, facing +Z), the vertices' box, the pelvis and head joints, and the
## lowest vertex's (x, z). A measuring tool, not a gate.
##   node autobuild/run_tool.mjs end_pose_probe [-- --rows=dad:angel@0,...]

const ROWS: Array[String] = [
	"dad:idle@0", "dad:jog@0.2", "dad:jump_air@0", "dad:angel@0", "dad:angel@0.4", "dad:angel@0.8",
	"dad:angel@1.2", "mom:feed@0", "mom:feed@0.2", "mom:feed@0.667", "younger_boy:sledge@0",
	"younger_boy:sit@0", "younger_boy:idle@0", "younger_boy:crouch_idle@0",
]

var _frame: int = 0
var _posed: Array[Dictionary] = []
## `--bands=xhalf:z0:z1;...`: per band, the lowest vertex with |x| <= xhalf and
## z0 <= z <= z1 (holder space).
var _bands: Array[Vector3] = []
var _band_points: Array[Array] = []

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_build()
		return false
	if _frame == 3:
		if OS.get_cmdline_user_args().has("--footprints"):
			for box: Dictionary in EndSet.footprints(EndSet.Kind.LUXURY):
				print("footprint %s" % box)
		for row: Dictionary in _posed:
			_report(row)
		return true
	return false

func _build() -> void:
	var theme: ArtTheme = ArtTheme.current()
	var rows: Array[String] = ROWS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rows="):
			rows.assign(arg.substr(7).split(","))
		if arg.begins_with("--bands="):
			for band: String in arg.substr(8).split(";"):
				var n: PackedStringArray = band.split(":")
				_bands.append(Vector3(float(n[0]), float(n[1]), float(n[2])))
	var x: float = 0.0
	# PT14-4: `--pitch=deg` tips every body about its side axis at the feet
	# (negative: leaning back), as EndSet does with the sledging son.
	var pitch: float = 0.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--pitch="):
			pitch = float(arg.substr(8))
	for spec: String in rows:
		var who_clip: PackedStringArray = spec.split(":")
		var clip_at: PackedStringArray = who_clip[1].split("@")
		var who: FamilyMember = null
		for member: FamilyMember in theme.family:
			if member.id == who_clip[0]:
				who = member
		if who == null:
			print("no member %s" % who_clip[0])
			continue
		var art: Node3D = theme.member_scene(who).instantiate() as Node3D
		theme.shape_figure(art, who)
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(x, 0.0, 0.0)
		x += 400.0
		holder.add_child(art)
		art.rotation_degrees.x = pitch
		root.add_child(holder)
		if not FigureAnimation.pose(art, StringName(clip_at[0]), float(clip_at[1])):
			print("no clip %s" % clip_at[0])
		_posed.append({"spec": spec, "art": art, "holder": holder,
			"height": minf(who.height, theme.figure_height)})

## Per body part (by each vertex's heaviest bone: arms = clavicle down, legs =
## thigh down, else torso incl. head), its box in holder space.
func _parts(art: Node3D, bones: Skeleton3D, to_holder: Transform3D, spec: String) -> void:
	var boxes: Dictionary[String, AABB] = {}
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = found as MeshInstance3D
		if view.mesh == null or view.skin == null:
			continue
		var skin: Skin = view.skin
		var mats: Array[Transform3D] = []
		var part_of: Array[String] = []
		for i: int in skin.get_bind_count():
			var b: int = skin.get_bind_bone(i)
			if b < 0:
				b = bones.find_bone(skin.get_bind_name(i))
			mats.append(to_holder * bones.global_transform * bones.get_bone_global_pose(b) * skin.get_bind_pose(i))
			var part: String = "torso"
			var walk: int = b
			while walk >= 0:
				var n: String = bones.get_bone_name(walk)
				if n.begins_with("clavicle") or n.begins_with("upperarm"):
					part = "arm_" + n.right(1)
					break
				if n.begins_with("thigh"):
					part = "legs"
					break
				walk = bones.get_bone_parent(walk)
			part_of.append(part)
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = ix.size() / maxi(verts.size(), 1)
			for v: int in verts.size():
				var p: Vector3 = Vector3.ZERO
				var best: float = -1.0
				var part: String = "torso"
				for k: int in per:
					var weight: float = w[v * per + k]
					if weight > 0.0:
						p += (mats[ix[v * per + k]] * verts[v]) * weight
					if weight > best:
						best = weight
						part = part_of[ix[v * per + k]]
				if not _bands.is_empty():
					_band_points.append([p, part])
				if boxes.has(part):
					boxes[part] = boxes[part].expand(p)
				else:
					boxes[part] = AABB(p, Vector3.ZERO)
	for band: Vector3 in _bands:
		var low: float = INF
		var low_part: String = ""
		for entry: Array in _band_points:
			var p: Vector3 = entry[0]
			if absf(p.x) <= band.x and p.z >= band.y and p.z <= band.z and p.y < low:
				low = p.y
				low_part = entry[1]
		print("   %-22s band |x|<=%.0f z %.0f..%.0f lowest %.1f (%s)" % [spec, band.x, band.y, band.z, low, low_part])
	_band_points.clear()
	for part: String in ["torso", "legs", "arm_l", "arm_r"]:
		if boxes.has(part):
			var b: AABB = boxes[part]
			print("   %-22s %-6s x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f" % [spec, part, b.position.x, b.end.x,
				b.position.y, b.end.y, b.position.z, b.end.z])

func _report(row: Dictionary) -> void:
	var art: Node3D = row["art"]
	var holder: Node3D = row["holder"]
	var bones: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var to_holder: Transform3D = holder.global_transform.affine_inverse()
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = -low
	var lowest: Vector3 = Vector3(0, INF, 0)
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = found as MeshInstance3D
		if view.mesh == null or view.skin == null:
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
				low = low.min(p)
				high = high.max(p)
				if p.y < lowest.y:
					lowest = p
	_parts(art, bones, to_holder, row["spec"])
	var joint: Callable = func(name: String) -> Vector3:
		return to_holder * bones.global_transform * bones.get_bone_global_pose(bones.find_bone(name)).origin
	var h: float = row["height"]
	print("%-26s h %.0f  box x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f  pelvis %s  head %s  lowest at (%.1f, %.1f)  hands %s %s  balls %s %s" % [
		row["spec"], h, low.x, high.x, low.y, high.y, low.z, high.z, (joint.call("pelvis") as Vector3).snappedf(0.1),
		(joint.call("Head") as Vector3).snappedf(0.1), lowest.x, lowest.z,
		(joint.call("hand_l") as Vector3).snappedf(0.1), (joint.call("hand_r") as Vector3).snappedf(0.1),
		(joint.call("ball_l") as Vector3).snappedf(0.1), (joint.call("ball_r") as Vector3).snappedf(0.1)])
