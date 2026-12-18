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
			var importer: ImporterMesh = ImporterMesh.new()
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			importer.generate_lods(25.0, 60.0, [])
			var lods: String = ""
			for l: int in importer.get_surface_lod_count(0):
				lods += " %d" % (importer.get_surface_lod_indices(0, l).size() / 3)
			print("   surface %d: %d tris, %s; LODs:%s" % [s, tris, desc, lods])
	made.free()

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
