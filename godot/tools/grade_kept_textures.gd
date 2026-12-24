extends SceneTree
## Tool (PT24-3): graded copies of the textures models keep (the `kept` lists in
## `res://art/materials/model_materials.cfg`). For each kept surface's albedo
## texture it writes `<name>_graded.png` beside it, the original untouched:
## brightness pulled toward the image's mean (CONTRAST: lifts baked shadows,
## ambient occlusion and grime, LOOK L2/L6), the blacks lifted a little (LIFT),
## and every pixel's HSL saturation held at LOOK L4's 0.35 (cash surfaces
## excepted). Alpha is kept. A copy is at most 1024 px, and gets a `.import`
## that matches the original's (VRAM-compressed, mipmaps); run a headless
## `--import` afterwards.
##   node autobuild/run_tool.mjs grade_kept_textures

const CFG: String = "res://art/materials/model_materials.cfg"
const CONTRAST: float = 0.8
const LIFT: float = 0.035
const MAX_SATURATION: float = 0.35
const MAX_PX: int = 1024
## Kept surfaces left exactly as they are: cash is LOOK L4's exception, and the
## fridge's atlas is worn through the theme's own fridge_steel (by_source_name).
## The car's Body is repainted by a shader that reads its mask from the original.
const UNGRADED: Array[String] = ["Coins", "fridge_atlas", "Body"]

func _init() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CFG) != OK:
		print("cannot read %s" % CFG)
		quit(1)
		return
	var done: Dictionary[String, bool] = {}
	for path: String in cfg.get_sections():
		var kept: Array = cfg.get_value(path, "kept", [])
		if kept.is_empty() or not ResourceLoader.exists(path):
			continue
		var names: Array[String] = []
		for line: String in kept:
			names.append(line.get_slice(":", 0).strip_edges())
		for material: BaseMaterial3D in _materials(path):
			if not names.has(material.resource_name) or UNGRADED.has(material.resource_name):
				continue
			if material.albedo_texture == null:
				continue
			var source: String = material.albedo_texture.resource_path
			if source == "" or done.has(source):
				continue
			done[source] = true
			print("%s  %s -> %s" % [path.get_file(), source.get_file(), _grade(source)])
	print("dressing atlas -> %s" % _grade_atlas())
	quit(0)

