extends SceneTree
## PT7-6: renders the display-font comparison sheet (one row per candidate: the
## logo, "RAID 1", the win headline, an end caption) and saves it, then quits.
## Run WINDOWED (headless renders nothing):
##   godot --path godot --script res://tools/fonts_compare.gd -- <out.png>

const FONTS: Array[String] = [
	"res://art/ui/fonts/Anton-Regular.ttf",
	"res://art/ui/fonts/LilitaOne-Regular.ttf",
	"res://art/ui/fonts/BowlbyOne-Regular.ttf",
	"res://art/ui/fonts/TitanOne-Regular.ttf",
]
const ROW_H: float = 250.0
const SIZE: Vector2i = Vector2i(1600, 1000)

var _frames: int = 0
var _out: String = ""

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://fonts_compare.png"
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.36, 0.42, 0.36)
	back.size = Vector2(SIZE)
	root.add_child(back)
	for i: int in FONTS.size():
		var font: Font = load(FONTS[i]) as Font
		var y: float = i * ROW_H
		_add(FONTS[i].get_file().get_basename(), font, 16, Vector2(16, y + 6), Color(1, 1, 1, 0.7), 0)
		_add("CASH GRAB", font, 96, Vector2(20, y + 30), Color(0.95, 0.92, 0.82), 12)
		_add("RAID 1", font, 96, Vector2(640, y + 30), Color(0.95, 0.92, 0.82), 12)
		_add("PATEL FAMILY WIN THE FEUD", font, 54, Vector2(20, y + 150), Color(0.95, 0.92, 0.82), 10)
		_add("The Patel Family won by a bundle. They will mention it at every barbecue.", font, 30,
			Vector2(20, y + 212), Color(0.95, 0.92, 0.82), 8)

func _add(text: String, font: Font, size: int, at: Vector2, colour: Color, outline: int) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", Color(0.13, 0.12, 0.11))
	label.add_theme_constant_override("shadow_offset_x", 5)
	label.add_theme_constant_override("shadow_offset_y", 5)
	label.add_theme_color_override("font_shadow_color", Color(0.13, 0.12, 0.11, 0.9) if outline > 0 else Color(0, 0, 0, 0))
	root.add_child(label)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		var image: Image = root.get_texture().get_image()
		image.save_png(_out)
		print("saved ", _out, " ", image.get_size())
		return true
	return _frames > 30
