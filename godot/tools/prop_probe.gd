extends SceneTree
## Tool (PT18-8): for each prop scene, its bounds, triangles, surfaces, and the
## upward-facing area by height (the walkable tops), so a fit can use the right
## top. node autobuild/run_tool.mjs prop_probe -- res://art/props/x.glb [...]

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	for path: String in args:
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			print("%s: unreadable" % path)
			continue
		var made: Node3D = scene.instantiate() as Node3D
		var rows: Array = []
		_walk(made, Transform3D.IDENTITY, rows)
		var lo: Vector3 = Vector3(INF, INF, INF)
		var hi: Vector3 = -lo
		var tris: int = 0
		var up: Dictionary = {}
		var names: Array[String] = []
		for row: Array in rows:
			var mesh: Mesh = row[0]
			var at: Transform3D = row[1]
			for s: int in mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(s)
				var mat: Material = mesh.surface_get_material(s)
				names.append(mat.resource_name if mat != null else "?")
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				for p: Vector3 in v:
					var w: Vector3 = at * p
					lo = lo.min(w)
					hi = hi.max(w)
				var count: int = idx.size() if idx.size() > 0 else v.size()
				tris += count / 3
				for t: int in range(0, count, 3):
					var a: Vector3 = at * v[idx[t] if idx.size() > 0 else t]
					var b: Vector3 = at * v[idx[t + 1] if idx.size() > 0 else t + 1]
					var c: Vector3 = at * v[idx[t + 2] if idx.size() > 0 else t + 2]
					var n: Vector3 = (b - a).cross(c - a)
					var area: float = n.length() * 0.5
					if area <= 0.0 or absf(n.normalized().y) < 0.9:
						continue
					var key: int = int(round((a.y + b.y + c.y) / 3.0 / 2.0)) * 2
					up[key] = float(up.get(key, 0.0)) + area
		var size: Vector3 = hi - lo
		print("%s: size %.1f x %.1f x %.1f  from %s  tris %d  surfaces %s" % [path.get_file(), size.x, size.y, size.z, str(lo), tris, str(names)])
		var keys: Array = up.keys()
		keys.sort()
		var foot: float = size.x * size.z
		var line: String = "   flat area by y (share of footprint):"
		for k: int in keys:
			var share: float = float(up[k]) / maxf(foot, 1.0)
			if share >= 0.05:
				line += " %d:%.2f" % [k, share]
		print(line)
		made.free()
	quit(0)

func _walk(node: Node, at: Transform3D, rows: Array) -> void:
	var here: Transform3D = at
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = at * spatial.transform
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null:
		rows.append([view.mesh, here])
	for child: Node in node.get_children():
		_walk(child, here, rows)
