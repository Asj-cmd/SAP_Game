extends SceneTree
## PT29-1: packs a finished room (tools/rooms/finish.py's arrays) into one mesh.
##
##   godot --headless --path godot --script res://tools/pack_room.gd -- <work folder> living
##
## Its images must be in art/rooms and imported first.

## All the worked-out light, brighter or darker without baking again.
const EXPOSURE: float = 1.5

## An outside surface (tools/rooms/house.py) is lit by the game's own sun: name ->
## roughness, specular. Its picture's normal image is <picture>_n when there is one.
const FINISH: Dictionary[String, Vector2] = {
	"paint": Vector2(0.7, 0.3), "glass": Vector2(0.08, 0.9), "door": Vector2(0.45, 0.5),
	"siding": Vector2(0.75, 0.3), "shingle": Vector2(0.95, 0.15),
}

func _outside(g: Dictionary) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.resource_name = g["name"]
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	var finish: Vector2 = FINISH.get(g["name"], Vector2(0.9, 0.2))
	look.roughness = finish.x
	look.metallic_specular = finish.y
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if g["name"] == "glow":
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if g["tex"] != "":
		var path: String = g["tex"] if String(g["tex"]).begins_with("res://") else "res://art/rooms/%s.png" % g["tex"]
		look.albedo_texture = load(path)
		var bumps: String = path.get_basename() + "_n.png"
		if ResourceLoader.exists(bumps):
			look.normal_enabled = true
			look.normal_texture = load(bumps)
	return look

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var base: String = args[0].path_join(args[1])
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var blob: PackedByteArray = FileAccess.get_file_as_bytes(base + ".bin")
	var shader: Shader = load("res://game/art/baked_room.gdshader")
	var lit: String = "res://art/rooms/%s_light.png" % args[1]
	var light: Texture2D = load(lit) if ResourceLoader.exists(lit) else null
	var made: ImporterMesh = ImporterMesh.new()
	for g: Dictionary in info["groups"]:
		var part: Callable = func(key: String) -> PackedByteArray:
			return blob.slice(int(g[key][0]), int(g[key][0]) + int(g[key][1]))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.call("pos").to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = part.call("nor").to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = part.call("uv").to_vector2_array()
		arrays[Mesh.ARRAY_COLOR] = part.call("col").to_color_array()
		arrays[Mesh.ARRAY_INDEX] = part.call("idx").to_int32_array()
		if g["kind"] == "X":
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _outside(g), g["name"])
			continue
		var flags: int = 0
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = shader
		look.resource_name = g["name"]
		if g["kind"] == "L":
			arrays[Mesh.ARRAY_TEX_UV2] = part.call("uv2").to_vector2_array()
			look.set_shader_parameter("light_map", light)
			look.set_shader_parameter("light_max", info["lmax"])
		else:
			arrays[Mesh.ARRAY_CUSTOM0] = part.call("lit").to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			look.set_shader_parameter("from_image", false)
			# Lamp shades and window panes shine by themselves.
			look.set_shader_parameter("light_max", info["vmax"] if g["kind"] == "V" else 2.6)
		look.set_shader_parameter("exposure", EXPOSURE if g["kind"] != "G" else 1.0)
		if g["tex"] != "":
			look.set_shader_parameter("colour_map", load(
				g["tex"] if String(g["tex"]).begins_with("res://") else "res://art/rooms/%s.png" % g["tex"]))
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, look, g["name"], flags)
	made.generate_lods(60.0, 60.0, [])
	var mesh: ArrayMesh = made.get_mesh()
	var path: String = "res://art/rooms/%s.res" % args[1]
	var wrote: int = ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s, %d surfaces" % [path, error_string(wrote), mesh.get_surface_count()])
	quit(0 if wrote == OK else 1)
