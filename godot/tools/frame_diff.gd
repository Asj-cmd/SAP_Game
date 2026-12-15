extends SceneTree
## PT15-14: where two frames differ, amplified: |a - b| x gain per channel, saved
## as a PNG, plus the mean difference per quarter of the frame.
##   godot --headless --path godot -s res://tools/frame_diff.gd -- <a.png> <b.png> <out.png> [gain]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var a: Image = Image.load_from_file(args[0])
	var b: Image = Image.load_from_file(args[1])
	var gain: float = float(args[3]) if args.size() > 3 else 6.0
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var w: int = mini(a.get_width(), b.get_width())
	var h: int = mini(a.get_height(), b.get_height())
	var out: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var total: float = 0.0
	var lighter: int = 0
	var darker: int = 0
	for y: int in h:
		for x: int in w:
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			var d: float = (cb.r + cb.g + cb.b - ca.r - ca.g - ca.b) / 3.0
			total += absf(d)
			if d > 0.02:
				lighter += 1
			elif d < -0.02:
				darker += 1
			# Red where b is darker, green where b is lighter.
			out.set_pixel(x, y, Color(clampf(-d * gain, 0.0, 1.0), clampf(d * gain, 0.0, 1.0), 0.0))
	out.save_png(args[2])
	print("diff mean %.4f, darker px %d, lighter px %d, of %d" % [total / float(w * h), darker, lighter, w * h])
	quit()
