class_name UiTheme
extends RefCounted
## The one Theme every screen uses (PT2-6): fonts, panels, buttons, fields,
## checkboxes, sliders and pickers, built once in code. Every look number is a
## const here, so changing the UI's look is this file.
##
## The look is a plain painted sign (an estate agent's board): cream cards with a
## charcoal border, charcoal buttons with cream lettering, mustard for hover and
## focus. Flat, no gradients, no glow, no bounce (D2 deadpan). Family colours
## (ArtTheme) appear only on the HUD bar and the results card.
##
## Presentation only.

## PT24-5 (REVIEW): moved toward LOOK.md's palette so the menus sit with the graded
## 3D behind them: cream halfway to warm white #E6DFD2 (was 0.95, 0.92, 0.85),
## cream dark = wall paint #DBD4C4 (was 0.88, 0.84, 0.75), charcoal a step toward
## #3A3A3C (was 0.16, 0.15, 0.14), mustard and its dark toward ochre #B49F78 (was
## 0.85, 0.66, 0.25 / 0.68, 0.51, 0.17). Cream on charcoal reads ~10:1, charcoal on
## mustard ~6:1.
const CREAM: Color = Color(0.93, 0.9, 0.84)
const CREAM_DARK: Color = Color(0.86, 0.83, 0.77)
const PAPER: Color = Color(0.99, 0.97, 0.93)
const CHARCOAL: Color = Color(0.19, 0.185, 0.185)
const CHARCOAL_SOFT: Color = Color(0.19, 0.185, 0.185, 0.62)
const MUSTARD: Color = Color(0.8, 0.65, 0.34)
const MUSTARD_DARK: Color = Color(0.64, 0.5, 0.24)
const GREY: Color = Color(0.55, 0.53, 0.5)
const ERROR: Color = Color(0.66, 0.2, 0.16)

const BORDER: int = 3
const CORNER: int = 6
const PANEL_MARGIN: int = 26
const BODY_SIZE: int = 18
const SMALL_SIZE: int = 14
const BUTTON_SIZE: int = 22
const TITLE_SIZE: int = 44
const HUD_OUTLINE: int = 7

## One finish for every card and button (PT4-7): a soft shadow under it, which a
## held button nearly loses. Hover = HOVER_SCALE + the mustard fill; press =
## PRESS_SCALE + SHADOW_PRESSED.
const SHADOW_COLOUR: Color = CHARCOAL_SOFT
const SHADOW_SIZE: int = 4
const SHADOW_OFFSET: int = 3
const SHADOW_PRESSED: int = 1

const HOVER_SCALE: float = 1.04
const PRESS_SCALE: float = 0.97
const HOVER_SECONDS: float = 0.08
const OPEN_SECONDS: float = 0.15
## PT15-6: a layer's content fades out this long after it closed (REVIEW).
const CLOSE_SECONDS: float = 0.15
const OPEN_RISE: float = 12.0

## PT7-6 (REVIEW): Lilita One, picked over Bowlby One and Titan One from
## `autobuild/slice/fonts_compare.png`. Anton (the old display font) stays in the
## fonts folder, unused; point this back at it to undo.
const DISPLAY_FONT_PATH: String = "res://art/ui/fonts/LilitaOne-Regular.ttf"
const BODY_FONT_PATH: String = "res://art/ui/fonts/Inter-Variable.ttf"
## PT20-3 (REVIEW): Courier Prime, the results receipt's typewriter-like till print
## only (not the menus or HUD).
const MONO_FONT_PATH: String = "res://art/ui/fonts/CourierPrime-Regular.ttf"
const MONO_BOLD_PATH: String = "res://art/ui/fonts/CourierPrime-Bold.ttf"
const ICON_DIR: String = "res://art/ui/icons/"

## Type variations, set through `theme_type_variation`.
const TITLE: StringName = &"TitleLabel"      ## display font, charcoal, on a card
const HEADING: StringName = &"HeadingLabel"  ## display font, small, a section name
const NOTE: StringName = &"NoteLabel"        ## small, soft charcoal
const HUD: StringName = &"HudLabel"          ## cream with a charcoal outline, over the world
const HUD_BIG: StringName = &"HudBigLabel"   ## display font, cream, outline: headlines

