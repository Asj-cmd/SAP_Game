extends SceneTree
## PT17-2: draws the banknote textures for the cash bundle and writes them to
## art/textures/cash/, then quits. Run WINDOWED (the lettering is a real render;
## headless draws nothing), through node:  node autobuild/make_cash_textures.mjs
##   godot --path godot --script res://tools/make_cash_textures.gd -- <out dir>
##
## A made-up note (REVIEW), no real currency: "BANK OF THE FEUD", "100" in the
## four corners, an oval portrait of a blank-faced mannequin, engraved lines.
##   note.png      512x320  an atlas: rows 0-255 the note's face (top and bottom
##                          of every slab), rows 256-319 the strip for the
##                          stack's sides (pale note edges, dark gaps between),
##                          which runs ONCE round a slab and wraps seamlessly.
##                          One texture, so face and sides are one material and
##                          the bundle stays two draws (the approach view's gate).
##   band.png      256x64   the tan paper strap with the amount; its right end
##                          (u 0.75-1) is the round ink stamp the seal box shows
## Each is computed per pixel at twice its size (engraving: lines whose width
## follows a tone), the lettering drawn over it in a SubViewport, then halved.
## The middle of the note (u 0.38-0.62) is under the band on every bundle, so
## the portrait sits left and the title and the big 100 right.

const PAPER: Color = Color(0.66, 0.70, 0.58)
const PAPER_LIGHT: Color = Color(0.73, 0.76, 0.64)
const INK: Color = Color(0.28, 0.34, 0.30)
const SERIAL_INK: Color = Color(0.50, 0.24, 0.20)
const BAND_TAN: Color = Color(0.80, 0.68, 0.50)
const BAND_INK: Color = Color(0.30, 0.22, 0.15)
const STAMP_INK: Color = Color(0.58, 0.20, 0.16)
const EDGE_GAP: Color = Color(0.30, 0.35, 0.31)
## Final sizes; everything is drawn at twice these.
const NOTE: Vector2i = Vector2i(512, 256)
## The side strip under the face in the same file.
const STRIP_H: int = 64
const BAND: Vector2i = Vector2i(256, 64)
## Notes across the strip (one slab's thickness).
const EDGE_NOTES: int = 12
## Note layout at 2x (1024 x 512).
const FRAME_OUT: float = 16.0
const FRAME_IN: float = 46.0
const OVAL_C: Vector2 = Vector2(244.0, 262.0)
const OVAL_R: Vector2 = Vector2(104.0, 148.0)
const OVAL_RING: float = 14.0
const CORNER: Vector2 = Vector2(120.0, 70.0)
const ROSETTE_C: Vector2 = Vector2(830.0, 300.0)
const STAMP_C: Vector2 = Vector2(448.0, 64.0)
const STAMP_R: float = 52.0
const SETTLE: int = 6

var _out: String = "res://art/textures/cash"
var _frames: int = 0
## [file name, final size, viewport]
var _jobs: Array[Array] = []

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var started: int = Time.get_ticks_msec()
	_jobs.append(["note.png", NOTE + Vector2i(0, STRIP_H), _viewport(_note_base(), _note_letters)])
	_jobs.append(["band.png", BAND, _viewport(_band_base(), _band_letters)])
	print("drawn in %d ms" % (Time.get_ticks_msec() - started))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == SETTLE:
		for job: Array in _jobs:
			var size: Vector2i = job[1]
			var image: Image = (job[2] as SubViewport).get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			image.save_png(_out.path_join(job[0]))
			print("saved %s %s" % [job[0], image.get_size()])
		return true
	return _frames > 60

## A SubViewport showing `base` with `letters` drawn over it (a Control's draw).
func _viewport(base: Image, letters: Callable) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = base.get_size()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ImageTexture.create_from_image(base)
	picture.size = Vector2(base.get_size())
	view.add_child(picture)
	if letters.is_valid():
		var over: Control = Control.new()
		over.size = Vector2(base.get_size())
		over.draw.connect(func() -> void: letters.call(over))
		view.add_child(over)
	return view