## PT24-4: the dressing atlas (FurnitureDresser.ATLAS_PATH) graded region by
## region at its full size: each picture, portrait, certificate and clock as a
## kept picture (toward its own mean, blacks lifted, saturation held); the rug
## fabrics made grey (their weave only, mean luma RUG_LUMA) so the field colour
## tints them (FurnitureDresser._rug); the rest (the white block) only held to
## the saturation cap.
const RUG_LUMA: float = 0.85
func _grade_atlas() -> String:
	var source: String = FurnitureDresser.ATLAS_PATH
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(source))
	if image == null or image.is_empty():
		return "unreadable"
	image.convert(Image.FORMAT_RGBA8)
	var pictures: Array[Rect2i] = []
	pictures.append_array(FurnitureDresser.ATLAS_PORTRAITS)
	pictures.append_array(FurnitureDresser.ATLAS_CERTIFICATES)
	pictures.append_array(FurnitureDresser.ATLAS_CLOCKS)
	pictures.append_array(FurnitureDresser.ATLAS_PICTURES)
	var done: Dictionary[Vector2i, bool] = {}
	for rect: Rect2i in pictures:
		var part: Image = image.get_region(rect)
		_grade_pixels(part, _mean_luma(part), CONTRAST, LIFT)
		image.blit_rect(part, Rect2i(Vector2i.ZERO, rect.size), rect.position)
		for y: int in range(rect.position.y, rect.end.y, 64):
			for x: int in range(rect.position.x, rect.end.x, 64):
				done[Vector2i(x / 64, y / 64)] = true
	for rect: Rect2i in FurnitureDresser.ATLAS_RUGS:
		var part: Image = image.get_region(rect)
		var mean: float = _mean_luma(part)
		for y: int in part.get_height():
			for x: int in part.get_width():
				var c: Color = part.get_pixel(x, y)
				var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
				var grey: float = clampf(RUG_LUMA + (luma - mean) * CONTRAST * RUG_LUMA / maxf(mean, 0.05), 0.0, 1.0)
				part.set_pixel(x, y, Color(grey, grey, grey, c.a))
		image.blit_rect(part, Rect2i(Vector2i.ZERO, rect.size), rect.position)
		for y: int in range(rect.position.y, rect.end.y, 64):
			for x: int in range(rect.position.x, rect.end.x, 64):
				done[Vector2i(x / 64, y / 64)] = true
	# The rest: saturation only, tile by 64 px tile (every region is on that grid).
	for ty: int in image.get_height() / 64:
		for tx: int in image.get_width() / 64:
			if done.has(Vector2i(tx, ty)):
				continue
			var rect: Rect2i = Rect2i(tx * 64, ty * 64, 64, 64)
			var part: Image = image.get_region(rect)
			_grade_pixels(part, 0.0, 1.0, 0.0)
			image.blit_rect(part, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	var out: String = graded_path(source)
	var err: Error = image.save_png(ProjectSettings.globalize_path(out))
	_write_import(source, out)
	return "%s (%dx%d) %s" % [out.get_file(), image.get_width(), image.get_height(), "ok" if err == OK else "error %d" % err]

## Every pixel of `image` toward `mean` by `contrast`, blacks lifted by `lift`,
## HSL saturation held at MAX_SATURATION (contrast 1, lift 0: saturation only).
func _grade_pixels(image: Image, mean: float, contrast: float, lift: float) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var want: float = lift + (1.0 - lift) * clampf(mean + (luma - mean) * contrast, 0.0, 1.0)
			var rgb: Vector3 = Vector3(c.r, c.g, c.b)
			if luma > 0.002:
				rgb *= want / luma
			else:
				rgb = Vector3.ONE * want
			var hi: float = maxf(rgb.x, maxf(rgb.y, rgb.z))
			var lo: float = minf(rgb.x, minf(rgb.y, rgb.z))
			var light: float = (hi + lo) * 0.5
			var room: float = 1.0 - absf(2.0 * light - 1.0)
			if room > 0.0001 and (hi - lo) / room > MAX_SATURATION:
				var keep: float = MAX_SATURATION * room / (hi - lo)
				rgb = Vector3.ONE * light + (rgb - Vector3.ONE * light) * keep
			image.set_pixel(x, y, Color(clampf(rgb.x, 0.0, 1.0), clampf(rgb.y, 0.0, 1.0), clampf(rgb.z, 0.0, 1.0), c.a))

static func graded_path(source: String) -> String:
	return source.get_basename() + "_graded.png"

func _materials(path: String) -> Array[BaseMaterial3D]:
	var out: Array[BaseMaterial3D] = []
	var made: Node = (load(path) as PackedScene).instantiate()
	var views: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
	if made is MeshInstance3D:
		views.push_front(made)
	for node: Node in views:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
			if material != null:
				out.append(material)
	made.free()
	return out

func _grade(source: String) -> String:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(source))
	if image == null or image.is_empty():
		return "unreadable"
	var alpha: bool = image.detect_alpha() != Image.ALPHA_NONE
	image.convert(Image.FORMAT_RGBA8 if alpha else Image.FORMAT_RGB8)
	if image.get_width() > MAX_PX or image.get_height() > MAX_PX:
		var scale: float = float(MAX_PX) / float(maxi(image.get_width(), image.get_height()))
		image.resize(int(image.get_width() * scale), int(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
	var mean: float = _mean_luma(image)
	var capped: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var want: float = LIFT + (1.0 - LIFT) * clampf(mean + (luma - mean) * CONTRAST, 0.0, 1.0)
			var rgb: Vector3 = Vector3(c.r, c.g, c.b)
			if luma > 0.002:
				rgb *= want / luma
			else:
				rgb = Vector3.ONE * want
			# HSL saturation: chroma over (1 - |2L - 1|), scaled about L.
			var hi: float = maxf(rgb.x, maxf(rgb.y, rgb.z))
			var lo: float = minf(rgb.x, minf(rgb.y, rgb.z))
			var light: float = (hi + lo) * 0.5
			var room: float = 1.0 - absf(2.0 * light - 1.0)
			if room > 0.0001 and (hi - lo) / room > MAX_SATURATION:
				var keep: float = MAX_SATURATION * room / (hi - lo)
				rgb = Vector3.ONE * light + (rgb - Vector3.ONE * light) * keep
				capped += 1
			image.set_pixel(x, y, Color(clampf(rgb.x, 0.0, 1.0), clampf(rgb.y, 0.0, 1.0), clampf(rgb.z, 0.0, 1.0), c.a))
	var out: String = graded_path(source)
	var err: Error = image.save_png(ProjectSettings.globalize_path(out))
	_write_import(source, out)
	return "%s (%dx%d, mean luma %.2f, %d%% capped) %s" % [out.get_file(), image.get_width(), image.get_height(),
		mean, 100 * capped / maxi(1, image.get_width() * image.get_height()), "ok" if err == OK else "error %d" % err]

func _mean_luma(image: Image) -> float:
	var small: Image = image.duplicate() as Image
	small.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var total: float = 0.0
	var weight: float = 0.0
	for y: int in 64:
		for x: int in 64:
			var c: Color = small.get_pixel(x, y)
			var w: float = c.a if small.get_format() == Image.FORMAT_RGBA8 else 1.0
			total += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * w
			weight += w
	return total / maxf(weight, 0.001)

## The original's import settings for the copy (Godot fills in the rest on import).
func _write_import(source: String, out: String) -> void:
	var target: String = ProjectSettings.globalize_path(out + ".import")
	if FileAccess.file_exists(target):
		return
	var original: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path(source + ".import"))
	var at: int = original.find("[params]")
	var params: String = original.substr(at) if at >= 0 else "[params]\n\ncompress/mode=2\nmipmaps/generate=true\n"
	var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	file.store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n" + params)
	file.close()
