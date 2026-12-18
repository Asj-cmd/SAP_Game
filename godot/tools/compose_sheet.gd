extends SceneTree
## PT10-9: lays finished frames out as one labelled comparison sheet and saves it.
## Run WINDOWED (headless renders nothing):
##   godot --path godot --script res://tools/compose_sheet.gd -- <out.png> <title>
##        <columns: "A|B|C"> <rows: "close|20 m"> <frame paths, row by row ...>
## A missing frame leaves its cell dark with "not fetched".

## A cell; SHEET_CELL=WxH in the environment makes it smaller (PT15-14: the
## window is clamped to the screen, ~1055 px high, so four rows need ~425x239).
var _cell: Vector2 = Vector2(624, 351)
const LEFT: float = 92.0
const TOP: float = 74.0
const GAP: float = 6.0

var _frames: int = 0
var _out: String = ""

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var cell: String = OS.get_environment("SHEET_CELL")
	if cell.contains("x"):
		_cell = Vector2(float(cell.get_slice("x", 0)), float(cell.get_slice("x", 1)))
	_out = args[0]
	var title: String = args[1]
	var columns: PackedStringArray = args[2].split("|")
	var rows: PackedStringArray = args[3].split("|")
	var size: Vector2i = Vector2i(int(LEFT + columns.size() * (_cell.x + GAP)), int(TOP + rows.size() * (_cell.y + GAP)))
	root.size = size
	DisplayServer.window_set_size(size)
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.13, 0.14, 0.15)
	back.size = Vector2(size)
	root.add_child(back)
	_label(title, 22, Vector2(12, 6), Color(1, 1, 1, 0.95))
	for c: int in columns.size():
		_label(columns[c], 20, Vector2(LEFT + c * (_cell.x + GAP) + 8, 40), Color(0.95, 0.9, 0.7))
	for r: int in rows.size():
		_label(rows[r], 20, Vector2(10, TOP + r * (_cell.y + GAP) + _cell.y * 0.5 - 14), Color(0.95, 0.9, 0.7))
		for c: int in columns.size():
			var at: Vector2 = Vector2(LEFT + c * (_cell.x + GAP), TOP + r * (_cell.y + GAP))
			var index: int = 4 + r * columns.size() + c
			var path: String = args[index] if index < args.size() else ""
			# PT19-1 "path~caption": a caption over the cell's top-left corner.
			var caption: String = ""
			if path.contains("~"):
				caption = path.get_slice("~", 1)
				path = path.get_slice("~", 0)
			# "path#x,y,w,h": crop to that part of the frame (fractions of its size).
			var crop: PackedFloat64Array = []
			if path.contains("#"):
				for part: String in path.get_slice("#", 1).split(","):
					crop.append(float(part))
				path = path.get_slice("#", 0)
			var image: Image = Image.load_from_file(path) if path != "" and FileAccess.file_exists(path) else null
			if image != null and crop.size() == 4:
				var w: int = image.get_width()
				var h: int = image.get_height()
				image = image.get_region(Rect2i(int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h)))
			if image == null:
				var dark: ColorRect = ColorRect.new()
				dark.color = Color(0.08, 0.08, 0.09)
				dark.position = at
				dark.size = _cell
				root.add_child(dark)
				_label("not fetched", 20, at + _cell * 0.5 - Vector2(50, 12), Color(1, 1, 1, 0.6))
				continue
			image.resize(int(_cell.x), int(_cell.y), Image.INTERPOLATE_LANCZOS)
			var shown: TextureRect = TextureRect.new()
			shown.texture = ImageTexture.create_from_image(image)
			shown.position = at
			shown.size = _cell
			root.add_child(shown)
			if caption != "":
				var plate: ColorRect = ColorRect.new()
				plate.color = Color(0, 0, 0, 0.6)
				plate.position = at
				plate.size = Vector2(_cell.x, 26)
				root.add_child(plate)
				_label(caption, 17, at + Vector2(6, 1), Color(1, 1, 1, 0.95))

func _label(text: String, size: int, at: Vector2, colour: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	root.add_child(label)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 4:
		return false
	var shot: Image = root.get_texture().get_image()
	var err: int = shot.save_png(_out)
	print("wrote %s (%dx%d) err %d" % [_out, shot.get_width(), shot.get_height(), err])
	quit(0)
	return true