# ---------------------------------------------------------------- the note

func _note_base() -> Image:
	var w: int = NOTE.x * 2
	var h: int = NOTE.y * 2
	var image: Image = Image.create(w, h + STRIP_H * 2, false, Image.FORMAT_RGB8)
	for y: int in h:
		for x: int in w:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			image.set_pixel(x, y, _note_pixel(p, w, h))
	image.blit_rect(_edge_base(w, STRIP_H * 2), Rect2i(0, 0, w, STRIP_H * 2), Vector2i(0, h))
	return image

func _note_pixel(p: Vector2, w: int, h: int) -> Color:
	# Paper: lighter in the middle, a faint fibre noise.
	var centre: Vector2 = Vector2(w, h) * 0.5
	var fall: float = clampf((p - centre).length() / centre.length(), 0.0, 1.0)
	var paper: Color = PAPER_LIGHT.lerp(PAPER, fall * fall)
	paper = paper.darkened((_hash(p) - 0.5) * 0.05)
	var ink: float = 0.0
	var inner: Rect2 = Rect2(Vector2(FRAME_IN, FRAME_IN), Vector2(w, h) - Vector2(FRAME_IN, FRAME_IN) * 2.0)
	var to_edge: float = minf(minf(p.x, w - p.x), minf(p.y, h - p.y))
	if to_edge < FRAME_OUT - 2.0:
		# A clean margin round the print, shading toward the stack-edge tone at
		# the rim: the slabs' offsets show thin ledges of it, and a pale rim lit
		# by the sun sparkled along them at chase distance.
		var rim: Color = paper.lerp(EDGE_GAP, 0.7)
		return rim.lerp(paper, smoothstep(0.0, 1.0, to_edge / (FRAME_OUT - 2.0)))
	if to_edge <= FRAME_IN:
		ink = _rope(p, to_edge, w, h)
	else:
		# Background: fine wavy lines across the whole field.
		var f: float = (p.y + 6.0 * sin(p.x * 0.021) + 3.0 * sin(p.x * 0.057 + p.y * 0.013)) / 7.0
		ink = 0.22 * _line(f, 0.16)
		# The corner panels hold the 100s: plain, with a thin rule.
		for corner: Vector2 in [inner.position, Vector2(inner.end.x - CORNER.x, inner.position.y),
				Vector2(inner.position.x, inner.end.y - CORNER.y), inner.end - CORNER]:
			var box: Rect2 = Rect2(corner, CORNER)
			if box.has_point(p):
				var rim: float = minf(minf(p.x - box.position.x, box.end.x - p.x), minf(p.y - box.position.y, box.end.y - p.y))
				ink = 0.9 if rim < 3.0 else 0.12 * _line((p.x + p.y) / 5.0, 0.2)
				return paper.lerp(INK, ink)
		# Rosettes: one in the middle (under the band), one behind the big 100.
		ink = maxf(ink, _rosette(p - Vector2(w * 0.5, h * 0.5), 120.0, 18.0, 9))
		ink = maxf(ink, 0.8 * _rosette(p - ROSETTE_C, 92.0, 14.0, 11))
		# A thin rule round the field, inside the rope.
		if absf(to_edge - FRAME_IN - 4.0) < 1.0:
			ink = 1.0
		ink = maxf(ink, _portrait(p))
	return paper.lerp(INK, clampf(ink, 0.0, 1.0))

## The rope border: six strands of a sine braid between two rules.
func _rope(p: Vector2, to_edge: float, w: int, h: int) -> float:
	var t: float = to_edge - FRAME_OUT
	var band: float = FRAME_IN - FRAME_OUT
	if t < 2.5 or t > band - 2.5:
		return 1.0
	# Along the border: x on the long sides, y on the short ones, so each strand
	# runs round the note.
	var top_bottom: bool = minf(p.y, h - p.y) <= minf(p.x, w - p.x)
	var s: float = p.x if top_bottom else p.y
	var most: float = 0.0
	for k: int in 6:
		var wave: float = band * 0.5 + (band * 0.5 - 5.0) * sin(s * 0.11 + TAU * k / 6.0)
		most = maxf(most, 1.0 - smoothstep(0.6, 1.8, absf(t - wave)))
	return most * 0.85

