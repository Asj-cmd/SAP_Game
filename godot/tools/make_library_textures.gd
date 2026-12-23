extends SceneTree
## Tool (PT24-2): the material library's texture copies. Each source image is
## halved and laid 2x2 into a new 1024 px image, so a big surface can tile it at
## twice the size and keep its pattern (bricks, boards, tiles) the size it was
## while its density falls into LOOK.md L5's 128-384 px/m. `contrast` < 1 pulls
## every pixel toward the image mean (lifts wear and grime, LOOK L2/L6). The
## sources are never written.
##   node autobuild/run_tool.mjs make_library_textures

const OUT: String = "res://art/textures/library/"
## [source, copy, contrast]
const COPIES: Array = [
	["res://art/textures/laminate_floor_02/laminate_floor_02_diff_1k.jpg", "oak_floor_x2.jpg", 1.0],
	["res://art/textures/painted_plaster_wall/painted_plaster_wall_diff_1k.jpg", "plaster_x2.jpg", 1.0],
	["res://art/textures/generated/brick_soft_diff.jpg", "brick_x2.jpg", 1.0],
	["res://art/textures/kitchen_tile/kitchen_tile_diff.png", "pale_stone_tile_x2.png", 1.0],
	["res://art/textures/kitchen_tile/kitchen_tile_nor.png", "pale_stone_tile_nor_x2.png", 1.0],
	["res://art/textures/granite_004a/granite_004a_diff_1k.jpg", "white_stone_worktop_x2.jpg", 0.45],
	["res://art/textures/concrete_pavement/concrete_pavement_diff_1k.jpg", "paving_x2.jpg", 0.85],
	["res://art/textures/concrete_block_wall/concrete_block_wall_diff_1k.jpg", "concrete_block_x2.jpg", 0.4],
	["res://art/textures/concrete_floor_painted/concrete_floor_painted_diff_1k.jpg", "concrete_x2.jpg", 0.35],
	["res://art/textures/asphalt_02/asphalt_02_diff_1k.jpg", "asphalt_x2.jpg", 0.45],
	["res://art/textures/gravel_floor/gravel_floor_diff_1k.jpg", "gravel_x2.jpg", 1.0],
	["res://art/textures/weathered_brown_planks/weathered_brown_planks_diff_1k.jpg", "timber_planks_x2.jpg", 0.7],
	["res://art/textures/brown_mud_02/brown_mud_02_diff_1k.jpg", "soil_x2.jpg", 0.8],
	["res://art/textures/rough_linen/rough_linen_diff_1k.jpg", "carpet_x2.jpg", 1.0],
]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for row: Array in COPIES:
		var source: Image = Image.load_from_file(ProjectSettings.globalize_path(row[0]))
		if source == null:
			print("%s: unreadable" % row[0])
			continue
		source.convert(Image.FORMAT_RGB8)
		var contrast: float = row[2]
		if contrast < 1.0:
			_pull_to_mean(source, contrast)
		var half: Image = source.duplicate() as Image
		half.resize(source.get_width() / 2, source.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		var out: Image = Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGB8)
		var size: Vector2i = half.get_size()
		for ty: int in 2:
			for tx: int in 2:
				out.blit_rect(half, Rect2i(Vector2i.ZERO, size), Vector2i(tx * size.x, ty * size.y))
		var path: String = ProjectSettings.globalize_path(OUT + String(row[1]))
		var err: Error = out.save_png(path) if String(row[1]).ends_with(".png") else out.save_jpg(path, 0.92)
		print("%s -> %s (%dx%d, contrast %.2f) %s" % [String(row[0]).get_file(), row[1], out.get_width(),
			out.get_height(), contrast, "ok" if err == OK else "error %d" % err])
	quit(0)

static func _pull_to_mean(image: Image, contrast: float) -> void:
	var small: Image = image.duplicate() as Image
	small.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var mean: Color = Color(0, 0, 0)
	for y: int in 64:
		for x: int in 64:
			mean += small.get_pixel(x, y)
	mean = Color(mean.r / 4096.0, mean.g / 4096.0, mean.b / 4096.0)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			image.set_pixel(x, y, Color(lerpf(mean.r, c.r, contrast), lerpf(mean.g, c.g, contrast),
				lerpf(mean.b, c.b, contrast)))
