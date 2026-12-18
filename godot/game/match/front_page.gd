class_name FrontPage
extends Control
## PT15-15 (REVIEW): the newspaper front page that ends the match's end sequence
## (EndSequence): the family photo (PT17-5's flash frame) under an invented
## masthead, today's date, the win caption as the headline, a photo caption
## naming who played, and a Classifieds box with a small photo of the losers on
## the kerb and the loss caption. A cream newsprint sheet, black type, a slight
## tilt. Beside it "Save picture" (a PNG of the sheet into the player's Pictures/
## Cash Grab folder, this machine only, never sent; then "Open folder") and
## "Continue". Words from words.cfg (`front_*`); captions from content/end_captions.cfg.
## PT17-6 (REVIEW): the sheet is laid out once at DESIGN size inside its own
## SubViewport (stretched, so its type is rasterised at the size it is drawn), shown
## on screen as a texture, and rendered again at SAVE_WIDTH for the saved picture.
## It spins in (SPIN), then a red "RICH!" rubber stamp thumps onto the photo's
## corner (STAMP_AT) with a small shake. Sounds: EndSequence's &"front_page" (the
## whoosh) as it opens, &"page_stamp" as the stamp lands (`take_cues`).
## Presentation only: nothing here reads or writes a world.

## Saving a picture, a click or "Continue": EndSequence holds the page / ends.
signal held
signal continue_pressed

## The sheet: this share of the screen's height, this wide for its height, and
## at least SIDE_ROOM px free on each side (the buttons go on the right).
## PT17-6 (REVIEW): 0.88 -> 0.85.
const PAPER_HEIGHT_SHARE: float = 0.85
const PAPER_ASPECT: float = 1.15
const SIDE_ROOM: float = 250.0
## PT17-6: the sheet's own layout size (the old sheet at 1600x900), drawn at any
## size by stretching its SubViewport; the type sizes below are in these units.
const DESIGN: Vector2i = Vector2i(912, 793)
## PT17-6 (REVIEW): the saved picture's width in pixels (height by DESIGN's aspect).
const SAVE_WIDTH: int = 2400
const PAD: float = 26.0
const MASTHEAD_SIZE: int = 56
const HEADLINE_SIZE: int = 32
const BODY_SIZE: int = 15
const SMALL_SIZE: int = 13
## The headline may wrap to this many lines (a test holds every caption to it).
const HEADLINE_LINES: int = 3
const TILT_DEG: float = -1.2
const FADE: float = 0.3
## PT17-6 (REVIEW): the spin-in: from SPIN_FROM of its size and SPIN_TURNS whole
## turns past its tilt to the tilt, over SPIN, easing out.
const SPIN: float = 1.0
const SPIN_FROM: float = 0.08
const SPIN_TURNS: float = 2.0
## The stamp lands this long after the page opens, dropping from STAMP_FROM of its
## size over STAMP_DROP; the sheet shakes SHAKE_PX for SHAKE after it lands.
const STAMP_AT: float = 1.25
const STAMP_DROP: float = 0.12
const STAMP_FROM: float = 1.6
const SHAKE: float = 0.15
const SHAKE_PX: float = 6.0
## The stamp: this share of the sheet's width, turned STAMP_DEG, in STAMP_INK.
const STAMP_WIDTH_SHARE: float = 0.3
const STAMP_DEG: float = -12.0
const STAMP_INK: Color = Color(0.78, 0.1, 0.08, 0.85)
## The losers' small photo in the Classifieds (DESIGN units).
const KERB_PHOTO: Vector2 = Vector2(150.0, 100.0)
const INK: Color = Color(0.09, 0.09, 0.09)
const INK_SOFT: Color = Color(0.3, 0.29, 0.27)
const NEWSPRINT: Color = Color(0.94, 0.92, 0.85)
const NEWSPRINT_DARK: Color = Color(0.88, 0.86, 0.78)
## PT17-1 (REVIEW): 0.88 until now, but never drawn (the page had no size), so
## every playtest saw the frozen scene round the sheet; now a light dim keeps it.
const BACKDROP: Color = Color(0.07, 0.07, 0.08, 0.4)
const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]
## Time's weekday: 0 is Sunday.
const DAYS: Array[String] = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const PICTURE_FOLDER: String = "Cash Grab"

