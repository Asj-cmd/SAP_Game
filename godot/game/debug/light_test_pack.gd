extends SceneTree
## LIGHTING TEST: packs Blender's result (arrays) into art/lighttest/kitchen.res.
## godot --headless --path godot --script res://game/debug/light_test_pack.gd -- <base path>
func _init() -> void:
	var base: String = OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var blob: PackedByteArray = FileAccess.get_file_as_bytes(base + ".bin")
	var shader: Shader = load("res://game/art/light_test.gdshader")
	var light: Texture2D = load("res://art/lighttest/kitchen_light.png")
	var made: ImporterMesh = ImporterMesh.new()
	for g: Dictionary in info.groups:
		var part: Callable = func(k: String) -> PackedByteArray: return blob.slice(int(g[k][0]), int(g[k][0]) + int(g[k][1]))
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = part.call("pos").to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = part.call("nor").to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = part.call("uv").to_vector2_array()
		a[Mesh.ARRAY_COLOR] = part.call("col").to_color_array()
		a[Mesh.ARRAY_INDEX] = part.call("idx").to_int32_array()
		var flags: int = 0
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader
		m.resource_name = g.mat
		if g.kind == "L":
			a[Mesh.ARRAY_TEX_UV2] = part.call("uv2").to_vector2_array()
			m.set_shader_parameter("light_map", light)
			m.set_shader_parameter("light_max", info.lmax)
		else:
			a[Mesh.ARRAY_CUSTOM0] = part.call("lit").to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			m.set_shader_parameter("from_image", false)
			m.set_shader_parameter("light_max", info.vmax)
		if g.tex != "":
			m.set_shader_parameter("colour_map", load(g.tex))
		var c: Color = Color(g.albedo[0], g.albedo[1], g.albedo[2]).srgb_to_linear()
		m.set_shader_parameter("tint", Vector4(c.r, c.g, c.b, 1.0))
		m.set_shader_parameter("triplanar", g.tri)
		m.set_shader_parameter("uv_scale", Vector3(g.scale[0], g.scale[1], g.scale[2]))
		m.set_shader_parameter("uv_offset", Vector3(g.offset1[0], g.offset1[1], g.offset1[2]))
		m.set_shader_parameter("scissor", int(g.transparency) == 2)
		if g.mat == "plaster":
			m.set_shader_parameter("detail", 0.12)
			m.set_shader_parameter("plain", Vector3(0.78, 0.73, 0.63))
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m, g.mat, flags)
	made.generate_lods(60.0, 60.0, [])
	var mesh: ArrayMesh = made.get_mesh()
	print("pack: %d surfaces, save %s" % [mesh.get_surface_count(), error_string(ResourceSaver.save(mesh, "res://art/lighttest/kitchen.res", ResourceSaver.FLAG_COMPRESS))])
	quit()
