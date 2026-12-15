class_name FrontPage
extends Control
## PT15-15 (REVIEW): the newspaper front page that ends the match's end sequence
## (EndSequence): the winners' last frame, frozen, as the photo under an invented
## masthead, today's date, the win caption as the headline, a photo caption
## naming who played, and a small Classifieds box with the loss caption. A cream
## newsprint sheet, black type, a slight tilt, faded in over FADE. Beside it
## "Save picture" (a PNG of the sheet into the player's Pictures/Cash Grab
## folder, this machine only, never sent) and "Continue". Words from words.cfg
## (`front_*`); captions from content/end_captions.cfg.
## Presentation only: nothing here reads or writes a world.

## Saving a picture, a click or "Continue": EndSequence holds the page / ends.
signal held
signal continue_pressed

## The sheet: this share of the screen's height, this wide for its height, and
## at least SIDE_ROOM px free on each side (the buttons go on the right).
const PAPER_HEIGHT_SHARE: float = 0.88
const PAPER_ASPECT: float = 1.15
const SIDE_ROOM: float = 250.0
const PAD: float = 26.0
const MASTHEAD_SIZE: int = 56
const HEADLINE_SIZE: int = 32
const BODY_SIZE: int = 15
const SMALL_SIZE: int = 13
## The headline may wrap to this many lines (a test holds every caption to it).
const HEADLINE_LINES: int = 3
const TILT_DEG: float = -1.2
const FADE: float = 0.3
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

var _paper: PanelContainer = null
var _masthead: Label = null
var _date: Label = null
var _edition: Label = null
var _headline: Label = null
var _photo: TextureRect = null
var _caption: Label = null
var _classified: Label = null
var _buttons: VBoxContainer = null
var _status: Label = null
var _save: Button = null
var _fade: float = 0.0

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
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_paper = PanelContainer.new()
	var sheet: StyleBoxFlat = StyleBoxFlat.new()
	sheet.bg_color = NEWSPRINT
	sheet.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sheet.shadow_size = 14
	sheet.shadow_offset = Vector2(6.0, 8.0)
	sheet.content_margin_left = PAD
	sheet.content_margin_right = PAD
	sheet.content_margin_top = PAD * 0.7
	sheet.content_margin_bottom = PAD * 0.8
	_paper.add_theme_stylebox_override("panel", sheet)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper)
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
	column.add_child(_headline)
	var frame: PanelContainer = PanelContainer.new()
	var border: StyleBoxFlat = StyleBoxFlat.new()
	border.bg_color = INK
	border.set_content_margin_all(2.0)
	frame.add_theme_stylebox_override("panel", border)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(frame)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.custom_minimum_size = Vector2(0.0, 160.0)
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_photo)
	_caption = _label(UiTheme.body_font(), SMALL_SIZE, INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_caption)
	column.add_child(_rule(1.0))
	# The bottom row: the Classifieds box, and lines standing in for column text.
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
	box.size_flags_stretch_ratio = 1.3
	bottom.add_child(box)
	var classifieds: VBoxContainer = VBoxContainer.new()
	classifieds.add_theme_constant_override("separation", 2)
	box.add_child(classifieds)
	var heading: Label = _label(UiTheme.display_font(), BODY_SIZE + 1, INK, HORIZONTAL_ALIGNMENT_LEFT)
	heading.text = Words.say(&"front_classifieds", "Classifieds").to_upper()
	classifieds.add_child(heading)
	_classified = _label(UiTheme.body_font(), SMALL_SIZE, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_classified.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	classifieds.add_child(_classified)
	var text_lines: VBoxContainer = VBoxContainer.new()
	text_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_lines.add_theme_constant_override("separation", 7)
	bottom.add_child(text_lines)
	for share: float in [1.0, 0.94, 0.98, 0.7, 1.0, 0.86]:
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
	_status.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_status.custom_minimum_size = Vector2(SIDE_ROOM - 40.0, 0.0)
	_buttons.add_child(_status)
	UiTheme.animate_buttons(_buttons)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)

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