## An epitrochoid rosette centred on `d`'s origin: rings of waves.
func _rosette(d: Vector2, radius: float, amp: float, lobes: int) -> float:
	var r: float = d.length()
	if r > radius + amp + 2.0:
		return 0.0
	var a: float = d.angle()
	var most: float = 0.0
	for k: int in 7:
		var base: float = radius * (0.35 + 0.1 * k)
		var curve: float = base + amp * (0.4 + 0.1 * k) * sin(lobes * a + k * 0.9)
		most = maxf(most, 1.0 - smoothstep(0.5, 1.6, absf(r - curve)))
	return most * 0.75

## The oval portrait: a ring frame, a hatched sky, and an engraved mannequin bust
## (egg head, neck, shoulders), lit from the upper left. No face.
func _portrait(p: Vector2) -> float:
	var q: Vector2 = (p - OVAL_C) / OVAL_R
	var oval: float = q.length()
	var ring_in: float = 1.0
	var ring_out: float = 1.0 + OVAL_RING / OVAL_R.x
	if oval > ring_out + 0.02:
		return 0.0
	if oval >= ring_in:
		# The frame: rules at both edges, close radial ticks between.
		var edge: float = minf(oval - ring_in, ring_out - oval) * OVAL_R.x
		if edge < 1.6:
			return 1.0
		var a: float = q.angle()
		return 0.75 * _line(a * 160.0 / TAU, 0.35)
	# Inside: horizontal hatching, light at the top, the bust over it.
	var sky: float = 0.18 + 0.12 * clampf(q.y + 0.5, 0.0, 1.0)
	var ink: float = _engrave(p.y / 5.0, sky)
	# Head: an egg, wider at the crown.
	var head_c: Vector2 = OVAL_C + Vector2(0.0, -30.0)
	var head_r: Vector2 = Vector2(62.0, 78.0)
	var hy: float = (p.y - head_c.y) / head_r.y
	var hrx: float = head_r.x * (1.0 - 0.12 * hy)
	var hq: Vector2 = Vector2((p.x - head_c.x) / hrx, hy)
	# Shoulders: a wide half-ellipse rising from the oval's foot.
	var sh_c: Vector2 = OVAL_C + Vector2(0.0, 160.0)
	var sq: Vector2 = (p - sh_c) / Vector2(122.0, 100.0)
	var neck: bool = absf(p.x - OVAL_C.x) < 30.0 and p.y > head_c.y + head_r.y * 0.6 and p.y < sh_c.y - 90.0
	var light: Vector3 = Vector3(-0.55, -0.55, 0.63).normalized()
	if hq.length() <= 1.0:
		var n: Vector3 = Vector3(hq.x, hq.y, sqrt(maxf(0.0, 1.0 - hq.length_squared())))
		var tone: float = 0.18 + 0.62 * (1.0 - clampf(n.dot(light), 0.0, 1.0))
		# Lines that follow the egg's curve (contour hatching).
		var line: float = _engrave((p.y + 10.0 * hq.x * hq.x) / 4.0, tone)
		var rim: float = (1.0 - hq.length()) * head_r.x
		return 1.0 if rim < 1.6 else line
	if neck:
		var nx: float = (p.x - OVAL_C.x) / 30.0
		var neck_tone: float = 0.45 + 0.3 * nx
		if absf(absf(p.x - OVAL_C.x) - 29.0) < 1.2:
			return 1.0
		return _engrave((p.y + 4.0 * nx * nx) / 4.0, neck_tone)
	if sq.length() <= 1.0 and p.y <= sh_c.y:
		var sn: Vector3 = Vector3(sq.x, sq.y, sqrt(maxf(0.0, 1.0 - sq.length_squared())))
		var sh_tone: float = 0.3 + 0.55 * (1.0 - clampf(sn.dot(light), 0.0, 1.0))
		var rim_s: float = (1.0 - sq.length()) * 100.0
		if rim_s < 1.6:
			return 1.0
		# Diagonal hatching for the jacket.
		return _engrave((p.x * 0.6 + p.y) / 4.5, sh_tone)
	return ink

