extends SceneTree
## PT15-17: renders the app icon and the boot splash from the menu logo's look
## and writes them to art/icon/, then quits. Run WINDOWED (headless renders
## nothing), through node:  node autobuild/make_icon.mjs
##   godot --path godot --script res://tools/make_icon.gd -- <out dir>
##
## Icon (REVIEW): a banknote-green rounded square with a fat cream "CG" in the
## display font, a dark-green outline and a charcoal shadow (the logo's colours).
## Three designs by size, each drawn large and halved down to its size (a box
## filter, so edges stay clean):
##   full (128 and up): a cream money band across the middle behind the letters,
##     fine banknote lines engraved on the letters, a thin inner border, tilted;
##   mid (48, 64): the band, no lines, a thicker outline;
##   small (16, 32): no band, no lines, letters as big as fit, thickest outline.
## Splash (REVIEW): the menu's own banknote logo and strap (MainMenu._build_title,
## so it cannot drift from the menu), centred on flat LOGO_GREEN, 1920x1080.

const SIZES: Array[int] = [16, 32, 48, 64, 128, 256, 1024]
const SPLASH: Vector2i = Vector2i(1920, 1080)
## The splash draws the logo at this scale (the menu's is 1).
const SPLASH_SCALE: float = 1.5
## Frames to wait before reading a viewport back.
const SETTLE: int = 6

var _out: String = "res://art/icon"
var _frames: int = 0
## [size, design, viewport] per icon, and the splash viewport.
var _jobs: Array[Array] = []
var _splash: SubViewport = null
## Keeps the menu that owns the logo's draw callback alive.
var _menu: MainMenu = null

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 1 and args[1].begins_with("--sheet="):
		_sheet(args[0], args[1].trim_prefix("--sheet="))
		_frames = -1
		return
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for size: int in SIZES:
		var design: String = "small" if size <= 32 else ("mid" if size <= 64 else "full")
		var big: int = size
		while big < 512:
			big *= 2
		_jobs.append([size, design, _icon_viewport(big, design)])
	_splash = _splash_viewport()

func _process(_delta: float) -> bool:
	if _frames < 0:
		return true
	_frames += 1
	if _frames == SETTLE:
		for job: Array in _jobs:
			var size: int = job[0]
			var image: Image = (job[2] as SubViewport).get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			while image.get_width() > size:
				image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			var name: String = "icon.png" if size == 1024 else "icon_%d.png" % size
			image.save_png(_out.path_join(name))
			print("saved ", name, " ", image.get_size(), " ", job[1])
		var splash: Image = _splash.get_texture().get_image()
		splash.convert(Image.FORMAT_RGB8)
		splash.save_png(_out.path_join("splash.png"))
		print("saved splash.png ", splash.get_size())
		return true
	return _frames > 60

func _icon_viewport(px: int, design: String) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(px, px)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var back: Control = Control.new()
	back.size = Vector2(px, px)
	back.draw.connect(func() -> void: _draw_back(back, float(px), design))
	view.add_child(back)
	var letters: Control = Control.new()
	letters.size = Vector2(px, px)
	letters.pivot_offset = Vector2(px, px) * 0.5
	if design != "small":
		letters.rotation = deg_to_rad(MainMenu.TITLE_TILT_DEG)
	if design == "full":
		var engraving: ShaderMaterial = ShaderMaterial.new()
		var shader: Shader = Shader.new()
		shader.code = MainMenu.LOGO_SHADER
		engraving.shader = shader
		engraving.set_shader_parameter("spacing", maxf(3.0, px / 110.0))
		letters.material = engraving
	letters.draw.connect(func() -> void: _draw_letters(letters, float(px), design))
	view.add_child(letters)
	return view