## Word art (PT7-6), for the big titles only (logo, raid countdown / win headline,
## end caption): a thick charcoal outline, a hard drop shadow with no blur, a tilt.
const WORD_ART_INK: Color = Color(0.13, 0.12, 0.11)
const WORD_ART_OUTLINE: int = 12
const WORD_ART_SHADOW: int = 5
const WORD_ART_TILT_DEG: float = -3.0
## The rubber stamp on the results card's headline (PT7-6).
const STAMP_INK: Color = Color(0.62, 0.16, 0.12)
const STAMP_BORDER: int = 3
const STAMP_TILT_DEG: float = -4.0
const STAMP_ALPHA: float = 0.9
const SMALL_BUTTON: StringName = &"SmallButton"
const CARD: StringName = &"CardPanel"        ## the cream card (PanelContainer)
const PLATE: StringName = &"PlatePanel"      ## a charcoal plate (PanelContainer)
## PT6-14, the title screen: a tall charcoal button, its cash-green primary
## twin ("Single player", "Start feud"), and a plain text link in cream with an outline.
const BIG_BUTTON: StringName = &"BigButton"
const PRIMARY_BUTTON: StringName = &"PrimaryButton"
const LINK_BUTTON: StringName = &"TextLinkButton" ## not "LinkButton": a built-in class
const BIG_BUTTON_SIZE: int = 30
const PRIMARY_BUTTON_SIZE: int = 38
const GOLD: Color = Color(0.86, 0.69, 0.27)
const GOLD_DARK: Color = Color(0.55, 0.40, 0.12)
const CASH_DARK: Color = Color(0.18, 0.36, 0.22)

static var _theme: Theme = null
static var _display: Font = null
static var _body: Font = null
static var _body_bold: Font = null

static func current() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme

static func display_font() -> Font:
	if _display == null:
		_display = _load_font(DISPLAY_FONT_PATH)
	return _display

static func body_font() -> Font:
	if _body == null:
		_body = _weighted(_load_font(BODY_FONT_PATH), 450)
	return _body

static func body_bold() -> Font:
	if _body_bold == null:
		_body_bold = _weighted(_load_font(BODY_FONT_PATH), 650)
	return _body_bold

static var _mono: Font = null
static var _mono_bold: Font = null

## The receipt's monospaced font (PT20-3).
static func mono_font() -> Font:
	if _mono == null:
		_mono = _load_font(MONO_FONT_PATH)
	return _mono

static func mono_bold() -> Font:
	if _mono_bold == null:
		_mono_bold = _load_font(MONO_BOLD_PATH)
	return _mono_bold

## A HUD icon from `art/ui/icons/`, or null when the file is missing (art stays optional).
static func icon(name: String) -> Texture2D:
	var path: String = ICON_DIR + name + ".png"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

static var _cash: Texture2D = null

## The game's banknote (PT17-2, the bundle's note.png) drawn small in code:
## charcoal edge, grey-green paper, an ink frame, the oval portrait with its
## blank egg head on the left and "100" on the right. 72 x 44, drawn at half size.
static func cash_icon() -> Texture2D:
	if _cash != null:
		return _cash
	var w: int = 72
	var h: int = 44
	var image: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(CHARCOAL)
	image.fill_rect(Rect2i(3, 3, w - 6, h - 6), NOTE_PAPER)
	# The ink frame, two pixels in from the paper's edge.
	image.fill_rect(Rect2i(6, 6, w - 12, 2), NOTE_INK)
	image.fill_rect(Rect2i(6, h - 8, w - 12, 2), NOTE_INK)
	image.fill_rect(Rect2i(6, 6, 2, h - 12), NOTE_INK)
	image.fill_rect(Rect2i(w - 8, 6, 2, h - 12), NOTE_INK)
	# The portrait: an ink oval ring, an egg head and shoulders inside it.
	var oval: Vector2 = Vector2(20.5, 22.0)
	var head: Vector2 = Vector2(20.5, 20.0)
	for y: int in h:
		for x: int in w:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var q: float = ((p - oval) / Vector2(8.5, 12.0)).length()
			var in_head: bool = ((p - head) / Vector2(3.6, 4.6)).length() <= 1.0
			var in_shoulders: bool = ((p - Vector2(20.5, 32.0)) / Vector2(7.5, 6.0)).length() <= 1.0
			if q > 0.78 and q <= 1.0:
				image.set_pixel(x, y, NOTE_INK)
			elif q <= 0.78 and (in_head or in_shoulders):
				image.set_pixel(x, y, NOTE_INK)
	# "100": a bar and two rings.
	image.fill_rect(Rect2i(38, 14, 3, 16), NOTE_INK)
	for centre: Vector2 in [Vector2(48.0, 22.0), Vector2(58.5, 22.0)]:
		for y: int in range(13, 32):
			for x: int in range(42, 65):
				var r: float = ((Vector2(x + 0.5, y + 0.5) - centre) / Vector2(4.5, 8.0)).length()
				if r <= 1.0 and r > 0.55:
					image.set_pixel(x, y, NOTE_INK)
	_cash = ImageTexture.create_from_image(image)
	return _cash

