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
	# PT19-7 (`--joints=bone,bone`): those joints in holder space.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--joints="):
			for bone: String in arg.substr(9).split(","):
				var b: int = bones.find_bone(bone)
				if b >= 0:
					print("   %-22s joint %-12s %s" % [spec, bone, to_holder * bones.global_transform
						* bones.get_bone_global_pose(b).origin])
	for part: String in ["torso", "legs", "arm_l", "arm_r"]:
		if boxes.has(part):
			var b: AABB = boxes[part]
			print("   %-22s %-6s x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f" % [spec, part, b.position.x, b.end.x,
				b.position.y, b.end.y, b.position.z, b.end.z])

## PT19-5 (`--face-gap`): each hand's nearest approach to the head's drawn
## shell, as the ending's clip audit measures it (EndClipProbe), and where the
## hand's middle and the head's front are (holder space).
func _face_gap(art: Node3D, to_holder: Transform3D, spec: String) -> void:
	var body: Dictionary = ClipGeometry.solids(ClipGeometry.skinned_parts(art, to_holder), 5.0)
	if not body.has("head"):
		print("   %-22s no head part" % spec)
		return
	var head: PackedVector3Array = body["head"]["tris"]
	var box: AABB = body["head"]["box"]
	if OS.get_cmdline_user_args().has("--face-gap-debug"):
		var far: Vector3 = Vector3.ZERO
		for p: Vector3 in head:
			if p.z < far.z:
				far = p
		print("   head tris %d, farthest back corner %s" % [head.size() / 3, far])
		var bins: Dictionary = {}
		for p: Vector3 in head:
			var key: String = "z%d y%d" % [int(floor(p.z / 10.0)) * 10, int(floor(p.y / 10.0)) * 10]
			bins[key] = int(bins.get(key, 0)) + 1
		print("   head corners by 10 cm cell: %s" % bins)
		# The face's profile down the midline: per 2 cm of height, the frontmost z.
		var mid_x: float = 0.0
		var count: int = 0
		for p: Vector3 in head:
			if p.y > box.end.y - 4.0:
				mid_x += p.x
				count += 1
		mid_x /= maxf(count, 1)
		var front: Dictionary = {}
		for p: Vector3 in head:
			if absf(p.x - mid_x) < 2.5:
				var yk: int = int(floor(p.y / 2.0)) * 2
				front[yk] = maxf(float(front.get(yk, -INF)), p.z)
		var ys: Array = front.keys()
		ys.sort()
		var line: String = ""
		for yk: int in ys:
			line += " y%d:z%.1f" % [yk, float(front[yk])]
		print("   head midline x %.1f, front profile%s" % [mid_x, line])
		var bones: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for name: String in ["upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r", "Head"]:
			print("   joint %s %s" % [name, (to_holder * bones.global_transform
				* bones.get_bone_global_pose(bones.find_bone(name)).origin).snappedf(0.1)])
		for k: int in range(0, head.size(), 3):
			var tri_box: AABB = AABB(head[k], Vector3.ZERO).expand(head[k + 1]).expand(head[k + 2])
			if tri_box.get_longest_axis_size() > 15.0:
				print("   long head tri %s" % tri_box)
	for side: String in ["hand_l", "hand_r"]:
		if not body.has(side):
			continue
		var best: float = INF
		var at: Vector3 = Vector3.ZERO
		var mid: Vector3 = Vector3.ZERO
		var points: PackedVector3Array = ClipGeometry.samples(body[side]["tris"], 1.0)
		var outward: float = EndClipProbe.outward_of(head)
		for p: Vector3 in points:
			mid += p
			var d: float = EndClipProbe.face_distance(p, head, 30.0, outward)
			if d < best:
				best = d
				at = p
		mid /= maxf(points.size(), 1)
		# PT19-5: the hand's middle and nearest point in the head's own upright
		# frame (x out to the body's left, y up the face, z out of the face; cm
		# from the Head joint), as build_figure_anims' SOB_FACE is set.
		var skel: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var hb: int = skel.find_bone("Head")
		var head_at: Transform3D = to_holder * skel.global_transform * skel.get_bone_global_pose(hb)
		var rest_at: Basis = (to_holder * skel.global_transform * skel.get_bone_global_rest(hb)).basis
		var frame: Basis = head_at.basis.orthonormalized() * rest_at.orthonormalized().inverse()
		if side == "hand_l" and OS.get_cmdline_user_args().has("--face-profile"):
			# The face's front in that frame: per 2 cm up, the frontmost z within
			# 4 cm of x = -1.5 and of x = +-6.
			for lane: float in [-7.5, -1.5, 4.5]:
				var prof: Dictionary = {}
				for p: Vector3 in head:
					var q: Vector3 = frame.inverse() * (p - head_at.origin)
					if absf(q.x - lane) < 2.0:
						var yk: int = int(floor(q.y / 2.0)) * 2
						prof[yk] = maxf(float(prof.get(yk, -INF)), q.z)
				var ys: Array = prof.keys()
				ys.sort()
				var line: String = ""
				for yk: int in ys:
					line += " %d:%.0f" % [yk, float(prof[yk])]
				print("   face x %.1f:%s" % [lane, line])
		print("   %-22s %s in head frame: middle %s, nearest %s" % [spec, side,
			(frame.inverse() * (mid - head_at.origin)).snappedf(0.1), (frame.inverse() * (at - head_at.origin)).snappedf(0.1)])
		print("   %-22s %s gap %.1f cm at %s, hand middle %s, head box %s..%s" % [spec, side, best,
			at.snappedf(0.1), mid.snappedf(0.1), box.position.snappedf(0.1), box.end.snappedf(0.1)])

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
	if OS.get_cmdline_user_args().has("--face-gap"):
		_face_gap(art, to_holder, row["spec"])
	var joint: Callable = func(name: String) -> Vector3:
		return to_holder * bones.global_transform * bones.get_bone_global_pose(bones.find_bone(name)).origin
	var h: float = row["height"]
	print("%-26s h %.0f  box x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f  pelvis %s  head %s  lowest at (%.1f, %.1f)  hands %s %s  balls %s %s" % [
		row["spec"], h, low.x, high.x, low.y, high.y, low.z, high.z, (joint.call("pelvis") as Vector3).snappedf(0.1),
		(joint.call("Head") as Vector3).snappedf(0.1), lowest.x, lowest.z,
		(joint.call("hand_l") as Vector3).snappedf(0.1), (joint.call("hand_r") as Vector3).snappedf(0.1),
		(joint.call("ball_l") as Vector3).snappedf(0.1), (joint.call("ball_r") as Vector3).snappedf(0.1)])