## The worn rubber: holes where a two-octave value noise of the stamp's own
## coordinates is under `wear`, so the screen and the saved picture match.
const STAMP_SHADER: String = """
shader_type canvas_item;
uniform float wear = 0.36;
varying vec2 local;
void vertex() { local = VERTEX; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float n = noise(local * 0.07) * 0.55 + noise(local * 0.31) * 0.3 + noise(local * 1.1) * 0.15;
	COLOR.a *= smoothstep(wear - 0.04, wear + 0.04, n);
}
"""

## PT18-6 (REVIEW): the tilted sheet's edges, anti-aliased. The sheet is a texture
## on a turned quad, drawn with no multisampling, so its opaque edge stepped. Here
## the quad fades out over its outer `edge_px` real pixels (the UV's change per
## screen pixel gives the distance to the edge in screen pixels, so it holds at any
## window size, scale and spin), over the shadow panel, inset under it. The
## texture itself, and so the saved picture, stays opaque to its straight edges.
const EDGE_PX: float = 2.0
const EDGE_SHADER: String = """
shader_type canvas_item;
uniform float edge_px = 2.0;
void fragment() {
	vec2 to_edge = min(UV, vec2(1.0) - UV);
	vec2 per_px = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y))));
	vec2 px = to_edge / max(per_px, vec2(1e-6));
	COLOR.a *= clamp(min(px.x, px.y) / edge_px, 0.0, 1.0);
}
"""

## The "RICH!" stamp: a rounded double border and the word, drawn in one colour.
class StampMark extends Control:
	var word: String = "RICH!"
	var font: Font = null
	func _draw() -> void:
		var box: Rect2 = Rect2(Vector2.ZERO, size)
		var ink: Color = FrontPage.STAMP_INK
		var outer: StyleBoxFlat = StyleBoxFlat.new()
		outer.draw_center = false
		outer.border_color = ink
		outer.set_border_width_all(int(size.y * 0.07))
		outer.set_corner_radius_all(int(size.y * 0.14))
		draw_style_box(outer, box)
		var inner: StyleBoxFlat = StyleBoxFlat.new()
		inner.draw_center = false
		inner.border_color = ink
		inner.set_border_width_all(maxi(int(size.y * 0.025), 2))
		inner.set_corner_radius_all(int(size.y * 0.08))
		draw_style_box(inner, box.grow(-size.y * 0.13))
		if font == null:
			return
		var text_size: int = int(size.y * 0.58)
		var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var fit: float = minf(1.0, size.x * 0.8 / maxf(wide, 1.0))
		text_size = int(text_size * fit)
		wide = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
		var base: float = size.y * 0.5 + (font.get_ascent(text_size) - font.get_descent(text_size)) * 0.5
		draw_string(font, Vector2((size.x - wide) * 0.5, base), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, ink)

var _vp: SubViewport = null
var _sheet: Control = null
var _view: TextureRect = null
## The sheet's shadow and the newsprint fill under its faded edge.
var _shadow: Panel = null
var _paper: PanelContainer = null
var _masthead: Label = null
var _date: Label = null
var _edition: Label = null
var _headline: Label = null
var _photo: TextureRect = null
var _caption: Label = null
var _kerb: TextureRect = null
var _kerb_frame: PanelContainer = null
var _classified: Label = null
var _stamp: StampMark = null
var _buttons: VBoxContainer = null
var _status: Label = null
var _save: Button = null
var _open_folder: Button = null
var _fade: float = 0.0
## Seconds since `open`; the spin, the stamp and the shake run off it.
var _clock: float = 0.0
var _stamped: bool = false
var _saving: bool = false
var _saved_path: String = ""
var _cues: Array[StringName] = []
var _auto_saved: bool = false
## Frames left to lay the buttons out again (after a save changes the column).
var _relayout: int = 0