const CASH_GREEN: Color = Color(0.3, 0.55, 0.35)
const CASH_PALE: Color = Color(0.72, 0.84, 0.66)
## The banknote's paper and ink (PT17-2; the bundle's texture, tools/make_cash_textures.gd).
const NOTE_PAPER: Color = Color(0.66, 0.70, 0.58)
const NOTE_INK: Color = Color(0.28, 0.34, 0.30)

static var _shield: Texture2D = null

## A plain shield drawn in code (PT7-2, the Low catch stance mark): a cream face
## inside a charcoal edge, flat top, curved sides meeting in a point. 40 x 48.
static func shield_icon() -> Texture2D:
	if _shield != null:
		return _shield
	var w: int = 40
	var h: int = 48
	var image: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y: int in h:
		# Half width at this row: full down to 45 % of the height, then a curve
		# narrowing to the point at the bottom.
		var t: float = (y + 0.5) / float(h)
		var half: float = w * 0.5 if t <= 0.45 else w * 0.5 * sqrt(maxf(1.0 - (t - 0.45) / 0.55, 0.0))
		for x: int in w:
			var dx: float = absf(x + 0.5 - w * 0.5)
			if dx > half:
				continue
			var edge: bool = dx > half - 4.0 or y < 4
			image.set_pixel(x, y, CHARCOAL if edge else CREAM)
	_shield = ImageTexture.create_from_image(image)
	return _shield

static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var loaded: Font = load(path) as Font
		if loaded != null:
			return loaded
	return ThemeDB.fallback_font

static func _weighted(base: Font, weight: int) -> Font:
	if base == ThemeDB.fallback_font:
		return base
	var made: FontVariation = FontVariation.new()
	made.base_font = base
	made.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return made

# ---- building ----

