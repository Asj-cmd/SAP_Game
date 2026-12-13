extends Control
## PT15-8: the emote wheel, drawn at the screen's centre while the emote key (T)
## is held on the keyboard: four slots (up clap, right shrug, down point, left
## money rub, as LocalPlayerInput.wheel_slot and the pad's D-pad), each with its
## number key, the one the mouse points at lit. Presentation only; GameMain sets
## `shown` and `aim` every frame from seat 0's input. No icons, no art: words on
## a dark plate in the HUD's cream and mustard.

const RADIUS: float = 92.0
const SLOT_SIZE: int = 17
const NAMES: Array[StringName] = [&"emote_clap", &"emote_shrug", &"emote_point", &"emote_rub"]
const FALLBACK: Array[String] = ["Slow clap", "Shrug", "Point", "Money rub"]
const DIRECTIONS: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]

var shown: bool = false
var aim: Vector2 = Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

func show_wheel(open: bool, mouse_aim: Vector2) -> void:
	if open == shown and mouse_aim == aim:
		return
	shown = open
	aim = mouse_aim
	visible = open
	queue_redraw()

func _draw() -> void:
	if not shown:
		return
	var centre: Vector2 = size * 0.5
	var lit: int = LocalPlayerInput.wheel_slot(aim)
	draw_circle(centre, RADIUS + 58.0, Color(UiTheme.CHARCOAL, 0.55))
	draw_arc(centre, RADIUS + 58.0, 0.0, TAU, 64, Color(UiTheme.CREAM, 0.35), 2.0, true)
	# Where the mouse points, as a small dot inside the plate.
	var reach: Vector2 = aim / LocalPlayerInput.WHEEL_RADIUS * (RADIUS * 0.55)
	draw_circle(centre + reach, 5.0, UiTheme.MUSTARD if lit != 0 else Color(UiTheme.CREAM, 0.6))
	var font: Font = UiTheme.body_bold()
	for i: int in NAMES.size():
		var text: String = "%d  %s" % [i + 1, Words.say(NAMES[i], FALLBACK[i])]
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SLOT_SIZE).x
		var at: Vector2 = centre + DIRECTIONS[i] * RADIUS + Vector2(-w * 0.5, SLOT_SIZE * 0.35)
		var on: bool = lit == i + 1
		if on:
			draw_rect(Rect2(at + Vector2(-8.0, -SLOT_SIZE - 3.0), Vector2(w + 16.0, SLOT_SIZE + 12.0)),
				Color(UiTheme.MUSTARD, 0.9))
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SLOT_SIZE, 4, UiTheme.CHARCOAL)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SLOT_SIZE,
			UiTheme.CHARCOAL if on else UiTheme.CREAM)