## The green rounded square, its border, and (mid, full) the cream band.
func _draw_back(on: Control, s: float, design: String) -> void:
	var margin: float = 0.0 if design == "small" else s * 0.03
	var square: Rect2 = Rect2(Vector2(margin, margin), Vector2(s, s) - Vector2(margin, margin) * 2.0)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = MainMenu.LOGO_GREEN
	box.border_color = MainMenu.LOGO_OUTLINE
	box.set_border_width_all(int(s * (0.05 if design == "small" else 0.025)))
	box.set_corner_radius_all(int(s * (0.16 if design == "small" else 0.2)))
	box.anti_aliasing = true
	box.anti_aliasing_size = s / 512.0
	on.draw_style_box(box, square)
	if design == "small":
		return
	if design == "full":
		var inner: StyleBoxFlat = StyleBoxFlat.new()
		inner.draw_center = false
		inner.border_color = Color(MainMenu.LOGO_CREAM, 0.35)
		inner.set_border_width_all(int(s * 0.008))
		inner.set_corner_radius_all(int(s * 0.14))
		inner.anti_aliasing = true
		inner.anti_aliasing_size = s / 512.0
		on.draw_style_box(inner, square.grow(-s * 0.06))
	# The money band: across the middle, behind the letters, tilted with them.
	var band_h: float = s * 0.2
	var tilt: Transform2D = Transform2D(deg_to_rad(MainMenu.TITLE_TILT_DEG), Vector2(s, s) * 0.5)
	on.draw_set_transform_matrix(tilt)
	var band: Rect2 = Rect2(Vector2(-s * 0.6, -band_h * 0.5 + s * 0.02), Vector2(s * 1.2, band_h))
	var clip: float = margin + s * 0.025
	band.position.x = -s * 0.5 + clip
	band.size.x = s - clip * 2.0
	on.draw_rect(band, MainMenu.LOGO_CREAM)
	var edge: float = s * 0.012
	on.draw_rect(Rect2(band.position + Vector2(0.0, edge * 1.5), Vector2(band.size.x, edge)), MainMenu.LOGO_GREEN)
	on.draw_rect(Rect2(band.end - Vector2(band.size.x, edge * 2.5), Vector2(band.size.x, edge)), MainMenu.LOGO_GREEN)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)

## "CG": shadow, outline, then the cream fill (engraved by the shader in full).
func _draw_letters(on: Control, s: float, design: String) -> void:
	var font: Font = UiTheme.display_font()
	var outline: int = int(s * {"small": 0.11, "mid": 0.075, "full": 0.055}[design])
	var width: float = s * (0.86 if design == "small" else 0.72)
	var text: String = "CG"
	var size: int = 64
	var probe: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	size = int(size * (width - outline) / probe.x)
	var ascent: float = font.get_ascent(size)
	var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	# Lilita One's caps fill about 0.7 of the ascent; centre the caps, not the line box.
	var cap: float = ascent * 0.7
	var at: Vector2 = Vector2((s - measured.x) * 0.5, (s + cap) * 0.5 + s * 0.01)
	var shadow: Vector2 = Vector2(1.0, 1.0) * s * (0.03 if design == "small" else 0.04)
	on.draw_string_outline(font, at + shadow, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, UiTheme.CHARCOAL)
	on.draw_string(font, at + shadow, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTheme.CHARCOAL)
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, MainMenu.LOGO_OUTLINE)
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, MainMenu.LOGO_CREAM)

## The check sheet (runs headless): the icon at 16, 32, 64 and 256 px at their
## real size on a light and a dark strip, then 16 and 32 blown up x8 / x4
## (nearest) so their pixels can be judged.
##   godot --headless --path godot --script res://tools/make_icon.gd -- res://art/icon --sheet=<out.png>
func _sheet(dir: String, out: String) -> void:
	var sheet: Image = Image.create(1100, 700, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.93, 0.93, 0.93))
	sheet.fill_rect(Rect2i(0, 350, 1100, 350), Color(0.12, 0.12, 0.13))
	for strip: int in 2:
		var x: int = 30
		var y: int = 30 + strip * 350
		for size: int in [16, 32, 64, 256]:
			var icon: Image = Image.load_from_file(dir.path_join("icon_%d.png" % size))
			icon.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i(x, y))
			x += size + 30
		for size: int in [16, 32]:
			var zoomed: Image = Image.load_from_file(dir.path_join("icon_%d.png" % size))
			zoomed.convert(Image.FORMAT_RGBA8)
			zoomed.resize(128, 128, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(zoomed, Rect2i(0, 0, 128, 128), Vector2i(x, y))
			x += 128 + 30
	sheet.save_png(out)
	print("saved sheet ", out)

func _splash_viewport() -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = SPLASH
	view.size_2d_override = Vector2i(Vector2(SPLASH) / SPLASH_SCALE)
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var back: ColorRect = ColorRect.new()
	back.color = MainMenu.LOGO_GREEN
	back.size = Vector2(SPLASH) / SPLASH_SCALE
	view.add_child(back)
	_menu = MainMenu.new()
	var sign: Control = _menu._build_title()
	sign.theme = UiTheme.current()  # the strap's PLATE look lives in the menu theme
	var half: Vector2 = Vector2(SPLASH) / SPLASH_SCALE * 0.5
	sign.position = half - Vector2(MainMenu.LEFT_WIDTH, 330.0) * 0.5 + Vector2(0.0, -6.0)
	view.add_child(sign)
	return view