static func _build() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = body_font()
	t.default_font_size = BODY_SIZE

	# Labels: charcoal, because they sit on cream cards.
	t.set_color("font_color", "Label", CHARCOAL)
	t.set_font("font", "Label", body_font())
	_variation(t, TITLE, "Label")
	t.set_font("font", TITLE, display_font())
	t.set_font_size("font_size", TITLE, TITLE_SIZE)
	_variation(t, HEADING, "Label")
	t.set_font("font", HEADING, display_font())
	t.set_font_size("font_size", HEADING, 20)
	_variation(t, NOTE, "Label")
	t.set_color("font_color", NOTE, CHARCOAL_SOFT)
	t.set_font_size("font_size", NOTE, SMALL_SIZE)
	_variation(t, HUD, "Label")
	t.set_font("font", HUD, body_bold())
	t.set_color("font_color", HUD, CREAM)
	t.set_color("font_outline_color", HUD, CHARCOAL)
	t.set_constant("outline_size", HUD, HUD_OUTLINE)
	_variation(t, HUD_BIG, "Label")
	t.set_font("font", HUD_BIG, display_font())
	t.set_color("font_color", HUD_BIG, CREAM)
	t.set_color("font_outline_color", HUD_BIG, CHARCOAL)
	t.set_constant("outline_size", HUD_BIG, 12)
	t.set_font_size("font_size", HUD_BIG, 52)

	t.set_color("default_color", "RichTextLabel", CHARCOAL)
	t.set_font("normal_font", "RichTextLabel", body_font())
	t.set_font("bold_font", "RichTextLabel", body_bold())
	t.set_font_size("normal_font_size", "RichTextLabel", 15)
	t.set_font_size("bold_font_size", "RichTextLabel", 16)
	t.set_stylebox("normal", "RichTextLabel", _box(PAPER, CHARCOAL_SOFT, 1, 4, 10))
	t.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())

	# Panels.
	t.set_stylebox("panel", "PanelContainer", _lift(_box(CREAM, CHARCOAL, BORDER, CORNER, PANEL_MARGIN), SHADOW_OFFSET))
	_variation(t, CARD, "PanelContainer")
	t.set_stylebox("panel", CARD, _lift(_box(CREAM, CHARCOAL, BORDER, CORNER, PANEL_MARGIN), SHADOW_OFFSET))
	_variation(t, PLATE, "PanelContainer")
	t.set_stylebox("panel", PLATE, _box(CHARCOAL, CHARCOAL, 0, 4, 8, 3))

	# Buttons: charcoal slabs, cream display font; mustard when hovered or focused.
	_button_type(t, "Button", BUTTON_SIZE, 10)
	_variation(t, SMALL_BUTTON, "Button")
	_button_styles(t, SMALL_BUTTON, 6)
	t.set_font_size("font_size", SMALL_BUTTON, 17)
	_button_type(t, "OptionButton", 17, 6)
	t.set_constant("arrow_margin", "OptionButton", 10)
	_variation(t, BIG_BUTTON, "Button")
	_button_styles(t, BIG_BUTTON, 12)
	t.set_font_size("font_size", BIG_BUTTON, BIG_BUTTON_SIZE)
	_variation(t, PRIMARY_BUTTON, "Button")
	_button_styles(t, PRIMARY_BUTTON, 14)
	t.set_font_size("font_size", PRIMARY_BUTTON, PRIMARY_BUTTON_SIZE)
	t.set_stylebox("normal", PRIMARY_BUTTON,
		_lift(_box(CASH_GREEN, CASH_DARK, BORDER, CORNER, 14, 0, 18), SHADOW_OFFSET))
	t.set_color("font_outline_color", PRIMARY_BUTTON, CASH_DARK)
	t.set_constant("outline_size", PRIMARY_BUTTON, 6)
	_variation(t, LINK_BUTTON, "Button")
	t.set_font("font", LINK_BUTTON, body_bold())
	t.set_font_size("font_size", LINK_BUTTON, 18)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, LINK_BUTTON, _flat_margin(6))
	t.set_stylebox("focus", LINK_BUTTON, StyleBoxEmpty.new())
	t.set_color("font_color", LINK_BUTTON, CREAM)
	t.set_color("font_focus_color", LINK_BUTTON, CREAM)
	t.set_color("font_hover_color", LINK_BUTTON, MUSTARD)
	t.set_color("font_pressed_color", LINK_BUTTON, MUSTARD_DARK)
	t.set_color("font_hover_pressed_color", LINK_BUTTON, MUSTARD_DARK)
	t.set_color("font_outline_color", LINK_BUTTON, CHARCOAL)
	t.set_constant("outline_size", LINK_BUTTON, 6)

	# Popups (the OptionButton list).
	t.set_stylebox("panel", "PopupMenu", _box(CREAM, CHARCOAL, 2, 4, 6))
	t.set_stylebox("hover", "PopupMenu", _box(MUSTARD, MUSTARD, 0, 2, 4))
	t.set_color("font_color", "PopupMenu", CHARCOAL)
	t.set_color("font_hover_color", "PopupMenu", CHARCOAL)
	t.set_font("font", "PopupMenu", body_font())
	t.set_font_size("font_size", "PopupMenu", 16)
	t.set_icon("radio_checked", "PopupMenu", _check_icon(true, true))
	t.set_icon("radio_unchecked", "PopupMenu", _check_icon(false, true))

	# Text fields: paper with a thin charcoal line.
	t.set_stylebox("normal", "LineEdit", _box(PAPER, CHARCOAL, 2, 4, 10))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0), MUSTARD, 3, 4, 10))
	t.set_color("font_color", "LineEdit", CHARCOAL)
	t.set_color("font_placeholder_color", "LineEdit", Color(CHARCOAL, 0.4))
	t.set_color("caret_color", "LineEdit", CHARCOAL)
	t.set_color("selection_color", "LineEdit", Color(MUSTARD, 0.5))
	t.set_font_size("font_size", "LineEdit", 17)

	# Checkboxes: a drawn square box, mustard with a charcoal block when on.
	for kind: String in ["CheckBox", "CheckButton"]:
		t.set_color("font_color", kind, CHARCOAL)
		t.set_color("font_hover_color", kind, CHARCOAL)
		t.set_color("font_pressed_color", kind, CHARCOAL)
		t.set_color("font_hover_pressed_color", kind, CHARCOAL)
		t.set_color("font_focus_color", kind, CHARCOAL)
		t.set_font_size("font_size", kind, 16)
		t.set_font("font", kind, body_font())
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(state, kind, _flat_margin(4))
		# PT15-6: the same mustard focus ring as the buttons, for pad navigation.
		t.set_stylebox("focus", kind, focus_ring())
		t.set_icon("checked", kind, _check_icon(true, false))
		t.set_icon("unchecked", kind, _check_icon(false, false))
		t.set_constant("h_separation", kind, 8)

	# Sliders: a charcoal groove, mustard fill, a charcoal tab.
	var groove: StyleBoxFlat = _box(CREAM_DARK, CHARCOAL, 2, 3, 0)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", groove)
	var fill: StyleBoxFlat = _box(MUSTARD, CHARCOAL, 2, 3, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _tab_icon(CHARCOAL))
	t.set_icon("grabber_highlight", "HSlider", _tab_icon(MUSTARD_DARK))
	t.set_stylebox("focus", "HSlider", focus_ring())

	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Color(CHARCOAL, 0.25)
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 10)

	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t

