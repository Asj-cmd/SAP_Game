extends SceneTree
## Tool (PT19-2): per model scene, its surfaces (material, textures, alpha),
## triangles, size, and the triangle counts of the LODs ImporterMesh would make
## of it at runtime (ExteriorBuilder's merged trees use one of those). With
## `--exterior`, the exterior's meshes and their triangles per group.
##   node autobuild/run_tool.mjs model_probe -- res://art/props/x.glb [...] [--exterior]

var _frame: int = 0

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
		quit(0)
	return false

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for path: String in args:
		if path.begins_with("res://"):
			_model(path)
	if args.has("--exterior"):
		_exterior()

func _model(path: String) -> void:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		print("%s: unreadable" % path)
		return
	var made: Node = scene.instantiate()
	var views: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
	if made is MeshInstance3D:
		views.push_front(made)
	for node: Node in views:
		var view: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = view.mesh
		var aabb: AABB = mesh.get_aabb()
		var line: String = "%s [%s] size %.1f x %.1f x %.1f at %s" % [path.get_file(), view.name,
			aabb.size.x, aabb.size.y, aabb.size.z, str(aabb.position)]
		print(line)
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var tris: int = (idx.size() if idx.size() > 0 else verts.size()) / 3
			var mat: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
			var desc: String = "?"
			if mat != null:
				desc = "%s albedo=%s normal=%s transp=%d scissor=%.2f cull=%d" % [mat.resource_name,
					mat.albedo_texture != null, mat.normal_texture != null, mat.transparency,
					mat.alpha_scissor_threshold, mat.cull_mode]
				if mat.emission_enabled:
					desc += " emission=%s op=%d energy=%.2f map=%s" % [mat.emission.to_html(false), mat.emission_operator,
						mat.emission_energy_multiplier, mat.emission_texture != null]
				if mat.albedo_texture != null:
					desc += " %dpx" % mat.albedo_texture.get_width()
			var importer: ImporterMesh = ImporterMesh.new()
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			importer.generate_lods(25.0, 60.0, [])
			var lods: String = ""
			for l: int in importer.get_surface_lod_count(0):
				lods += " %d" % (importer.get_surface_lod_indices(0, l).size() / 3)
			print("   surface %d: %d tris, %s; LODs:%s" % [s, tris, desc, lods])
			if OS.get_cmdline_user_args().has("--slabs"):
				_slabs(verts, aabb)
	made.free()

## PT19-3 (`--slabs`): the model cut into ten slabs across x: per slab, how many
## vertices and their depth (z) and height (y) range, to find a door's handle
## (deep, mid-height) and a frame (tall, full height at both ends).
func _slabs(verts: PackedVector3Array, aabb: AABB) -> void:
	for i: int in 10:
		var x0: float = aabb.position.x + aabb.size.x * i / 10.0
		var x1: float = x0 + aabb.size.x / 10.0
		var count: int = 0
		var lo: Vector3 = Vector3.INF
		var hi: Vector3 = -Vector3.INF
		for v: Vector3 in verts:
			if v.x >= x0 and v.x < x1 + 0.001:
				count += 1
				lo = lo.min(v)
				hi = hi.max(v)
		print("     x %.0f..%.0f: %d verts, y %.0f..%.0f, z %.1f..%.1f" % [x0, x1, count, lo.y, hi.y,
			lo.z, hi.z])
	var xs: Dictionary[int, int] = {}
	var ys: Dictionary[int, int] = {}
	for v: Vector3 in verts:
		xs[roundi(v.x)] = xs.get(roundi(v.x), 0) + 1
		ys[roundi(v.y)] = ys.get(roundi(v.y), 0) + 1
	var xk: Array[int] = xs.keys()
	xk.sort()
	var yk: Array[int] = ys.keys()
	yk.sort()
	print("     x values: %s" % str(xk))
	print("     y values: %s" % str(yk))
	# A map, top row first: per cell (24 across x, 12 up y) the vertices' depth
	# span in cm (z max - z min, 9 = 9 or more), '.' = no vertex.
	for row: int in 12:
		var y1: float = aabb.end.y - aabb.size.y * row / 12.0
		var y0: float = y1 - aabb.size.y / 12.0
		var line: String = "     "
		for col: int in 24:
			var x0: float = aabb.position.x + aabb.size.x * col / 24.0
			var x1: float = x0 + aabb.size.x / 24.0
			var zlo: float = INF
			var zhi: float = -INF
			for v: Vector3 in verts:
				if v.x >= x0 and v.x <= x1 and v.y >= y0 and v.y <= y1:
					zlo = minf(zlo, v.z)
					zhi = maxf(zhi, v.z)
			line += "." if zlo == INF else str(mini(int(zhi - zlo), 9))
		print(line)

func _exterior() -> void:
	var level: MatchLevel = MatchLevel.new()
	var blockers: Array[AABB] = level.collision.blockers
	var ground: AABB = WorldBackdrop.widest_blocker(blockers)
	var started: int = Time.get_ticks_msec()
	var parts: Array[Node3D] = ExteriorBuilder.build(level, ArtTheme.current(), ground.end.y)
	print("exterior built in %d ms" % (Time.get_ticks_msec() - started))
	var total: int = 0
	var trees: int = 0
	for part: Node3D in parts:
		var view: MeshInstance3D = part as MeshInstance3D
		if view == null or view.mesh == null:
			print("  %s (not a mesh)" % part.name)
			continue
		var tris: int = 0
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			tris += ((idx as PackedInt32Array).size() if idx != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		total += tris
		if String(part.name).begins_with("exterior_trees_"):
			trees += tris
		print("  %s: %d surfaces, %d tris" % [part.name, view.mesh.get_surface_count(), tris])
		part.free()
	print("exterior total %d tris, trees %d" % [total, trees])
