extends SceneTree
## PT21-1 scratch: per mesh node, triangle area by facing direction (+x -x +y -y +z -z)
## with the 3D box and UV box of each direction group. Finds a model's front and a
## screen's UV rect without a picture.
##   node autobuild/run_tool.mjs face_probe -- --src=<abs .glb> [--node=<part of path>]

const DIRS: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const NAMES: Array[String] = ["+x", "-x", "+y", "-y", "+z", "-z"]
var _detail: String = ""

func _initialize() -> void:
	var opts: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		var eq: int = arg.find("=")
		if arg.begins_with("--") and eq > 0:
			opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(opts.get("src", ""), state) != OK:
		print("cannot read")
		quit(1)
		return
	_detail = opts.get("detail", "")
	var scene: Node = doc.generate_scene(state)
	_walk(scene, Transform3D.IDENTITY, "", opts.get("node", ""))
	scene.free()
	quit(0)

func _walk(node: Node, above: Transform3D, path: String, only: String) -> void:
	var here: Transform3D = above
	if node is Node3D:
		here = above * (node as Node3D).transform
	var p: String = "%s/%s" % [path, node.name]
	var mesh: Mesh = null
	if node is ImporterMeshInstance3D and (node as ImporterMeshInstance3D).mesh != null:
		mesh = (node as ImporterMeshInstance3D).mesh.get_mesh()
	elif node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	if mesh != null and (only == "" or p.contains(only)):
		_report(mesh, here, p)
	for child: Node in node.get_children():
		_walk(child, here, p, only)

func _report(mesh: Mesh, placed: Transform3D, path: String) -> void:
	print("== %s" % path.right(90))
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i: int in verts.size():
				idx.append(i)
		var area: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var boxes: Array[AABB] = [AABB(), AABB(), AABB(), AABB(), AABB(), AABB()]
		var uvlo: Array[Vector2] = []
		var uvhi: Array[Vector2] = []
		var seen: Array[bool] = [false, false, false, false, false, false]
		for d: int in 6:
			uvlo.append(Vector2(INF, INF))
			uvhi.append(Vector2(-INF, -INF))
		for t: int in idx.size() / 3:
			var a: Vector3 = placed * verts[idx[t * 3]]
			var b: Vector3 = placed * verts[idx[t * 3 + 1]]
			var c: Vector3 = placed * verts[idx[t * 3 + 2]]
			var n: Vector3 = (b - a).cross(c - a)
			var size: float = n.length() * 0.5
			if size <= 0.0:
				continue
			n = n.normalized()
			var best: int = 0
			for d: int in 6:
				if n.dot(DIRS[d]) > n.dot(DIRS[best]):
					best = d
			# Godot's front faces wind clockwise: the cross product points INTO the face.
			best = best ^ 1
			if NAMES[best] == _detail and uvs.size() == verts.size():
				print("    tri %s %s %s  uv %s %s %s  area %.4f" % [_v(a), _v(b), _v(c), uvs[idx[t * 3]], uvs[idx[t * 3 + 1]], uvs[idx[t * 3 + 2]], size])
			area[best] += size
			if not seen[best]:
				boxes[best] = AABB(a, Vector3.ZERO)
				seen[best] = true
			boxes[best] = boxes[best].expand(a).expand(b).expand(c)
			if uvs.size() == verts.size():
				for k: int in 3:
					var uv: Vector2 = uvs[idx[t * 3 + k]]
					uvlo[best] = uvlo[best].min(uv)
					uvhi[best] = uvhi[best].max(uv)
		for d: int in 6:
			if seen[d]:
				print("  s%d %s area %8.4f  box %s..%s  uv %s..%s" % [s, NAMES[d], area[d], _v(boxes[d].position), _v(boxes[d].end), uvlo[d], uvhi[d]])

func _v(v: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [v.x, v.y, v.z]
