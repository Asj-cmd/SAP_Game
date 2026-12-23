class_name MaterialLibrary
extends RefCounted
## PT24-2: the shared material library (LOOK.md L4, L5, L7). One table names
## every library material: its texture, its grade (an sRGB tint over the
## texture's own mean, so the product sits on a LOOK.md palette colour), its
## roughness and metal, its kind (`big` surfaces at 256 px/m, `prop` at 512) and
## how far one copy of its image spans in the world.
##
## The materials themselves are files, `res://art/materials/<name>.tres`, written
## from this table by `tools/make_material_library.gd`
## (`node autobuild/run_tool.mjs make_material_library`); the theme points at the
## files. A big textured material also has `<name>_world.tres`: the same, but
## world-triplanar, for meshes without world-unit UVs (the shell and the
## exterior already write UVs as world positions in cm, ShellBuilder).
##
## Textures marked `_x2` are graded 2x2 copies (`tools/make_library_textures.gd`):
## each pattern repeat at half the pixels, so the image spans twice the old tile
## and the bricks, boards and tiles keep their size inside L5's range.
##
## The style gate (PT24-4) asks `is_library(material)`.

const DIR: String = "res://art/materials/"
const TEX: String = "res://art/textures/"

## name -> spec. Keys: tex, nor (paths, "" for none), nor_scale, tint (sRGB),
## rough, metal, spec (metallic_specular; -1 the default), span (cm one image
## covers; 0 untextured), kind (&"big" / &"prop"), vc (vertex colour as albedo:
## the shell's wall shading), extra (&"grass" the lawn's patches, &"" none).
const SPECS: Dictionary[StringName, Dictionary] = {
	# --- Big surfaces (planar on world-unit UVs; `_world` triplanar) ---
	&"oak_floor": {"tex": TEX + "library/oak_floor_x2.jpg", "tint": Color(0.904, 0.798, 0.698),
		"rough": 0.45, "span": 340.0, "kind": &"big"},
	&"plaster": {"tex": TEX + "library/plaster_x2.jpg", "tint": Color(1.284, 1.305, 1.23),
		"rough": 0.9, "span": 400.0, "kind": &"big", "vc": true},
	&"brick": {"tex": TEX + "library/brick_x2.jpg", "tint": Color(0.86, 0.88, 0.92),
		"rough": 0.85, "span": 290.0, "kind": &"big"},
	&"pale_stone_tile": {"tex": TEX + "library/pale_stone_tile_x2.png",
		"nor": TEX + "library/pale_stone_tile_nor_x2.png", "nor_scale": 0.6,
		"tint": Color(1.054, 1.018, 0.955), "rough": 0.35, "span": 320.0, "kind": &"big"},
	&"white_stone_worktop": {"tex": TEX + "library/white_stone_worktop_x2.jpg",
		"tint": Color(1.608, 1.782, 2.06), "rough": 0.35, "span": 333.0, "kind": &"big"},
	&"paving": {"tex": TEX + "library/paving_x2.jpg", "tint": Color(1.084, 1.143, 1.225),
		"rough": 0.9, "span": 360.0, "kind": &"big"},
	&"slate_stone": {"tex": TEX + "library/paving_x2.jpg", "tint": Color(0.741, 0.879, 1.098),
		"rough": 0.85, "span": 360.0, "kind": &"big"},
	&"concrete": {"tex": TEX + "library/concrete_x2.jpg",
		"tint": Color(0.84, 0.89, 0.95), "rough": 0.9, "span": 500.0, "kind": &"big"},
	&"concrete_block": {"tex": TEX + "library/concrete_block_x2.jpg", "tint": Color(1.6, 1.82, 2.1),
		"rough": 0.9, "span": 400.0, "kind": &"big", "vc": true},
	&"asphalt": {"tex": TEX + "asphalt_01/asphalt_01_diff_1k.jpg", "tint": Color(0.862, 0.965, 1.131),
		"rough": 0.95, "span": 400.0, "kind": &"big"},
	&"gravel": {"tex": TEX + "library/gravel_x2.jpg", "tint": Color(0.76, 0.9, 1.17),
		"rough": 1.0, "span": 450.0, "kind": &"big"},
	&"timber_planks": {"tex": TEX + "library/timber_planks_x2.jpg", "tint": Color(1.468, 1.37, 1.221),
		"rough": 0.9, "span": 360.0, "kind": &"big"},
	&"soil": {"tex": TEX + "library/soil_x2.jpg", "tint": Color(0.897, 0.789, 0.744),
		"rough": 1.0, "span": 280.0, "kind": &"big"},
	&"grass": {"tex": TEX + "generated/lawn_diff.png", "tint": Color(1.03, 0.95, 1.12),
		"rough": 1.0, "span": 400.0, "kind": &"big", "extra": &"grass"},
	&"grey_carpet": {"tex": TEX + "library/carpet_x2.jpg", "tint": Color(1.023, 0.823, 0.635),
		"rough": 1.0, "span": 280.0, "kind": &"big"},
	&"ochre_carpet": {"tex": TEX + "library/carpet_x2.jpg", "tint": Color(1.245, 0.934, 0.587),
		"rough": 1.0, "span": 280.0, "kind": &"big"},
	# --- Props (world-triplanar at 512 px/m) ---
	&"light_oak": {"tex": TEX + "oak_veneer_01/oak_veneer_01_diff_1k.jpg",
		"nor": TEX + "oak_veneer_01/oak_veneer_01_nor_1k.jpg", "tint": Color(1.094, 1.138, 1.22),
		"rough": 0.5, "span": 200.0, "kind": &"prop"},
	&"walnut": {"tex": TEX + "oak_veneer_01/oak_veneer_01_diff_1k.jpg",
		"nor": TEX + "oak_veneer_01/oak_veneer_01_nor_1k.jpg", "tint": Color(0.572, 0.525, 0.575),
		"rough": 0.5, "span": 200.0, "kind": &"prop"},
	&"grey_fabric": {"tex": TEX + "rough_linen/rough_linen_diff_1k.jpg",
		"nor": TEX + "rough_linen/rough_linen_nor_1k.jpg", "tint": Color(0.97, 0.793, 0.623),
		"rough": 1.0, "span": 150.0, "kind": &"prop"},
	&"green_fabric": {"tex": TEX + "poly_wool_herringbone/poly_wool_herringbone_diff_1k.jpg",
		"tint": Color(1.354, 1.48, 1.373), "rough": 1.0, "span": 150.0, "kind": &"prop"},
	# --- Plain (untextured: no density, LOOK L5) ---
	&"white_paint": {"tint": Color(0.902, 0.875, 0.824), "rough": 0.85, "kind": &"prop"},
	&"charcoal_paint": {"tint": Color(0.227, 0.227, 0.235), "rough": 0.6, "kind": &"prop"},
	&"brushed_steel": {"tint": Color(0.604, 0.612, 0.62), "rough": 0.35, "metal": 0.9, "kind": &"prop"},
	&"chrome": {"tint": Color(0.8, 0.805, 0.81), "rough": 0.12, "metal": 1.0, "kind": &"prop"},
	&"black_metal": {"tint": Color(0.227, 0.227, 0.235), "rough": 0.45, "metal": 0.6, "kind": &"prop"},
	&"leather": {"tint": Color(0.361, 0.259, 0.196), "rough": 0.5, "kind": &"prop"},
	&"ceramic": {"tint": Color(0.902, 0.875, 0.824), "rough": 0.2, "spec": 0.6, "kind": &"prop"},
	&"glass": {"tint": Color(0.3, 0.36, 0.4), "rough": 0.08, "spec": 0.9, "kind": &"prop"},
	&"rubber": {"tint": Color(0.18, 0.18, 0.188), "rough": 0.9, "kind": &"prop"},
}