func _ready() -> void:
	# PT17-1: anchors AND offsets. `set_anchors_preset` alone, called here (already in
	# the tree), kept the page's zero rect by setting the offsets to minus the window's
	# size at start, so the page was (window now - window at start): 0x0 until the
	# window changed, 320x180 after a 1600x900 -> 1920x1080 fullscreen switch (the
	# small sheet, the black box and the off-screen buttons the user saw).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.current()
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_sheet()
	# On screen: a holder (spun, scaled, shaken) with the sheet's shadow and the
	# SubViewport's picture of it.
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_shadow = Panel.new()
	var sheet: StyleBoxFlat = StyleBoxFlat.new()
	sheet.bg_color = NEWSPRINT
	sheet.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sheet.shadow_size = 14
	sheet.shadow_offset = Vector2(6.0, 8.0)
	# StyleBoxFlat anti-aliases its fill only with rounded corners.
	sheet.anti_aliasing = true
	sheet.set_corner_radius_all(1)
	_shadow.add_theme_stylebox_override("panel", sheet)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_shadow)
	_shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = TextureRect.new()
	_view.texture = _vp.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var edge: ShaderMaterial = ShaderMaterial.new()
	var edge_shader: Shader = Shader.new()
	edge_shader.code = EDGE_SHADER
	edge.shader = edge_shader
	edge.set_shader_parameter(&"edge_px", EDGE_PX)
	_view.material = edge
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The buttons, right of the sheet.
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 12)
	add_child(_buttons)
	_save = Button.new()
	_save.text = Words.say(&"front_save", "Save picture")
	_save.theme_type_variation = UiTheme.PRIMARY_BUTTON
	_save.add_theme_font_size_override("font_size", 26)
	_save.pressed.connect(save_picture)
	_buttons.add_child(_save)
	var go_on: Button = Button.new()
	go_on.text = Words.say(&"front_continue", "Continue")
	go_on.add_theme_font_size_override("font_size", 24)
	go_on.pressed.connect(func() -> void: continue_pressed.emit())
	_buttons.add_child(go_on)
	_status = _label(UiTheme.body_font(), SMALL_SIZE, NEWSPRINT, HORIZONTAL_ALIGNMENT_LEFT)
	# PT17-7: never wrapped (a path broke mid-word at 1366); `saved_text` puts the
	# folder and the file name on lines of their own.
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status.custom_minimum_size = Vector2(BUTTONS_WIDTH, 0.0)
	_buttons.add_child(_status)
	# PT17-6: shown once a picture is saved; opens the folder with the file picked.
	_open_folder = Button.new()
	_open_folder.text = Words.say(&"front_open_folder", "Open folder")
	_open_folder.add_theme_font_size_override("font_size", 20)
	_open_folder.visible = false
	_open_folder.pressed.connect(func() -> void:
		held.emit()
		if _saved_path != "" and not PlayerSettings._transient():
			OS.shell_show_in_file_manager(_saved_path))
	_buttons.add_child(_open_folder)
	UiTheme.animate_buttons(_buttons)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)