static func _variation(t: Theme, name: StringName, base: StringName) -> void:
	t.set_type_variation(name, base)

static func _button_type(t: Theme, kind: StringName, font_size: int, pad: int) -> void:
	_button_styles(t, kind, pad)
	t.set_font_size("font_size", kind, font_size)

static func _button_styles(t: Theme, kind: StringName, pad: int) -> void:
	t.set_font("font", kind, display_font())
	t.set_stylebox("normal", kind, _lift(_box(CHARCOAL, CHARCOAL, 0, CORNER, pad, 0, 18), SHADOW_OFFSET))
	t.set_stylebox("hover", kind, _lift(_box(MUSTARD, CHARCOAL, BORDER, CORNER, pad, 0, 18), SHADOW_OFFSET))
	t.set_stylebox("pressed", kind, _lift(_box(MUSTARD_DARK, CHARCOAL, BORDER, CORNER, pad, 0, 18), SHADOW_PRESSED))
	t.set_stylebox("hover_pressed", kind, _lift(_box(MUSTARD_DARK, CHARCOAL, BORDER, CORNER, pad, 0, 18), SHADOW_PRESSED))
	t.set_stylebox("disabled", kind, _box(GREY, GREY, 0, CORNER, pad, 0, 18))
	t.set_stylebox("focus", kind, focus_ring())
	t.set_color("font_color", kind, CREAM)
	t.set_color("font_focus_color", kind, CREAM)
	t.set_color("font_hover_color", kind, CHARCOAL)
	t.set_color("font_pressed_color", kind, CHARCOAL)
	t.set_color("font_hover_pressed_color", kind, CHARCOAL)
	t.set_color("font_disabled_color", kind, Color(CREAM, 0.6))
	t.set_color("icon_normal_color", kind, CREAM)
	t.set_color("icon_hover_color", kind, CHARCOAL)
	t.set_color("icon_pressed_color", kind, CHARCOAL)

## A flat box; `shadow` is a hard drop shadow offset down-right (0 = none).
## The keyboard / pad focus outline (PA-5, PT15-6): a plain BORDER px mustard
## ring 3 px outside the control, corners as the buttons'. Buttons, check boxes
## and sliders share it.
static func focus_ring() -> StyleBoxFlat:
	var focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), MUSTARD, BORDER, CORNER + 2, 0)
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	return focus