## A line pattern along `f` (one line per unit) whose ink width is `tone`.
func _engrave(f: float, tone: float) -> float:
	var d: float = absf(fposmod(f, 1.0) - 0.5) * 2.0  # 0 at the line's middle
	return 1.0 - smoothstep(tone - 0.12, tone + 0.12, d)

## A thin line once per unit of `f`, `width` a fraction of the period.
func _line(f: float, width: float) -> float:
	var d: float = absf(fposmod(f, 1.0) - 0.5) * 2.0
	return 1.0 - smoothstep(width * 0.5, width, 1.0 - d)

func _hash(p: Vector2) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)

func _note_letters(on: Control) -> void:
	var w: float = NOTE.x * 2.0
	var h: float = NOTE.y * 2.0
	var anton: Font = UiTheme.display_font()
	var bold: Font = UiTheme.body_bold()
	var inner: Rect2 = Rect2(Vector2(FRAME_IN, FRAME_IN), Vector2(w, h) - Vector2(FRAME_IN, FRAME_IN) * 2.0)
	# 100 in each corner panel.
	for corner: Vector2 in [inner.position, Vector2(inner.end.x - CORNER.x, inner.position.y),
			Vector2(inner.position.x, inner.end.y - CORNER.y), inner.end - CORNER]:
		_centred(on, anton, "100", Rect2(corner, CORNER), 54, INK)
	# The title across the top of the right half, the big 100 under it.
	var right: Rect2 = Rect2(Vector2(640.0, inner.position.y + 10.0), Vector2(inner.end.x - CORNER.x - 650.0, 48.0))
	_centred(on, anton, "BANK OF THE FEUD", right, 44, INK)
	on.draw_line(Vector2(right.position.x + 10.0, right.end.y + 6.0), Vector2(right.end.x - 10.0, right.end.y + 6.0), INK, 2.0)
	_centred(on, anton, "100", Rect2(Vector2(690.0, 190.0), Vector2(280.0, 170.0)), 150, INK, 5)
	_centred(on, bold, "ONE HUNDRED FEUDS", Rect2(Vector2(660.0, 372.0), Vector2(340.0, 30.0)), 22, INK)
	# The serial number, in a reddish ink, top left inside the field.
	_centred(on, bold, "FD 0412 7731", Rect2(Vector2(inner.position.x + CORNER.x + 30.0, inner.position.y + 14.0), Vector2(200.0, 28.0)), 20, SERIAL_INK)
	_centred(on, bold, "FD 0412 7731", Rect2(Vector2(inner.end.x - CORNER.x - 230.0, inner.end.y - 42.0), Vector2(200.0, 28.0)), 20, SERIAL_INK)
	# A small caption under the portrait.
	_centred(on, bold, "THE FOUNDER", Rect2(Vector2(OVAL_C.x - 100.0, OVAL_C.y + OVAL_R.y + 18.0), Vector2(200.0, 24.0)), 17, INK)

## `text` centred in `box` (cap height centred), optionally with an outline in
## the paper colour so it stands off the engraving.
func _centred(on: Control, font: Font, text: String, box: Rect2, size: int, colour: Color, halo: int = 0) -> void:
	var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var fit: int = size
	if measured.x > box.size.x:
		fit = int(size * box.size.x / measured.x)
		measured = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit)
	var cap: float = font.get_ascent(fit) * 0.72
	var at: Vector2 = Vector2(box.position.x + (box.size.x - measured.x) * 0.5, box.position.y + (box.size.y + cap) * 0.5)
	if halo > 0:
		on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, halo * 2, PAPER_LIGHT)
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, colour)