## Shows the page: `photo` (may be null: a plain dark photo), the win caption as
## the headline, the loss caption in the Classifieds, `pictured` under the
## photo, dated `when` (a Time datetime dict).
func open(photo: Texture2D, headline: String, classified: String, pictured: String, when: Dictionary) -> void:
	_photo.texture = photo
	_headline.text = headline
	_classified.text = classified
	_caption.text = pictured
	_caption.visible = pictured != ""
	_date.text = date_line(when).to_upper()
	_status.text = ""
	_fade = 0.0
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	visible = true
	_layout()
	# PT17-1: in capture runs, what the page was laid out for.
	if PlayerSettings._transient():
		print("FRONT_PAGE window=%s content_scale=%.3f view=%s page=%s paper=%s buttons=%s" % [get_window().size,
			get_window().content_scale_factor, get_viewport_rect().size, size, Rect2(_paper.position, _paper.size),
			Rect2(_buttons.position, _buttons.size)])

func _process(delta: float) -> void:
	if not visible or _fade >= 1.0:
		return
	_fade = minf(_fade + delta / FADE, 1.0)
	modulate = Color(1.0, 1.0, 1.0, _fade)
	# The wrapped labels know their height only once the sheet has its width (a
	# first pass wraps them word by word and grows the sheet): fit it again while
	# it fades in.
	_layout()

func _layout() -> void:
	if _paper == null:
		return
	# PT17-1: the view is the viewport's visible rect (the 2D canvas after the
	# window's content scale), never this Control's own size.
	var view: Vector2 = get_viewport_rect().size
	_buttons.size = Vector2(BUTTONS_WIDTH, 0.0)
	var placed: Dictionary = layout_for(view, _buttons.get_combined_minimum_size())
	var sheet: Rect2 = placed[&"paper"]
	var paper: Vector2 = sheet.size
	# The wrapped lines get their widths first, so their heights are right.
	var inner: float = paper.x - 2.0 * PAD
	_headline.custom_minimum_size.x = inner
	_caption.custom_minimum_size.x = inner
	_classified.custom_minimum_size.x = inner * 0.5
	_paper.custom_minimum_size = paper
	_paper.size = paper
	_paper.position = sheet.position
	_paper.pivot_offset = paper * 0.5
	_paper.rotation = deg_to_rad(TILT_DEG)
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

## How wide the headline may run on a `view`-sized screen.
static func headline_width(view: Vector2) -> float:
	return paper_size(view).x - 2.0 * PAD

## The date on the masthead's line: "Monday 14 December 2026" (REVIEW).
static func date_line(when: Dictionary) -> String:
	var day: int = clampi(int(when.get("weekday", 0)), 0, 6)
	var month: int = clampi(int(when.get("month", 1)), 1, 12)
	return "%s %d %s %d" % [DAYS[day], int(when.get("day", 1)), MONTHS[month - 1], int(when.get("year", 2026))]

## The photo caption: "Pictured: the Kumar Family (Dad - Ana, Mom - Bot and
## Daughter - Bot)." from the family's display name and its members' lines;
## just the family with none.
static func pictured_line(family: String, members: Array[String]) -> String:
	var lead: String = Words.say(&"front_pictured", "Pictured:")
	if members.is_empty():
		return "%s the %s." % [lead, family]
	var names: String = members[0]
	if members.size() > 1:
		names = "%s and %s" % [", ".join(PackedStringArray(members.slice(0, members.size() - 1))), members.back()]
	return "%s the %s (%s)." % [lead, family, names]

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

## Saves the sheet as a PNG (the screen without the buttons, cut to the tilted
## sheet's bounds) and says where. Holds the page.
func save_picture() -> void:
	held.emit()
	_buttons.visible = false
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_buttons.visible = true
	var failed: String = Words.say(&"front_save_failed", "Couldn't save the picture.")
	if image == null or image.is_empty():
		_status.text = failed
		return
	var bounds: Rect2 = Rect2(_paper.get_global_transform() * Vector2.ZERO, Vector2.ZERO)
	for corner: Vector2 in [Vector2(_paper.size.x, 0.0), _paper.size, Vector2(0.0, _paper.size.y)]:
		bounds = bounds.expand(_paper.get_global_transform() * corner)
	var scale: Vector2 = Vector2(image.get_size()) / get_viewport_rect().size
	var cut: Rect2i = Rect2i(Rect2(bounds.position * scale, bounds.size * scale).grow(4.0)) \
		.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if cut.size.x > 0 and cut.size.y > 0:
		image = image.get_region(cut)
	var folder: String = picture_folder()
	DirAccess.make_dir_recursive_absolute(folder)
	var path: String = folder.path_join(picture_name(Time.get_datetime_dict_from_system()))
	if image.save_png(path) != OK:
		_status.text = failed
		return
	_status.text = "%s %s" % [Words.say(&"front_saved", "Saved to"), path]
