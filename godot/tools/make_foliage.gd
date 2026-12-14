extends SceneTree
## Tool (PT15-13): makes the exterior's two foliage textures from a CC0 leaf
## atlas (ambientCG LeafSet024, nine beech leaves in a 3 x 3 grid, colour and
## opacity maps). Fixed seeds, so a re-run writes the same pixels.
##   node autobuild/run_tool.mjs make_foliage -- <abs colour.png> <abs opacity.png> <abs out dir>
## Writes into the out dir:
## - `leaf_cluster.png` (512 x 512, RGBA): a round spray of leaves on a clear
##   ground, for the tree crowns' alpha-scissor cards. Leaves near the bottom of
##   the spray are darker (self-shade), so a card reads as a clump.
## - `hedge_leaves.png` (512 x 512, RGB, seamless): leaves packed edge to edge
##   over a dark ground, deeper layers darker, for the clipped hedges.

const CELLS: int = 3

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	if args.size() < 3:
		print("usage: see the header of tools/make_foliage.gd")
		quit(2)
		return
	var colour: Image = Image.load_from_file(args[0])
	var opacity: Image = Image.load_from_file(args[1])
	if colour == null or opacity == null:
		print("could not read the atlas")
		quit(1)
		return
	colour.convert(Image.FORMAT_RGBA8)
	opacity.convert(Image.FORMAT_L8)
	var leaves: Array[Image] = _cut_leaves(colour, opacity)
	print("leaves cut: %d" % leaves.size())
	var out_dir: String = args[2]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cluster: Image = _cluster(leaves)
	cluster.save_png(out_dir.path_join("leaf_cluster.png"))
	var hedge: Image = _hedge(leaves)
	hedge.save_png(out_dir.path_join("hedge_leaves.png"))
	print("wrote leaf_cluster.png and hedge_leaves.png to %s" % out_dir)
	quit(0)

## Each grid cell's leaf, cropped to its opaque pixels, stem down, RGBA.
func _cut_leaves(colour: Image, opacity: Image) -> Array[Image]:
	var made: Array[Image] = []
	var cell: int = colour.get_width() / CELLS
	for row: int in CELLS:
		for col: int in CELLS:
			var lo: Vector2i = Vector2i(cell, cell)
			var hi: Vector2i = Vector2i(-1, -1)
			for y: int in cell:
				for x: int in cell:
					if opacity.get_pixel(col * cell + x, row * cell + y).r > 0.5:
						lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
						hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
			if hi.x < lo.x:
				continue
			var size: Vector2i = hi - lo + Vector2i.ONE
			var leaf: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
			for y: int in size.y:
				for x: int in size.x:
					var at: Vector2i = Vector2i(col * cell + lo.x + x, row * cell + lo.y + y)
					var c: Color = colour.get_pixelv(at)
					c.a = opacity.get_pixelv(at).r
					leaf.set_pixel(x, y, c)
			made.append(leaf)
	return made

## `leaf` scaled to `length` pixels tall, turned `angle` (0 = stem down, tip
## up), tinted, stamped with its centre at `centre`. Wraps round the edges when
## `wrap`. Alpha is cut at 0.5 (the cards are alpha-scissor).
func _stamp(into: Image, leaf: Image, centre: Vector2, length: float, angle: float, tint: Color,
		wrap: bool) -> void:
	var scale: float = length / float(leaf.get_height())
	var small: Image = leaf.duplicate() as Image
	var w: int = maxi(2, int(round(leaf.get_width() * scale)))
	var h: int = maxi(2, int(round(leaf.get_height() * scale)))
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var half: Vector2 = Vector2(w, h) * 0.5
	var reach: int = int(ceil(half.length())) + 1
	var c: float = cos(angle)
	var s: float = sin(angle)
	var size: Vector2i = into.get_size()
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			# Back into the leaf's own frame.
			var lx: float = c * dx + s * dy + half.x
			var ly: float = -s * dx + c * dy + half.y
			if lx < 0.0 or ly < 0.0 or lx >= w or ly >= h:
				continue
			var src: Color = small.get_pixel(int(lx), int(ly))
			if src.a < 0.5:
				continue
			var x: int = int(round(centre.x)) + dx
			var y: int = int(round(centre.y)) + dy
			if wrap:
				x = posmod(x, size.x)
				y = posmod(y, size.y)
			elif x < 0 or y < 0 or x >= size.x or y >= size.y:
				continue
			into.set_pixel(x, y, Color(src.r * tint.r, src.g * tint.g, src.b * tint.b, 1.0))

func _cluster(leaves: Array[Image]) -> Image:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1513
	var size: int = 512
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.16, 0.24, 0.1, 0.0))
	var middle: Vector2 = Vector2(size, size) * 0.5
	var count: int = 70
	for i: int in count:
		# Deeper leaves first: drawn earlier, darker.
		var depth: float = float(i) / float(count - 1)
		var r: float = sqrt(rng.randf()) * size * 0.36
		var a: float = rng.randf() * TAU
		var at: Vector2 = middle + Vector2(cos(a), sin(a)) * r
		# Pointing roughly away from the middle, tip outward.
		var out: float = atan2(at.y - middle.y, at.x - middle.x) + PI * 0.5
		var angle: float = out + rng.randf_range(-0.7, 0.7)
		var low: float = clampf((at.y - middle.y) / (size * 0.4), -1.0, 1.0)
		var shade: float = lerpf(0.55, 1.05, depth) * (1.0 - 0.18 * maxf(low, 0.0))
		var warm: float = rng.randf_range(-0.05, 0.08)
		var tint: Color = Color(shade * (1.0 + warm), shade, shade * (1.0 - warm * 1.5))
		_stamp(image, leaves[rng.randi() % leaves.size()], at, rng.randf_range(58.0, 84.0), angle, tint, false)
	# Mipmaps of an alpha-scissor card: keep the clear pixels' colour leafy so a
	# far card's edge does not go black.
	return image

func _hedge(leaves: Array[Image]) -> Image:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1514
	var size: int = 512
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.05, 0.09, 0.04, 1.0))
	var count: int = 1300
	for i: int in count:
		var depth: float = float(i) / float(count - 1)
		var at: Vector2 = Vector2(rng.randf() * size, rng.randf() * size)
		var shade: float = lerpf(0.35, 1.0, pow(depth, 0.7))
		var warm: float = rng.randf_range(-0.06, 0.1)
		var tint: Color = Color(shade * (1.0 + warm), shade, shade * (1.0 - warm * 1.5))
		_stamp(image, leaves[rng.randi() % leaves.size()], at, rng.randf_range(30.0, 46.0),
			rng.randf() * TAU, tint, true)
	image.convert(Image.FORMAT_RGB8)
	return image