func _font(path: String) -> Font:
	# Read from the .ttf itself: through `load` Anton came out as missing-glyph
	# boxes in this run (its imported data, unlike Inter's, was not usable).
	var file: FontFile = FontFile.new()
	if file.load_dynamic_font(ProjectSettings.globalize_path(path)) != OK:
		return ThemeDB.fallback_font
	return file

# ---------------------------------------------------------------- the edges

## Stacked note edges: a pale line per note with a dark gap, each note a little
## wavy and its own brightness. Wraps across (whole waves) and down (whole notes).
func _edge_base(w: int, h: int) -> Image:
	var pitch: float = float(h) / EDGE_NOTES
	var image: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1702
	var shade: Array[float] = []
	var phase: Array[float] = []
	var waves: Array[int] = []
	for i: int in EDGE_NOTES:
		shade.append(rng.randf_range(-0.07, 0.07))
		phase.append(rng.randf_range(0.0, TAU))
		waves.append(rng.randi_range(3, 7))
	for y: int in h:
		for x: int in w:
			var u: float = float(x) / w
			var best: Color = EDGE_GAP
			for i: int in EDGE_NOTES:
				var mid: float = (i + 0.5) * pitch + 0.5 * sin(TAU * waves[i] * u + phase[i])
				var d: float = absf(fposmod(y + 0.5 - mid + h * 0.5, float(h)) - h * 0.5)
				var cover: float = 1.0 - smoothstep(pitch * 0.36, pitch * 0.46, d)
				if cover > 0.0:
					var paper: Color = PAPER_LIGHT.lightened(maxf(shade[i], 0.0)).darkened(maxf(-shade[i], 0.0))
					# The very edge of each note a touch lighter (the paper's lip).
					paper = paper.lightened(0.06 * (1.0 - smoothstep(0.0, pitch * 0.2, d)))
					best = EDGE_GAP.lerp(paper, cover)
					break
			image.set_pixel(x, y, best)
	return image

# ---------------------------------------------------------------- the band

func _band_base() -> Image:
	var w: int = BAND.x * 2
	var h: int = BAND.y * 2
	var image: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in h:
		for x: int in w:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var paper: Color = BAND_TAN.darkened((_hash(p) - 0.5) * 0.06)
			var ink: float = 0.0
			# Two rules near each long edge, a row of dots between them.
			for edge_y: float in [10.0, 18.0, h - 10.0, h - 18.0]:
				if absf(p.y - edge_y) < 1.3:
					ink = 1.0
			if absf(absf(p.y - h * 0.5) - (h * 0.5 - 14.0)) < 2.5 and fposmod(p.x, 8.0) < 3.0:
				ink = 0.8
			var colour: Color = paper.lerp(BAND_INK, ink)
			# The stamp: a red ink ring at the right end.
			var d: float = p.distance_to(STAMP_C)
			if d < STAMP_R + 2.0:
				var ring: float = 1.0 if (absf(d - STAMP_R + 3.0) < 3.0 or absf(d - STAMP_R + 12.0) < 1.5) else 0.0
				# Worn ink: a few gaps.
				ring *= 1.0 if _hash(p * 0.37) > 0.12 else 0.4
				colour = paper.lerp(STAMP_INK, ring * 0.9)
			image.set_pixel(x, y, colour)
	return image

func _band_letters(on: Control) -> void:
	var anton: Font = UiTheme.display_font()
	var bold: Font = UiTheme.body_bold()
	var h: float = BAND.y * 2.0
	_centred(on, anton, "100 x 100", Rect2(Vector2(40.0, 24.0), Vector2(304.0, h - 48.0)), 58, BAND_INK)
	_centred(on, bold, "10,000", Rect2(Vector2(330.0, 30.0), Vector2(60.0, 30.0)), 18, BAND_INK)
	_centred(on, bold, "FEUDS", Rect2(Vector2(330.0, 66.0), Vector2(60.0, 30.0)), 18, BAND_INK)
	_centred(on, anton, "100", Rect2(STAMP_C - Vector2(34.0, 24.0), Vector2(68.0, 48.0)), 40, STAMP_INK)
