extends SceneTree
## PT21-1: draws the desktop computer's new screen, a family budget spreadsheet
## titled "THE VAULT", and saves it as a PNG, then quits. Run WINDOWED (the
## lettering is a real render; headless draws nothing), through node:
##   node autobuild/make_vault_screen.mjs
##   godot --path godot --script res://tools/make_vault_screen.gd -- <abs out .png>
## The import (`tools/import_asset.gd --blit=`) paints it into the model's
## screen. An original look (REVIEW): a flat grey grid, one mustard title bar,
## no window frame, no logo, nothing from a real program.

const SIZE: Vector2i = Vector2i(512, 320)
const K: float = 2.0  # drawn at twice the size, then halved
const BG: Color = Color(0.94, 0.94, 0.92)
const BAR: Color = Color(0.84, 0.64, 0.16)
const HEAD: Color = Color(0.78, 0.79, 0.78)
const GRID: Color = Color(0.70, 0.71, 0.70)
const STRIPE: Color = Color(0.89, 0.90, 0.88)
const INK: Color = Color(0.13, 0.14, 0.15)
const RED: Color = Color(0.62, 0.16, 0.13)
const GREEN: Color = Color(0.10, 0.48, 0.20)
const BAR_H: float = 40.0
const ROW_H: float = 25.0
const LEFT: float = 8.0
## Column left edges (final px), the last one ends at SIZE.x - LEFT.
const COLS: Array[float] = [8.0, 72.0, 254.0, 336.0, 418.0]
const TITLES: Array[String] = ["DATE", "ITEM", "IN", "OUT", "BALANCE"]
## [date, item, in, out, balance]
const ROWS: Array[Array] = [
	["01 DEC", "Piggy bank", "120.00", "", "120.00"],
	["03 DEC", "Pocket money", "", "10.00", "110.00"],
	["06 DEC", "Pizza night", "", "24.50", "85.50"],
	["09 DEC", "Car wash (kids)", "15.00", "", "100.50"],
	["12 DEC", "Lemonade stand", "8.25", "", "108.75"],
	["15 DEC", "Mystery snacks", "", "6.40", "102.35"],
	["18 DEC", "Found in sofa", "0.85", "", "103.20"],
	["20 DEC", "Next door's safe", "500.00", "", "603.20"],
]
const SETTLE: int = 6

var _out: String = ""
var _view: SubViewport = null
var _frames: int = 0

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path("user://vault_screen.png")
	_view = SubViewport.new()
	_view.size = Vector2i(Vector2(SIZE) * K)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var sheet: Control = Control.new()
	sheet.size = Vector2(_view.size)
	sheet.draw.connect(func() -> void: _draw_sheet(sheet))
	_view.add_child(sheet)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == SETTLE:
		var image: Image = _view.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
		image.save_png(_out)
		print("saved %s %s" % [_out, image.get_size()])
		return true
	return _frames > 60

func _draw_sheet(on: Control) -> void:
	var w: float = SIZE.x
	var mono: Font = UiTheme.mono_font()
	var bold: Font = UiTheme.mono_bold()
	on.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE) * K), BG)
	# The title bar.
	on.draw_rect(_r(0.0, 0.0, w, BAR_H), BAR)
	_text(on, bold, "THE VAULT", Vector2(LEFT + 4.0, 0.0), BAR_H, 24, INK, false)
	_text(on, mono, "family budget  .  sheet 1", Vector2(w - LEFT - 4.0, 0.0), BAR_H, 12, INK, true)
	# The column heads.
	var top: float = BAR_H + 6.0
	on.draw_rect(_r(LEFT, top, w - 2.0 * LEFT, ROW_H), HEAD)
	for c: int in TITLES.size():
		_cell(on, bold, TITLES[c], c, top, 13, INK)
	# The rows, every other one shaded.
	for i: int in ROWS.size():
		var y: float = top + ROW_H * float(i + 1)
		if i % 2 == 1:
			on.draw_rect(_r(LEFT, y, w - 2.0 * LEFT, ROW_H), STRIPE)
		var row: Array = ROWS[i]
		for c: int in row.size():
			var colour: Color = RED if c == 3 else INK
			_cell(on, mono, String(row[c]), c, y, 13, colour)
	# The grid.
	var bottom: float = top + ROW_H * float(ROWS.size() + 1)
	for i: int in ROWS.size() + 2:
		var y: float = top + ROW_H * float(i)
		on.draw_line(Vector2(LEFT, y) * K, Vector2(w - LEFT, y) * K, GRID, 2.0)
	for c: int in COLS.size():
		on.draw_line(Vector2(COLS[c], top) * K, Vector2(COLS[c], bottom) * K, GRID, 2.0)
	on.draw_line(Vector2(w - LEFT, top) * K, Vector2(w - LEFT, bottom) * K, GRID, 2.0)
	# The total, under a double rule, in green.
	var total_y: float = bottom + 8.0
	on.draw_line(Vector2(COLS[3], bottom + 3.0) * K, Vector2(w - LEFT, bottom + 3.0) * K, INK, 2.0)
	on.draw_line(Vector2(COLS[3], bottom + 6.0) * K, Vector2(w - LEFT, bottom + 6.0) * K, INK, 2.0)
	_text(on, bold, "TOTAL", Vector2(COLS[3] + 6.0, total_y), ROW_H + 4.0, 16, INK, false)
	_text(on, bold, String(ROWS[ROWS.size() - 1][4]), Vector2(w - LEFT - 6.0, total_y), ROW_H + 4.0, 18, GREEN, true)

## One cell's text: numbers right-aligned, words left-aligned.
func _cell(on: Control, font: Font, text: String, column: int, y: float, size: int, colour: Color) -> void:
	var right: float = COLS[column + 1] if column + 1 < COLS.size() else float(SIZE.x) - LEFT
	if column >= 2:
		_text(on, font, text, Vector2(right - 6.0, y), ROW_H, size, colour, true)
	else:
		_text(on, font, text, Vector2(COLS[column] + 6.0, y), ROW_H, size, colour, false)

## `text` (size in final px) with its cap height centred in a band `height`
## tall starting at `at.y`; `at.x` is its left edge, or its right edge if `right`.
func _text(on: Control, font: Font, text: String, at: Vector2, height: float, size: int, colour: Color,
		right: bool) -> void:
	var px: int = int(size * K)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var cap: float = font.get_ascent(px) * 0.72
	var x: float = at.x * K - (width if right else 0.0)
	on.draw_string(font, Vector2(x, at.y * K + (height * K + cap) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)

static func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(Vector2(x, y) * K, Vector2(w, h) * K)
