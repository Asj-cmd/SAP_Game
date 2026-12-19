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
## so it cannot drift from the menu), centred, each with a soft drop shadow, on
## PT19-10's engraved background (SPLASH_SHADER): LOGO_GREEN, a bill-like border
## frame (two rules round a woven rope of sine strands, a medallion at each
## corner), guilloche line rosettes left, right and faintly behind the logo, a
## low-frequency paper grain and a soft vignette. All drawn here: no image, no
## real currency. 2560x1440, so 1080p and 1440p windows only ever scale it down;
## the engine shows it with boot_splash/stretch_mode Cover.
##   An optional second argument `--views=<dir>` also writes the splash scaled to
##   1366x768, 1920x1080 and 2560x1440 (bilinear, as the engine filters it).

const SIZES: Array[int] = [16, 32, 48, 64, 128, 256, 1024]
const SPLASH: Vector2i = Vector2i(2560, 1440)
## The splash draws the logo at this scale (the menu's is 1): 2.0 on 2560 is the
## same share of the screen as PT15-17's 1.5 on 1920.
const SPLASH_SCALE: float = 2.0
## The border frame's outer rule, in splash pixels from every edge: over 5 % of
## the width, so a 16:10 window (Cover crops 5 % off each side) keeps it whole.
const FRAME_INSET: float = 160.0
## Frames to wait before reading a viewport back.
const SETTLE: int = 6
## Splash view sizes written with `--views=`.
const VIEW_SIZES: Array[Vector2i] = [Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]

## The splash background, per pixel of the 2560x1440 image (`px`). Engraving
## lines are a pale green a few percent lighter than the field; each line's
## distance is measured across the curve (divided by its slope), so every line
## has the same crisp width at any angle.
const SPLASH_SHADER: String = """
shader_type canvas_item;
uniform vec2 res = vec2(2560.0, 1440.0);
uniform vec3 green = vec3(0.16, 0.38, 0.25);
uniform float inset = 160.0;
uniform float step_size = 2.0;
const float BAND = 64.0;
const vec3 PALE = vec3(0.78, 0.90, 0.76);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 1 on a line `dist` pixels away, `w` its half width, a one-pixel soft edge.
float stroke(float dist, float w) { return 1.0 - smoothstep(w - 0.6, w + 0.6, dist); }

// A ring of `copies` strands r = R + A sin(lobes a + ph), their phases spread
// over `spread` radians: a small spread leaves petals, a full turn weaves a rope.
float ring(vec2 d, float R, float A, float lobes, float spread, int copies, float w) {
	float r = length(d);
	if (r > R + A + 3.0 || r < R - A - 3.0) { return 0.0; }
	float a = atan(d.y, d.x);
	float most = 0.0;
	for (int k = 0; k < copies; k++) {
		float ph = float(k) * spread / float(copies);
		float c = R + A * sin(lobes * a + ph);
		float slope = A * lobes * cos(lobes * a + ph);
		float across = abs(r - c) / sqrt(1.0 + pow(slope / max(r, 1.0), 2.0));
		most = max(most, stroke(across, w));
	}
	return most;
}
// A rosette of size S: an outer flower of 9 petals, a woven band round its
// heart and a 6-petal star in the middle.
float rosette(vec2 d, float S, float w) {
	float ink = ring(d, 0.70 * S, 0.28 * S, 9.0, 3.1415927, 8, w);
	ink = max(ink, ring(d, 0.36 * S, 0.06 * S, 18.0, 6.2831853, 6, w));
	ink = max(ink, ring(d, 0.17 * S, 0.11 * S, 6.0, 3.1415927, 6, w));
	return ink;
}

void fragment() {
	vec2 px = UV * res;
	vec3 col = green;
	// Paper: low-frequency mottling and a soft grain (no per-pixel noise, which
	// would cost the PNG its compression).
	float grain = 0.65 * vnoise(px / 150.0) + 0.35 * vnoise(px / 55.0 + 17.0);
	col *= 1.0 + (grain - 0.5) * 0.07;
	float ink = 0.0;
	float to_edge = min(min(px.x, res.x - px.x), min(px.y, res.y - px.y));
	float t = to_edge - inset;
	vec2 c_in = vec2(inset + BAND * 0.5);
	// The four corner medallions sit over the rope's seams.
	vec2 corner = vec2(px.x < res.x * 0.5 ? c_in.x : res.x - c_in.x, px.y < res.y * 0.5 ? c_in.y : res.y - c_in.y);
	float to_corner = length(px - corner);
	if (to_corner < BAND * 0.95) {
		ink = 0.30 * stroke(abs(to_corner - BAND * 0.86), 1.1);
		ink = max(ink, 0.22 * rosette(px - corner, BAND * 0.78, 0.8));
	} else if (t > -3.0 && t < BAND + 14.0) {
		// The frame: an outer rule, the rope, an inner rule and a hairline inside it.
		ink = 0.30 * max(stroke(abs(t), 1.2), stroke(abs(t - BAND), 1.2));
		ink = max(ink, 0.20 * stroke(abs(t - BAND - 10.0), 0.7));
		if (t > 4.0 && t < BAND - 4.0) {
			bool along_x = min(px.y, res.y - px.y) <= min(px.x, res.x - px.x);
			float s = along_x ? px.x : px.y;
			float most = 0.0;
			for (int k = 0; k < 6; k++) {
				float ph = float(k) * 6.2831853 / 6.0;
				float amp = BAND * 0.5 - 7.0;
				float f = 0.045;
				float wave = BAND * 0.5 + amp * sin(s * f + ph);
				float across = abs(t - wave) / sqrt(1.0 + pow(amp * f * cos(s * f + ph), 2.0));
				most = max(most, stroke(across, 0.8));
			}
			ink = max(ink, 0.22 * most);
		}
	} else if (t >= BAND + 14.0) {
		// Inside the frame: rosettes left and right, a wide faint one behind the logo.
		ink = 0.20 * rosette(px - vec2(480.0, 720.0), 225.0, 0.9);
		ink = max(ink, 0.20 * rosette(px - vec2(res.x - 480.0, 720.0), 225.0, 0.9));
		ink = max(ink, 0.11 * rosette(px - vec2(res.x * 0.5, 705.0), 470.0, 1.1));
	}
	col = mix(col, PALE, ink);
	// Vignette: darker toward the corners, a touch lighter in the middle.
	vec2 q = (px / res - 0.5) * vec2(res.x / res.y, 1.0);
	float v = length(q) / length(vec2(res.x / res.y, 1.0) * 0.5);
	col *= (1.0 - 0.36 * smoothstep(0.3, 1.05, v)) * (1.0 + 0.05 * (1.0 - smoothstep(0.0, 0.55, v)));
	// Every channel on a coarser step so the PNG stays under 1 MB; the grain
	// breaks up the bands this would leave in the vignette.
	col = floor(col * 255.0 / step_size + 0.5) * step_size / 255.0;
	COLOR = vec4(col, 1.0);
}
"""

