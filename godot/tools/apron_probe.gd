extends SceneTree
## PT11-2: does mom's dress poke through her apron? Mom drawn as in play (the
## theme's bone scales), posed in a few clips, every vertex skinned on the CPU.
## For each clip: how many dress corners lie in front of the apron's face (inside
## a face triangle's outline, along its normal) and by how much; and how far the
## face stands off the dress at most. A measuring tool, not a gate.
##   node autobuild/run_tool.mjs apron_probe

const CLIPS: Array = [["idle", 0.0], ["walk", 0.2], ["walk", 0.45], ["walk", 0.7], ["jog", 0.2],
	["jog", 0.45], ["jog", 0.7], ["carry_jog", 0.3], ["crouch_walk", 0.3], ["jump_start", 0.2]]
const APRON: Color = Color8(232, 226, 210)
const DRESS: Color = Color8(160, 174, 190)

var _frame: int = 0
var _art: Node3D
var _clip: int = 0

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var theme: ArtTheme = ArtTheme.current()
		for who: FamilyMember in theme.family:
			if who.id == &"mom":
				_art = theme.member_scene(who).instantiate() as Node3D
				theme.shape_figure(_art, who)
				root.add_child(_art)
		return false
	if _frame % 2 == 0:
		if _clip >= CLIPS.size():
			return true
		var c: Array = CLIPS[_clip]
		if not FigureAnimation.pose(_art, StringName(c[0]), float(c[1])):
			print("%-12s %.2f  no clip" % [c[0], c[1]])
			_clip += 1
		return false
	_measure(CLIPS[_clip])
	_clip += 1
	return false

func _measure(c: Array) -> void:
	var bones: Skeleton3D = _art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var view: MeshInstance3D = _art.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var skin: Skin = view.skin
	var bind_bone: PackedInt32Array = []
	for i: int in skin.get_bind_count():
		var b: int = skin.get_bind_bone(i)
		bind_bone.append(b if b >= 0 else bones.find_bone(skin.get_bind_name(i)))
	var u: float = 100.0 if view.mesh.get_aabb().size.y < 10.0 else 1.0  # cm per mesh unit
	var apron_tris: Array[PackedVector3Array] = []
	var dress_pts: PackedVector3Array = []
	var dress_bind: PackedVector3Array = []
	for s: int in view.mesh.get_surface_count():
		var arrays: Array = view.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var bone_ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var bone_w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bone_ix.size() / maxi(verts.size(), 1)
		var posed: PackedVector3Array = []
		for v: int in verts.size():
			var p: Vector3 = Vector3.ZERO
			for k: int in per:
				var w: float = bone_w[v * per + k]
				if w <= 0.0:
					continue
				var bi: int = bone_ix[v * per + k]
				p += (bones.get_bone_global_pose(bind_bone[bi]) * skin.get_bind_pose(bi) * verts[v]) * w
			posed.append(p * u)
		if cols.is_empty():
			print("no vertex colours on surface %d" % s)
			continue
		for t: int in range(0, ix.size(), 3):
			var a: int = ix[t]
			if _near(cols[a], APRON) and _near(cols[ix[t + 1]], APRON) and _near(cols[ix[t + 2]], APRON):
				# Face triangles only: the bind-pose normal points forward (+z) and
				# they lie below the neck straps.
				var bn: Vector3 = (verts[ix[t + 2]] - verts[a]).cross(verts[ix[t + 1]] - verts[a])
				if bn.normalized().z > 0.5 and verts[a].y * u < 130.0:
					apron_tris.append(PackedVector3Array([posed[a], posed[ix[t + 1]], posed[ix[t + 2]]]))
		for v: int in verts.size():
			# The dress in any paint (shirt or trim), not the apron, skin or hair.
			if not _near(cols[v], APRON) and not _near(cols[v], Color.WHITE) and not _near(cols[v], Color8(122, 86, 58)) \
					and not _near(cols[v], Color8(214, 190, 120)):
				dress_pts.append(posed[v])
				dress_bind.append(verts[v] * u)
	var poke_n: int = 0
	var poke_max: float = 0.0
	var poke_at: Vector3 = Vector3.ZERO
	var worst_bind: Vector3 = Vector3.ZERO
	for di: int in dress_pts.size():
		var p: Vector3 = dress_pts[di]
		var worst: float = 0.0
		for tri: PackedVector3Array in apron_tris:
			var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			var d: float = (p - tri[0]).dot(n)
			if d <= 0.0 or d > 8.0:
				continue
			var q: Vector3 = p - n * d
			if _inside(q, tri, n):
				worst = maxf(worst, d)
		if worst > 0.05:
			poke_n += 1
			if worst > poke_max:
				poke_max = worst
				poke_at = p
				worst_bind = dress_bind[di]
	print("%-12s %.2f  face tris %d  dress corners %d  in front of the apron %d  worst %.1f cm at y %.1f (bind %s)" % [
		c[0], c[1], apron_tris.size(), dress_pts.size(), poke_n, poke_max, poke_at.y, worst_bind.snappedf(0.1)])

func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03

func _inside(q: Vector3, tri: PackedVector3Array, n: Vector3) -> bool:
	var sign_seen: float = 0.0
	for k: int in 3:
		var e: Vector3 = tri[(k + 1) % 3] - tri[k]
		var s: float = e.cross(q - tri[k]).dot(n)
		if s * sign_seen < 0.0:
			return false
		if s != 0.0:
			sign_seen = s
	return true