## Texture width every library image has (all are 1024 px).
const IMAGE_PX: float = 1024.0

static var _cache: Dictionary[String, StandardMaterial3D] = {}

static func names() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(SPECS.keys())
	return out

static func path(name: StringName, world: bool = false) -> String:
	return DIR + String(name) + ("_world" if world and has_world(name) else "") + ".tres"

## True for a big textured material, which has a `_world` triplanar variant.
static func has_world(name: StringName) -> bool:
	var spec: Dictionary = SPECS.get(name, {})
	return spec.get("kind", &"prop") == &"big" and String(spec.get("tex", "")) != ""

static func kind(name: StringName) -> StringName:
	return SPECS.get(name, {}).get("kind", &"prop")

## Texels per metre of world surface (LOOK L5); 0 for a plain material.
static func texels_per_m(name: StringName) -> float:
	var span: float = SPECS.get(name, {}).get("span", 0.0)
	return IMAGE_PX / (span / 100.0) if span > 0.0 else 0.0

## The library material (shared: never edit it in place; duplicate first).
static func material(name: StringName, world: bool = false) -> StandardMaterial3D:
	var at: String = path(name, world)
	if _cache.has(at):
		return _cache[at]
	var made: StandardMaterial3D = null
	if ResourceLoader.exists(at):
		made = load(at) as StandardMaterial3D
	if made == null and SPECS.has(name):
		made = build(name, world)
	if made != null:
		_cache[at] = made
	return made

## True when `material` is one of the library's files.
static func is_library(material: Material) -> bool:
	return material != null and material.resource_path.begins_with(DIR)

