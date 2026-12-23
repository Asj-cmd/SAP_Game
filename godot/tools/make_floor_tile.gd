extends SceneTree
## Tool (PT22-8): the kitchen's pale grey large-format floor tile, drawn from
## noise (no source image), fixed seeds, so a re-run writes the same pixels.
##   node autobuild/run_tool.mjs make_floor_tile -- <abs out dir>
## Writes into the out dir, both SIZE x SIZE and seamless:
## - `kitchen_tile_diff.png`: TILES x TILES square tiles of a pale grey
##   porcelain stone look (a soft cloud and a fine speckle, each tile a touch
##   lighter or darker than its neighbours), with thin, slightly darker grout.
## - `kitchen_tile_nor.png`: an OpenGL (+y) normal map of the same layout: the
##   tile faces flat with a faint grain, a small bevel down into each grout line.
## The theme draws one texture over TILES tiles of TILE_CM each (uv1_scale =
## 1 / (TILES * TILE_CM)).

const SIZE: int = 1024
const TILES: int = 2
## The house is about 1.3x real size, so an 80 cm tile reads as a 60 cm one.
const TILE_CM: float = 80.0
const GROUT_CM: float = 0.45
const BEVEL_CM: float = 0.5
const BASE: Color = Color(0.76, 0.76, 0.75)
const GROUT: Color = Color(0.6, 0.6, 0.59)
## Each tile's tone, as a share added to BASE (so no two neighbours match).
const TILE_TONE: Array[float] = [0.015, -0.02, -0.01, 0.022]
const CLOUD: float = 0.05
const SPECKLE: float = 0.035
const NORMAL_STRENGTH: float = 2.5

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	if args.is_empty():
		print("usage: see the header of tools/make_floor_tile.gd")
		quit(2)
		return
	var out_dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cloud: Image = _noise(11, 0.004, 3).get_seamless_image(SIZE, SIZE)
	var speckle: Image = _noise(29, 0.09, 1).get_seamless_image(SIZE, SIZE)
	var grain: Image = _noise(47, 0.03, 2).get_seamless_image(SIZE, SIZE)
	var px_per_cm: float = float(SIZE) / (float(TILES) * TILE_CM)
	var tile_px: float = float(SIZE) / float(TILES)
	var grout_half: float = GROUT_CM * px_per_cm * 0.5
	var bevel: float = BEVEL_CM * px_per_cm
	var colour: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height: PackedFloat32Array = PackedFloat32Array()
	height.resize(SIZE * SIZE)
	for y: int in SIZE:
		for x: int in SIZE:
			# Distance to the nearest grout line's middle (the lines lie on the
			# tile borders, which wrap with the texture).
			var fx: float = fposmod(float(x) + 0.5, tile_px)
			var fy: float = fposmod(float(y) + 0.5, tile_px)
			var edge: float = minf(minf(fx, tile_px - fx), minf(fy, tile_px - fy))
			var tile: int = int((float(x) + 0.5) / tile_px) % TILES + TILES * (int((float(y) + 0.5) / tile_px) % TILES)
			var shade: float = TILE_TONE[tile % TILE_TONE.size()] \
				+ (cloud.get_pixel(x, y).r - 0.5) * CLOUD * 2.0 \
				+ (speckle.get_pixel(x, y).r - 0.5) * SPECKLE * 2.0
			var face: Color = Color(BASE.r + shade, BASE.g + shade, BASE.b + shade * 0.9)
			var into_grout: float = clampf((edge - grout_half) / maxf(bevel, 0.01), 0.0, 1.0)
			# The bevel darkens a little toward the grout, as a worn edge does.
			var bevelled: Color = face.darkened((1.0 - into_grout) * 0.06)
			var t: float = clampf(edge - grout_half + 0.5, 0.0, 1.0)
			colour.set_pixel(x, y, GROUT.lerp(bevelled, t))
			height[y * SIZE + x] = into_grout * t + (grain.get_pixel(x, y).r - 0.5) * 0.04
	colour.save_png(out_dir.path_join("kitchen_tile_diff.png"))
	var normal: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			var left: float = height[y * SIZE + (x + SIZE - 1) % SIZE]
			var right: float = height[y * SIZE + (x + 1) % SIZE]
			var up: float = height[((y + SIZE - 1) % SIZE) * SIZE + x]
			var down: float = height[((y + 1) % SIZE) * SIZE + x]
			# OpenGL convention: +y is up the image, so a rise downward tilts -y.
			var n: Vector3 = Vector3((left - right) * NORMAL_STRENGTH, (down - up) * NORMAL_STRENGTH, 1.0).normalized()
			normal.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	normal.save_png(out_dir.path_join("kitchen_tile_nor.png"))
	print("wrote kitchen_tile_diff.png and kitchen_tile_nor.png (%d px, %d x %d tiles of %.0f cm) to %s"
		% [SIZE, TILES, TILES, TILE_CM, out_dir])
	quit(0)

func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var made: FastNoiseLite = FastNoiseLite.new()
	made.seed = seed_value
	made.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	made.frequency = frequency
	made.fractal_octaves = octaves
	return made
