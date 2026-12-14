extends SceneTree
## Tool (PT15-13): prints each image's mean colour (sRGB, alpha-weighted), so a
## theme row can take a texture and keep its old flat colour as the product.
##   node autobuild/run_tool.mjs texture_mean -- <abs image> [...]

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	for path: String in args:
		var image: Image = Image.load_from_file(path)
		if image == null:
			print("%s: unreadable" % path)
			continue
		image.convert(Image.FORMAT_RGBA8)
		image.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		var sum: Color = Color(0, 0, 0, 0)
		var weight: float = 0.0
		for y: int in 128:
			for x: int in 128:
				var c: Color = image.get_pixel(x, y)
				sum += Color(c.r * c.a, c.g * c.a, c.b * c.a, 0.0)
				weight += c.a
		weight = maxf(weight, 0.0001)
		print("%s: mean %.3f %.3f %.3f" % [path.get_file(), sum.r / weight, sum.g / weight, sum.b / weight])
	quit(0)