## PT24-3: the model map, `model_materials.cfg`: per imported model (its
## `res://art/props/...glb` path), source material name -> library material, and
## the `kept` surfaces that keep their own texture (worn as its graded copy).
const MODEL_MAP: String = DIR + "model_materials.cfg"

static var _map: ConfigFile = null
static var _for_model: Dictionary[String, Material] = {}
static var _kept: Dictionary[String, PackedStringArray] = {}

static func model_map() -> ConfigFile:
	if _map == null:
		_map = ConfigFile.new()
		if _map.load(MODEL_MAP) != OK:
			push_warning("material library: %s is missing, models keep their own materials" % MODEL_MAP)
	return _map

## The source material names `model_path` keeps (its `kept` list, before the ":").
static func kept_names(model_path: String) -> PackedStringArray:
	if _kept.has(model_path):
		return _kept[model_path]
	var names: PackedStringArray = PackedStringArray()
	for line: String in model_map().get_value(model_path, "kept", []):
		names.append(line.get_slice(":", 0).strip_edges())
	_kept[model_path] = names
	return names

## What a model's surface wears instead of `source` (its own material): the
## library material the map names for it (a big one in its `_world` variant),
## or for a kept textured surface a copy of `source` on its graded texture.
## Null when the map changes nothing (not named, kept untextured, or no graded
## copy): the caller keeps what it had. Cached: never edit the result.
static func for_model(model_path: String, source: Material) -> Material:
	if source == null or model_path == "":
		return null
	var name: String = source.resource_name
	var key: String = model_path + "|" + name
	if _for_model.has(key):
		return _for_model[key]
	var out: Material = null
	var map: ConfigFile = model_map()
	if name != "kept" and name != "hero" and map.has_section_key(model_path, name):
		var lib: StringName = StringName(String(map.get_value(model_path, name)))
		out = material(lib, has_world(lib))
		if out == null:
			push_warning("material library: %s names unknown material %s" % [model_path, lib])
	elif kept_names(model_path).has(name):
		out = graded(source)
	_for_model[key] = out
	return out

## `source` on its graded texture (`<texture>_graded.png`), or null without one.
static func graded(source: Material) -> Material:
	var own: BaseMaterial3D = source as BaseMaterial3D
	if own == null or own.albedo_texture == null or own.albedo_texture.resource_path == "":
		return null
	var at: String = own.albedo_texture.resource_path.get_basename() + "_graded.png"
	if not ResourceLoader.exists(at):
		return null
	var made: BaseMaterial3D = own.duplicate() as BaseMaterial3D
	made.albedo_texture = load(at) as Texture2D
	made.resource_name = own.resource_name
	return made

## The material as the table describes it (the tool saves these).
static func build(name: StringName, world: bool = false) -> StandardMaterial3D:
	var spec: Dictionary = SPECS[name]
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.resource_name = String(name) + ("_world" if world else "")
	made.albedo_color = spec.get("tint", Color.WHITE)
	made.roughness = spec.get("rough", 0.8)
	made.metallic = spec.get("metal", 0.0)
	var specular: float = spec.get("spec", -1.0)
	if specular >= 0.0:
		made.metallic_specular = specular
	made.vertex_color_use_as_albedo = spec.get("vc", false)
	var tex: String = spec.get("tex", "")
	if tex == "":
		return made
	made.albedo_texture = load(tex) as Texture2D
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var nor: String = spec.get("nor", "")
	if nor != "":
		made.normal_enabled = true
		made.normal_texture = load(nor) as Texture2D
		made.normal_scale = spec.get("nor_scale", 1.0)
	var scale: float = 1.0 / float(spec["span"])
	if spec["kind"] == &"prop" or world:
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3(scale, scale, scale)
	else:
		made.uv1_scale = Vector3(scale, scale, 1.0)
	if spec.get("extra", &"") == &"grass":
		_grass_patches(made, world)
	return made

## The lawn's slow light/dark patches over the grass (as the theme had them):
## a second, world-triplanar detail layer about 24 m across.
static func _grass_patches(made: StandardMaterial3D, _world: bool) -> void:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.42, 0.58, 1.0])
	ramp.colors = PackedColorArray([Color(0.8, 0.9, 0.76), Color(0.97, 0.98, 0.96),
		Color(0.98, 0.97, 0.93), Color(1.0, 0.87, 0.58)])
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 23
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var patches: NoiseTexture2D = NoiseTexture2D.new()
	patches.width = 256
	patches.height = 256
	patches.seamless = true
	patches.color_ramp = ramp
	patches.noise = noise
	made.detail_enabled = true
	made.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	made.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	made.detail_albedo = patches
	made.uv2_scale = Vector3(0.00042, 0.00042, 0.00042)
	made.uv2_triplanar = true
	made.uv2_world_triplanar = true
