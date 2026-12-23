extends SceneTree
## Tool (PT24-2): writes the material library's files, `res://art/materials/
## <name>.tres` (and `<name>_world.tres` for big textured ones), from
## `MaterialLibrary.SPECS`. Rerun after editing the table.
##   node autobuild/run_tool.mjs make_material_library

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MaterialLibrary.DIR))
	var count: int = 0
	for name: StringName in MaterialLibrary.names():
		for world: bool in [false, true]:
			if world and not MaterialLibrary.has_world(name):
				continue
			var made: StandardMaterial3D = MaterialLibrary.build(name, world)
			var at: String = MaterialLibrary.path(name, world)
			var err: Error = ResourceSaver.save(made, at)
			count += 1
			print("%-28s %-6s %5.0f px/m  %s" % [made.resource_name, MaterialLibrary.kind(name),
				MaterialLibrary.texels_per_m(name), "ok" if err == OK else "error %d" % err])
	print("%d files" % count)
	quit(0)