## The sheet's content, laid out at DESIGN size in its own SubViewport.
func _build_sheet() -> void:
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.gui_disable_input = true
	_vp.size = DESIGN
	_vp.size_2d_override = DESIGN
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_paper = PanelContainer.new()
	_paper.theme = UiTheme.current()
	var sheet: StyleBoxFlat = StyleBoxFlat.new()
	sheet.bg_color = NEWSPRINT
	sheet.content_margin_left = PAD
	sheet.content_margin_right = PAD
	sheet.content_margin_top = PAD * 0.7
	sheet.content_margin_bottom = PAD * 0.8
	_paper.add_theme_stylebox_override("panel", sheet)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_paper)
	var inner: float = float(DESIGN.x) - 2.0 * PAD
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_paper.add_child(column)
	_masthead = _label(UiTheme.display_font(), MASTHEAD_SIZE, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_masthead.text = Words.say(&"front_masthead", "THE DAILY FEUD")
	column.add_child(_masthead)
	column.add_child(_rule(3.0))
	var dateline: HBoxContainer = HBoxContainer.new()
	_date = _label(UiTheme.body_bold(), SMALL_SIZE, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dateline.add_child(_date)
	_edition = _label(UiTheme.body_bold(), SMALL_SIZE, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_edition.text = Words.say(&"front_edition", "FINAL EDITION · ONE BUNDLE")
	dateline.add_child(_edition)
	column.add_child(dateline)
	column.add_child(_rule(1.0))
	_headline = _label(UiTheme.display_font(), HEADLINE_SIZE, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_headline.custom_minimum_size.x = inner
	column.add_child(_headline)
	var frame: PanelContainer = _framed(2.0)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(frame)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.custom_minimum_size = Vector2(0.0, 160.0)
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_photo)
	# The stamp rides the photo's top right corner (a TextureRect places its
	# children freely), in the SubViewport, so the saved picture has it.
	_stamp = StampMark.new()
	_stamp.word = Words.say(&"front_stamp", "RICH!")
	_stamp.font = UiTheme.display_font()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var worn: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = STAMP_SHADER
	worn.shader = shader
	_stamp.material = worn
	_stamp.size = Vector2(float(DESIGN.x) * STAMP_WIDTH_SHARE, float(DESIGN.x) * STAMP_WIDTH_SHARE * 0.4)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.rotation = deg_to_rad(STAMP_DEG)
	_stamp.visible = false
	_photo.add_child(_stamp)
	_photo.resized.connect(_place_stamp)
	_caption = _label(UiTheme.body_font(), SMALL_SIZE, INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.custom_minimum_size.x = inner
	column.add_child(_caption)
	column.add_child(_rule(1.0))
	# The bottom row: the Classifieds box (the losers' small photo and their
	# caption), and lines standing in for column text.
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 18)
	column.add_child(bottom)
	var box: PanelContainer = PanelContainer.new()
	var boxed: StyleBoxFlat = StyleBoxFlat.new()
	boxed.bg_color = NEWSPRINT_DARK
	boxed.border_color = INK
	boxed.set_border_width_all(2)
	boxed.set_content_margin_all(8.0)
	box.add_theme_stylebox_override("panel", boxed)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.8
	bottom.add_child(box)
	var classifieds: VBoxContainer = VBoxContainer.new()
	classifieds.add_theme_constant_override("separation", 4)
	box.add_child(classifieds)
	var heading: Label = _label(UiTheme.display_font(), BODY_SIZE + 1, INK, HORIZONTAL_ALIGNMENT_LEFT)
	heading.text = Words.say(&"front_classifieds", "Classifieds").to_upper()
	classifieds.add_child(heading)
	var advert: HBoxContainer = HBoxContainer.new()
	advert.add_theme_constant_override("separation", 10)
	classifieds.add_child(advert)
	_kerb_frame = _framed(1.0)
	_kerb_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	advert.add_child(_kerb_frame)
	_kerb = TextureRect.new()
	_kerb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_kerb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_kerb.custom_minimum_size = KERB_PHOTO
	_kerb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kerb_frame.add_child(_kerb)
	_classified = _label(UiTheme.body_font(), SMALL_SIZE, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_classified.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_classified.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_classified.custom_minimum_size.x = inner * 0.62 - KERB_PHOTO.x - 40.0
	advert.add_child(_classified)
	var text_lines: VBoxContainer = VBoxContainer.new()
	text_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_lines.add_theme_constant_override("separation", 7)
	bottom.add_child(text_lines)
	for share: float in [1.0, 0.94, 0.98, 0.7, 1.0, 0.86, 0.92, 0.6]:
		var line: ColorRect = ColorRect.new()
		line.color = Color(INK_SOFT, 0.55)
		line.custom_minimum_size = Vector2(0.0, 4.0)
		line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		line.set_meta(&"share", share)
		text_lines.add_child(line)
	text_lines.resized.connect(func() -> void:
		for child: Node in text_lines.get_children():
			var bar: ColorRect = child as ColorRect
			bar.custom_minimum_size.x = text_lines.size.x * float(bar.get_meta(&"share")))
	_fit_paper()

## A thin ink border round a picture.
func _framed(width: float) -> PanelContainer:
	var frame: PanelContainer = PanelContainer.new()
	var border: StyleBoxFlat = StyleBoxFlat.new()
	border.bg_color = INK
	border.set_content_margin_all(width)
	frame.add_theme_stylebox_override("panel", border)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame

func _label(font: Font, font_size: int, colour: Color, align: HorizontalAlignment) -> Label:
	var made: Label = Label.new()
	if font != null:
		made.add_theme_font_override("font", font)
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", colour)
	made.add_theme_constant_override("outline_size", 0)
	made.horizontal_alignment = align
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made

func _rule(thick: float) -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = INK
	line.custom_minimum_size = Vector2(0.0, thick)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

## The sheet fills its SubViewport's layout size.
func _fit_paper() -> void:
	_paper.position = Vector2.ZERO
	_paper.custom_minimum_size = Vector2(DESIGN)
	_paper.size = Vector2(DESIGN)

## The stamp in the photo's top right corner, its turned box inside the photo
## (clear of the headline above and the sheet's edge).
func _place_stamp() -> void:
	_stamp.position = Vector2(_photo.size.x - _stamp.size.x - 26.0, 34.0)

## Shows the page: `photo` (may be null: a plain dark photo), the win caption as
## the headline, the loss caption in the Classifieds beside `kerb` (the losers on
## the kerb; null: the box has no photo), `pictured` under the photo, dated `when`
## (a Time datetime dict).
func open(photo: Texture2D, headline: String, classified: String, pictured: String, when: Dictionary,
		kerb: Texture2D = null) -> void:
	_photo.texture = photo
	_kerb.texture = kerb
	_kerb_frame.visible = kerb != null
	_headline.text = headline
	_classified.text = classified
	_caption.text = pictured
	_caption.visible = pictured != ""
	_date.text = date_line(when).to_upper()
	_status.text = ""
	_open_folder.visible = false
	_saved_path = ""
	_fade = 0.0
	_clock = 0.0
	_stamped = false
	_auto_saved = false
	_cues.clear()
	_stamp.visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	visible = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fit_paper()
	_layout()
	_animate()
	# PT17-1: in capture runs, what the page was laid out for.
	if PlayerSettings._transient():
		print("FRONT_PAGE window=%s content_scale=%.3f view=%s page=%s paper=%s sheet_px=%s buttons=%s" % [
			get_window().size, get_window().content_scale_factor, get_viewport_rect().size, size,
			Rect2(_sheet.position, _sheet.size), _vp.size, Rect2(_buttons.position, _buttons.size)])

## Hides the page and stops its SubViewport drawing.
func close() -> void:
	visible = false
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## The sounds due since the last call (&"page_stamp" as the stamp lands).
func take_cues() -> Array[StringName]:
	var out: Array[StringName] = _cues.duplicate()
	_cues.clear()
	return out

func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _fade < 1.0:
		_fade = minf(_fade + delta / FADE, 1.0)
		modulate = Color(1.0, 1.0, 1.0, _fade)
		# The wrapped labels know their height only once the sheet has its width:
		# fit it again while it fades in.
		_fit_paper()
	_animate()
	# The buttons' column grows after a save (the path wraps a frame later): fit it.
	if _relayout > 0:
		_relayout -= 1
		_layout()
	# Capture runs only: `--capture-front-save=DIR` saves the picture there once
	# the stamp has landed, as a click on "Save picture" would.
	if not _auto_saved and _clock >= STAMP_AT + 0.4 and PlayerSettings._transient():
		_auto_saved = true
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--capture-front-save="):
				save_picture(arg.trim_prefix("--capture-front-save="))

## The spin, the stamp and the shake at `_clock`.
func _animate() -> void:
	var placed: Dictionary = spin_at(_clock)
	_sheet.scale = Vector2.ONE * float(placed[&"scale"])
	_sheet.rotation = deg_to_rad(float(placed[&"degrees"]))
	var landed: float = _clock - STAMP_AT
	_stamp.visible = landed >= 0.0
	if landed >= 0.0:
		var u: float = clampf(landed / STAMP_DROP, 0.0, 1.0)
		_stamp.scale = Vector2.ONE * lerpf(STAMP_FROM, 1.0, u * u)
		_stamp.modulate.a = clampf(u * 3.0, 0.0, 1.0)
		if u >= 1.0 and not _stamped:
			_stamped = true
			_cues.append(&"page_stamp")
	var shaking: float = landed - STAMP_DROP
	var shake: Vector2 = Vector2.ZERO
	if shaking >= 0.0 and shaking < SHAKE:
		var left: float = 1.0 - shaking / SHAKE
		shake = Vector2(sin(shaking * 95.0), cos(shaking * 71.0)) * SHAKE_PX * left
	_sheet.position = _sheet_at + shake

## PT17-6: the sheet `at` seconds after the page opens: {scale, degrees}: from
## SPIN_FROM and SPIN_TURNS turns past TILT_DEG to 1 and TILT_DEG over SPIN, a
## cubic ease-out. Pure.
static func spin_at(at: float) -> Dictionary:
	var u: float = clampf(at / SPIN, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - u, 3.0)
	return {&"scale": lerpf(SPIN_FROM, 1.0, eased), &"degrees": TILT_DEG + 360.0 * SPIN_TURNS * (1.0 - eased)}

## Where the sheet sits on screen, unshaken.
var _sheet_at: Vector2 = Vector2.ZERO

func _layout() -> void:
	if _sheet == null:
		return
	# PT17-1: the view is the viewport's visible rect (the 2D canvas after the
	# window's content scale), never this Control's own size.
	var view: Vector2 = get_viewport_rect().size
	_buttons.size = Vector2(BUTTONS_WIDTH, 0.0)
	var placed: Dictionary = layout_for(view, _buttons.get_combined_minimum_size())
	var sheet: Rect2 = placed[&"paper"]
	_sheet_at = sheet.position
	_sheet.position = sheet.position
	_sheet.size = sheet.size
	_sheet.pivot_offset = sheet.size * 0.5
	# The SubViewport draws at the sheet's size in real pixels (the canvas times
	# the window's stretch), so the type is crisp; a save draws it bigger.
	var px: float = maxf(get_viewport().get_final_transform().x.length(), 0.01)
	if not _saving:
		_vp.size = Vector2i(maxi(int(round(sheet.size.x * px)), 64),
			maxi(int(round(sheet.size.y * px)), 64))
	# PT18-6: the newsprint fill under the sheet ends where the fade does (in real
	# pixels), so its edge is under the opaque sheet and never shows through.
	var inset: float = EDGE_PX / px
	_shadow.offset_left = inset
	_shadow.offset_top = inset
	_shadow.offset_right = -inset
	_shadow.offset_bottom = -inset
	var buttons: Rect2 = placed[&"buttons"]
	_buttons.position = buttons.position
	_buttons.size = buttons.size

## The buttons' column width, and the gap and margins around it (px, canvas units).
const BUTTONS_WIDTH: float = SIDE_ROOM - 40.0
const BUTTONS_GAP: float = 24.0
const EDGE: float = 16.0
## The sheet never gets narrower than this share of a view's width to keep SIDE_ROOM
## free (only a view far smaller than any real window: 2x scale is fitted, PT13-6).
const NARROW_SHARE: float = 0.5

## PT17-1: where the sheet and the buttons go on a `view`-sized screen (canvas
## units: the window's pixels over its content scale), the buttons' column being
## `buttons_min` big: {paper: Rect2 (unrotated; drawn tilted TILT_DEG about its
## centre), buttons: Rect2}. The sheet is centred (`paper_size`). The buttons stand
## right of it, their foot level with the sheet's, when they fit there with EDGE
## to spare; otherwise (a view too narrow for SIDE_ROOM) in the view's lower right
## corner, over the sheet's (REVIEW). Always inside the view. Pure.
static func layout_for(view: Vector2, buttons_min: Vector2) -> Dictionary:
	var paper: Vector2 = paper_size(view)
	var at: Vector2 = (view - paper) * 0.5
	var column: Vector2 = Vector2(maxf(buttons_min.x, BUTTONS_WIDTH), buttons_min.y)
	var spot: Vector2 = Vector2(at.x + paper.x + BUTTONS_GAP, at.y + paper.y - column.y - 10.0)
	if spot.x + column.x > view.x - EDGE:
		spot = view - column - Vector2(EDGE, EDGE)
	spot = spot.clamp(Vector2(EDGE, EDGE), (view - column - Vector2(EDGE, EDGE)).max(Vector2(EDGE, EDGE)))
	return {&"paper": Rect2(at, paper), &"buttons": Rect2(spot, column)}

## The sheet's size on a `view`-sized screen: PAPER_HEIGHT_SHARE of its height
## at PAPER_ASPECT, narrowed (keeping the aspect) to leave SIDE_ROOM on each side,
## but never below NARROW_SHARE of the view's width (PT17-1: a tiny view gave a
## negative width).
static func paper_size(view: Vector2) -> Vector2:
	var tall: float = view.y * PAPER_HEIGHT_SHARE * PAPER_ASPECT
	var wide: float = minf(tall, maxf(view.x - 2.0 * SIDE_ROOM, view.x * NARROW_SHARE))
	return Vector2(wide, wide / PAPER_ASPECT)

## How wide the headline may run: the sheet's own width less its margins (PT17-6:
## the sheet is laid out at DESIGN size on every screen; `_view` is kept for the
## callers).
static func headline_width(_view: Vector2 = Vector2.ZERO) -> float:
	return float(DESIGN.x) - 2.0 * PAD

## The date on the masthead's line: "Monday 14 December 2026" (REVIEW).
static func date_line(when: Dictionary) -> String:
	var day: int = clampi(int(when.get("weekday", 0)), 0, 6)
	var month: int = clampi(int(when.get("month", 1)), 1, 12)
	return "%s %d %s %d" % [DAYS[day], int(when.get("day", 1)), MONTHS[month - 1], int(when.get("year", 2026))]

## The photo caption: "Pictured: the Kumar Family - Ana (you), Mom (bot) and
## Jo." from the family's display name and its members' lines (the one naming
## rule, PT18-1); just the family with none.
static func pictured_line(family: String, members: Array[String]) -> String:
	var lead: String = Words.say(&"front_pictured", "Pictured:")
	if members.is_empty():
		return "%s the %s." % [lead, family]
	var names: String = members[0]
	if members.size() > 1:
		names = "%s and %s" % [", ".join(PackedStringArray(members.slice(0, members.size() - 1))), members.back()]
	return "%s the %s - %s." % [lead, family, names]

## What the page says after a save (PT17-7): "Saved to Pictures/Cash Grab/" over
## the file name: the folder shortened to its last two parts, two lines. The Open
## folder button keeps the whole path.
static func saved_text(lead: String, path: String) -> String:
	var parts: PackedStringArray = path.replace("\\", "/").split("/", false)
	if parts.size() < 2:
		return "%s\n%s" % [lead, path]
	var file: String = parts[parts.size() - 1]
	var folder: String = "/".join(parts.slice(maxi(parts.size() - 3, 0), parts.size() - 1))
	return "%s %s/\n%s" % [lead, folder, file]

## The saved picture's file name for `when`: cash-grab-YYYY-MM-DD-HHMMSS.png.
static func picture_name(when: Dictionary) -> String:
	return "cash-grab-%04d-%02d-%02d-%02d%02d%02d.png" % [int(when.get("year", 0)), int(when.get("month", 0)),
		int(when.get("day", 0)), int(when.get("hour", 0)), int(when.get("minute", 0)), int(when.get("second", 0))]

## Where pictures go: the system's Pictures folder (Windows and Mac) / "Cash Grab";
## the game's own data folder when the system names none.
static func picture_folder() -> String:
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pictures == "":
		pictures = OS.get_user_data_dir()
	return pictures.path_join(PICTURE_FOLDER)

## The saved picture's size in pixels: SAVE_WIDTH by DESIGN's aspect.
static func save_size() -> Vector2i:
	return Vector2i(SAVE_WIDTH, int(round(float(SAVE_WIDTH) * float(DESIGN.y) / float(DESIGN.x))))

## Saves the sheet (stamp and all, finished) as a PNG SAVE_WIDTH wide, drawn
## again in its SubViewport at that size (never the screen), into `folder`
## (picture_folder() when empty), then shows where and "Open folder". Holds the page.
func save_picture(folder: String = "") -> void:
	held.emit()
	if _saving:
		return
	var failed: String = Words.say(&"front_save_failed", "Couldn't save the picture.")
	if DisplayServer.get_name() == "headless":
		_status.text = failed
		return
	# The picture is of the finished page: the stamp down.
	_clock = maxf(_clock, STAMP_AT + STAMP_DROP + SHAKE)
	_animate()
	_saving = true
	_vp.size = save_size()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = _vp.get_texture().get_image()
	_saving = false
	_layout()
	if image == null or image.is_empty():
		_status.text = failed
		return
	var where: String = folder if folder != "" else picture_folder()
	DirAccess.make_dir_recursive_absolute(where)
	var path: String = where.path_join(picture_name(Time.get_datetime_dict_from_system()))
	if image.save_png(path) != OK:
		_status.text = failed
		return
	_saved_path = path
	_status.text = saved_text(Words.say(&"front_saved", "Saved to"), path)
	_open_folder.visible = true
	_relayout = 3
	_layout()
	if PlayerSettings._transient():
		print("FRONT_PAGE saved %s %dx%d" % [path, image.get_width(), image.get_height()])
