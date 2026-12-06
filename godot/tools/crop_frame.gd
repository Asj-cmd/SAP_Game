extends SceneTree
## Crops a frame and scales it up, to look closely at part of a capture.
##   node autobuild/run_tool.mjs crop_frame -- <in.png> <out.png> <x> <y> <w> <h> [scale=3]

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if not a.is_empty() and a[0] == "--":
		a.remove_at(0)
	var code: int = 1
	if a.size() >= 6:
		var image: Image = Image.load_from_file(a[0])
		if image != null:
			var part: Image = image.get_region(Rect2i(int(a[2]), int(a[3]), int(a[4]), int(a[5])))
			var k: int = int(a[6]) if a.size() > 6 else 3
			part.resize(part.get_width() * k, part.get_height() * k, Image.INTERPOLATE_NEAREST)
			code = 0 if part.save_png(a[1]) == OK else 1
	print("crop exit %d" % code)
	quit(code)