static func _box(fill: Color, edge: Color, border: int, corner: int, margin: int,
		shadow: int = 0, side_margin: int = -1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(corner)
	box.content_margin_left = side_margin if side_margin >= 0 else margin
	box.content_margin_right = side_margin if side_margin >= 0 else margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	box.anti_aliasing = true
	if shadow > 0:
		box.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		box.shadow_size = 0
		box.shadow_offset = Vector2(shadow, shadow)
	return box

## PT4-7: the one finish for cards and buttons, a soft drop shadow straight down;
## a held button's shadow shrinks to SHADOW_PRESSED, so it reads as pushed in.
static func _lift(box: StyleBoxFlat, offset: int) -> StyleBoxFlat:
	box.shadow_color = SHADOW_COLOUR
	box.shadow_size = SHADOW_SIZE
	box.shadow_offset = Vector2(0.0, offset)
	return box

static func _flat_margin(margin: int) -> StyleBoxEmpty:
	var box: StyleBoxEmpty = StyleBoxEmpty.new()
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box

## A 22 px square box: charcoal edge, paper inside; on = mustard with a charcoal block.
static func _check_icon(on: bool, small: bool) -> Texture2D:
	var side: int = 16 if small else 22
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(CHARCOAL)
	image.fill_rect(Rect2i(2, 2, side - 4, side - 4), MUSTARD if on else PAPER)
	if on:
		var inset: int = 6 if not small else 5
		image.fill_rect(Rect2i(inset, inset, side - inset * 2, side - inset * 2), CHARCOAL)
	return ImageTexture.create_from_image(image)

## The slider's tab: a 14 x 24 block with a one-pixel cream inset line.
static func _tab_icon(colour: Color) -> Texture2D:
	var image: Image = Image.create(14, 24, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	image.fill_rect(Rect2i(6, 6, 2, 12), CREAM)
	return ImageTexture.create_from_image(image)

# ---- small animations (short, plain: a fade, a rise, a small scale) ----

## Every Button under `root` grows a little on hover and shrinks a little while held.
static func animate_buttons(root: Node) -> void:
	for child: Node in root.get_children():
		animate_buttons(child)
	var button: BaseButton = root as BaseButton
	if button == null or button is CheckBox or button.has_meta(&"ui_animated"):
		return
	button.set_meta(&"ui_animated", true)
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(func() -> void: _scale_to(button, HOVER_SCALE))
	button.mouse_exited.connect(func() -> void:
		_scale_to(button, HOVER_SCALE if button.get_meta(&"ui_key_focus", false) else 1.0))
	# PT15-6: pad / keyboard focus grows a button as the mouse does (with the
	# focus ring), so a pad player always sees where they are. The focus a click
	# gives does not count (a clicked button would stay big after the mouse left).
	button.focus_entered.connect(func() -> void:
		if not is_click_focus():
			button.set_meta(&"ui_key_focus", true)
			_scale_to(button, HOVER_SCALE))
	button.focus_exited.connect(func() -> void:
		button.set_meta(&"ui_key_focus", false)
		_scale_to(button, HOVER_SCALE if button.is_hovered() else 1.0))
	button.button_down.connect(func() -> void: _scale_to(button, PRESS_SCALE))
	button.button_up.connect(func() -> void:
		_scale_to(button, HOVER_SCALE if button.is_hovered() else 1.0))

## PT15-6: is a focus change happening because of a mouse click (rather than a
## pad / keyboard move or a menu opening)?
static func is_click_focus() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

static func _scale_to(control: Control, target: float) -> void:
	if not control.is_inside_tree():
		return
	control.pivot_offset = control.size * 0.5
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * target, HOVER_SECONDS)

## A layer opening: its content fades in and rises OPEN_RISE px over OPEN_SECONDS.
static func open_layer(layer: CanvasLayer, content: CanvasItem) -> void:
	# PT15-6: an open cancels a close still fading out.
	layer.set_meta(&"ui_close_serial", int(layer.get_meta(&"ui_close_serial", 0)) + 1)
	if content is Control:
		_block_input(content as Control, false)
	if not layer.is_inside_tree():
		return
	_kill_layer_tween(layer)
	layer.offset = Vector2(0.0, OPEN_RISE)
	content.modulate.a = 0.0
	var tween: Tween = layer.create_tween().set_parallel(true)
	tween.tween_property(layer, "offset", Vector2.ZERO, OPEN_SECONDS).set_ease(Tween.EASE_OUT)
	tween.tween_property(content, "modulate:a", 1.0, OPEN_SECONDS)
	layer.set_meta(&"ui_layer_tween", tween)

## PT15-6: a layer closing (pause, its settings). The game has the input back at
## once: from this frame nothing under `content` takes the mouse or keeps the
## focus, and the caller already counts the layer as closed. Only the look lags:
## the content fades out over CLOSE_SECONDS, then the layer hides and the mouse
## settings come back. An `open_layer` before then cancels the close.
static func close_layer(layer: CanvasLayer, content: Control) -> void:
	var serial: int = int(layer.get_meta(&"ui_close_serial", 0)) + 1
	layer.set_meta(&"ui_close_serial", serial)
	_kill_layer_tween(layer)
	if not layer.is_inside_tree() or not layer.visible:
		layer.visible = false
		return
	_block_input(content, true)
	var holder: Control = content.get_viewport().gui_get_focus_owner()
	if holder != null and content.is_ancestor_of(holder):
		holder.release_focus()
	var tween: Tween = layer.create_tween()
	tween.tween_property(content, "modulate:a", 0.0, CLOSE_SECONDS)
	tween.tween_callback(func() -> void:
		if int(layer.get_meta(&"ui_close_serial", 0)) != serial:
			return
		layer.visible = false
		layer.offset = Vector2.ZERO
		content.modulate.a = 1.0
		_block_input(content, false))
	layer.set_meta(&"ui_layer_tween", tween)

static func _kill_layer_tween(layer: CanvasLayer) -> void:
	if not layer.has_meta(&"ui_layer_tween"):
		return
	var running: Tween = layer.get_meta(&"ui_layer_tween") as Tween
	if running != null and running.is_valid():
		running.kill()
	layer.remove_meta(&"ui_layer_tween")

## Every Control under `root` ignores the mouse (`on`), or gets back what it had.
static func _block_input(root: Control, on: bool) -> void:
	if on:
		if not root.has_meta(&"ui_mouse_filter"):
			root.set_meta(&"ui_mouse_filter", root.mouse_filter)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif root.has_meta(&"ui_mouse_filter"):
		root.mouse_filter = int(root.get_meta(&"ui_mouse_filter")) as Control.MouseFilter
		root.remove_meta(&"ui_mouse_filter")
	for child: Node in root.get_children():
		if child is Control:
			_block_input(child as Control, on)

## A card shown inside an open layer: a fade only (a container owns its position).
static func fade_in(content: CanvasItem) -> void:
	if not content.is_inside_tree():
		return
	content.modulate.a = 0.0
	content.create_tween().tween_property(content, "modulate:a", 1.0, OPEN_SECONDS)

## PA-5: focuses the first visible, enabled, focusable button under `root` (depth
## first, in tree order), so a pad's d-pad / stick and A drive the menu. Returns
## whether one was found.
static func focus_first(root: Control) -> bool:
	var button: BaseButton = _first_button(root)
	if button == null:
		return false
	button.grab_focus()
	return true

## Focuses `root`'s first button when the pad was used last (a menu shown to a
## mouse player keeps no focus ring, and Enter / Space press nothing by surprise).
static func focus_for_pad(root: Control) -> void:
	if LocalPlayerInput.pad_in_use() and root.is_visible_in_tree():
		focus_first.call_deferred(root)

static func _first_button(node: Node) -> BaseButton:
	var control: Control = node as Control
	if control != null and not control.visible:
		return null
	var button: BaseButton = node as BaseButton
	if button != null and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
		return button
	for child: Node in node.get_children():
		var found: BaseButton = _first_button(child)
		if found != null:
			return found
	return null

## A cream card holding `content`, centred in `parent` (a full-rect CenterContainer).
static func card(content: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = CARD
	panel.add_child(content)
	return panel

## Word art (PT7-6) on a big title: a thick charcoal outline, a hard drop shadow
## (no blur, the outline included) and a tilt about the label's middle. A tilt only
## holds on a label no container lays out (a container resets rotation): pass 0 there.
static func word_art(label: Label, tilt_deg: float = WORD_ART_TILT_DEG, outline_px: int = WORD_ART_OUTLINE,
		shadow_px: int = WORD_ART_SHADOW) -> void:
	label.add_theme_constant_override("outline_size", outline_px)
	label.add_theme_color_override("font_outline_color", WORD_ART_INK)
	label.add_theme_color_override("font_shadow_color", Color(WORD_ART_INK, 0.9))
	label.add_theme_constant_override("shadow_offset_x", shadow_px)
	label.add_theme_constant_override("shadow_offset_y", shadow_px)
	label.add_theme_constant_override("shadow_outline_size", outline_px)
	label.rotation = deg_to_rad(tilt_deg)
	if tilt_deg != 0.0:
		label.pivot_offset = label.size * 0.5
		label.resized.connect(func() -> void: label.pivot_offset = label.size * 0.5)

## The rubber stamp (PT7-6): `label` in red-brown ink inside a STAMP_BORDER box,
## tilted STAMP_TILT_DEG, a little see-through, `width` wide. Returns a plain holder
## to add to a container in the label's place (a container would reset the tilt);
## the holder asks for the stamp's height plus room for the tilt. PT20-3: a
## `reserve` of 0 or more makes the holder exactly that tall instead, the stamp
## centred on it and overlapping what is above and below (a stamp over a gap).
static func stamp(label: Label, width: float, tilt_deg: float = STAMP_TILT_DEG, reserve: float = -1.0) -> Control:
	label.add_theme_color_override("font_color", STAMP_INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var box: StyleBoxFlat = _box(Color(0, 0, 0, 0), STAMP_INK, STAMP_BORDER, 4, 6, 0, 12)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box)
	panel.modulate.a = STAMP_ALPHA
	panel.rotation = deg_to_rad(tilt_deg)
	label.custom_minimum_size = Vector2(width - 24.0, 0.0)
	panel.add_child(label)
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(panel)
	var rise: float = ceilf(absf(sin(deg_to_rad(tilt_deg))) * width * 0.5) + 4.0
	var fit: Callable = func() -> void:
		var need: Vector2 = panel.get_combined_minimum_size()
		panel.size = need
		panel.pivot_offset = need * 0.5
		if reserve >= 0.0:
			panel.position = Vector2((holder.size.x - need.x) * 0.5, (reserve - need.y) * 0.5)
			if not is_equal_approx(holder.custom_minimum_size.y, reserve):
				holder.custom_minimum_size = Vector2(0.0, reserve)
			return
		panel.position = Vector2((holder.size.x - need.x) * 0.5, rise)
		var tall: float = need.y + rise * 2.0
		if not is_equal_approx(holder.custom_minimum_size.y, tall):
			holder.custom_minimum_size = Vector2(0.0, tall)
	panel.minimum_size_changed.connect(fit)
	holder.resized.connect(fit)
	return holder

## The dimming behind a card over the world: a charcoal wash, not black.
static func shade() -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = Color(CHARCOAL, 0.55)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect

## PA-1: the pattern tell, a diagonal hatch ("/") over `rect`. Lines sit at fixed
## screen positions (multiples of `spacing` along x + y), so a growing bar does not
## make them crawl.
const HATCH_INK: Color = Color(0.0, 0.0, 0.0, 0.3)
const HATCH_SPACING: float = 8.0
const HATCH_WIDTH: float = 2.0

static func draw_hatch(canvas: CanvasItem, rect: Rect2, ink: Color = HATCH_INK,
		spacing: float = HATCH_SPACING, width: float = HATCH_WIDTH) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or spacing <= 0.0:
		return
	for segment: PackedVector2Array in hatch_lines(rect, spacing):
		canvas.draw_line(segment[0], segment[1], ink, width)

## The hatch's line segments inside `rect` (each clipped to it).
static func hatch_lines(rect: Rect2, spacing: float) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	var k: float = ceilf((x0 + y0) / spacing) * spacing
	while k <= x1 + y1:
		var from_x: float = maxf(x0, k - y1)
		var to_x: float = minf(x1, k - y0)
		if to_x > from_x:
			lines.append(PackedVector2Array([Vector2(from_x, k - from_x), Vector2(to_x, k - to_x)]))
		k += spacing
	return lines

## PT19-7: the second pattern tell, a grid of dots over `rect`, at fixed screen
## positions (multiples of `spacing`, offset half a step on alternate rows) like
## the hatch, in the same ink. A dot is a small square, so it stays crisp.
static func draw_dots(canvas: CanvasItem, rect: Rect2, ink: Color = HATCH_INK,
		spacing: float = HATCH_SPACING, radius: float = HATCH_WIDTH) -> void:
	for at: Vector2 in dot_points(rect, spacing, radius):
		canvas.draw_rect(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), ink)

## The dots' middles inside `rect` (each dot wholly inside it).
static func dot_points(rect: Rect2, spacing: float, radius: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if rect.size.x <= radius * 2.0 or rect.size.y <= radius * 2.0 or spacing <= 0.0:
		return points
	var row: int = int(ceilf((rect.position.y + radius) / spacing))
	while row * spacing <= rect.end.y - radius:
		var shift: float = spacing * 0.5 if row % 2 != 0 else 0.0
		var x: float = ceilf((rect.position.x + radius - shift) / spacing) * spacing + shift
		while x <= rect.end.x - radius:
			points.append(Vector2(x, row * spacing))
			x += spacing
		row += 1
	return points

## PT19-7: a family's pattern (ArtTheme.team_pattern: "" none, stripes = the
## hatch, dots) over `rect`; `spacing` as the hatch's.
static func draw_pattern(canvas: CanvasItem, rect: Rect2, pattern: StringName, ink: Color = HATCH_INK,
		spacing: float = HATCH_SPACING, width: float = HATCH_WIDTH) -> void:
	if pattern == ArtTheme.PATTERN_STRIPES:
		draw_hatch(canvas, rect, ink, spacing, width)
	elif pattern == ArtTheme.PATTERN_DOTS:
		draw_dots(canvas, rect, ink, spacing, width)

## PA-1: a block in a family's colour from the current palette (PT19-7: with its
## pattern when the Colour-blind patterns are on), redrawn when the palette or the
## patterns switch: the lobby stripe, the name box swatch, the receipt's family chip.
class Swatch extends Control:
	var team: StringName = &""
	var _drawn_revision: int = -1

	static func make(team_id: StringName, least: Vector2) -> Swatch:
		var made: Swatch = Swatch.new()
		made.team = team_id
		made.custom_minimum_size = least
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return made

	func _process(_delta: float) -> void:
		if _drawn_revision != ArtTheme.palette_revision:
			queue_redraw()

	func _draw() -> void:
		_drawn_revision = ArtTheme.palette_revision
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(rect, ArtTheme.current().family_colours.get(team, UiTheme.GREY))
		# Finer dots than the bar's: a 12 px chip holds five, not two.
		var pattern: StringName = ArtTheme.team_pattern(team)
		if pattern == ArtTheme.PATTERN_DOTS:
			UiTheme.draw_dots(self, rect, UiTheme.HATCH_INK, 4.0, 1.0)
		else:
			UiTheme.draw_pattern(self, rect, pattern, UiTheme.HATCH_INK, 6.0)