## The logo's soft drop shadow: a blurred rounded box, per pixel.
const SHADOW_SHADER: String = """
shader_type canvas_item;
uniform vec2 box = vec2(528.0, 200.0);
uniform float margin = 40.0;
uniform float radius = 14.0;
void fragment() {
	vec2 p = UV * (box + 2.0 * margin) - margin - box * 0.5;
	vec2 q = abs(p) - box * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-margin * 0.35, margin, d);
	COLOR = vec4(0.02, 0.07, 0.04, a * a * 0.6);
}
"""

var _out: String = "res://art/icon"
var _frames: int = 0
## [size, design, viewport] per icon, and the splash viewport.
var _jobs: Array[Array] = []
var _splash: SubViewport = null
## The logo sign in the splash, and where `--views=` writes the scaled splashes.
var _sign: Control = null
var _views_dir: String = ""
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
	if args.size() > 1 and args[1].begins_with("--views="):
		_views_dir = args[1].trim_prefix("--views=")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_views_dir))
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
	if _frames == 2:
		# The plate (child 0 of the sign) and the strap (child 2), laid out by now.
		var plate: Control = _sign.get_child(0) as Control
		var strap: Control = _sign.get_child(2) as Control
		_soft_shadow(strap, 16.0, 4.0, Vector2(5.0, 8.0))
		_soft_shadow(plate, 34.0, 14.0, Vector2(9.0, 15.0))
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
		var splash_path: String = _out.path_join("splash.png")
		splash.save_png(splash_path)
		var bytes: int = FileAccess.get_file_as_bytes(splash_path).size()
		print("saved splash.png ", splash.get_size(), " ", bytes, " bytes")
		if _views_dir != "":
			splash.save_png(_views_dir.path_join("splash_full.png"))
			for at: Vector2i in VIEW_SIZES:
				var shown: Image = splash.duplicate() as Image
				shown.resize(at.x, at.y, Image.INTERPOLATE_BILINEAR)
				shown.save_png(_views_dir.path_join("splash_%d.png" % at.x))
				print("saved view splash_%d.png" % at.x)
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
	var engraving: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = SPLASH_SHADER
	engraving.shader = shader
	var g: Color = MainMenu.LOGO_GREEN
	engraving.set_shader_parameter("res", Vector2(SPLASH))
	engraving.set_shader_parameter("green", Vector3(g.r, g.g, g.b))
	engraving.set_shader_parameter("inset", FRAME_INSET)
	back.material = engraving
	view.add_child(back)
	_menu = MainMenu.new()
	var sign: Control = _menu._build_title()
	sign.theme = UiTheme.current()  # the strap's PLATE look lives in the menu theme
	var half: Vector2 = Vector2(SPLASH) / SPLASH_SCALE * 0.5
	sign.position = half - Vector2(MainMenu.LEFT_WIDTH, 330.0) * 0.5 + Vector2(0.0, -6.0)
	view.add_child(sign)
	_sign = sign
	return view

## A soft shadow under one part of the sign (the bill plate or the strap), drawn
## behind the whole sign, turned and placed as the part is. Called once the
## sign has been laid out, so the strap knows its size.
func _soft_shadow(part: Control, margin: float, radius: float, offset: Vector2) -> void:
	var shade: ColorRect = ColorRect.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = SHADOW_SHADER
	material.shader = shader
	material.set_shader_parameter("box", part.size)
	material.set_shader_parameter("margin", margin)
	material.set_shader_parameter("radius", radius)
	shade.material = material
	shade.size = part.size + Vector2(margin, margin) * 2.0
	shade.position = part.position - Vector2(margin, margin) + offset
	shade.pivot_offset = part.pivot_offset + Vector2(margin, margin)
	shade.rotation = part.rotation
	_sign.add_child(shade)
	_sign.move_child(shade, 0)
