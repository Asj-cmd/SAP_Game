extends SceneTree
## PT9-5 scratch: crop and enlarge part of a frame.
##   node autobuild/run_tool.mjs wave_probe -- <in.png> <out.png> x y w h scale

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var img: Image = Image.load_from_file(a[0])
	var part: Image = img.get_region(Rect2i(int(a[2]), int(a[3]), int(a[4]), int(a[5])))
	var k: int = int(a[6])
	part.resize(part.get_width() * k, part.get_height() * k, Image.INTERPOLATE_NEAREST)
	part.save_png(a[1])
	print("saved %s" % a[1])
	quit(0)
