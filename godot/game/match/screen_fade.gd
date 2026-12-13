extends CanvasLayer
## PT15-6: the quick fade between screens (title cards, setup, lobby, lineup,
## match, end sequence, results). No class_name: GameMain preloads it.
##
## Fade-IN only. A screen change switches the screen at once; this overlay jumps
## to START_ALPHA black over the new, already live screen and clears over SECONDS.
## Nothing waits for it: it takes no mouse, never takes focus, never pauses the
## tree and is read by nothing in the match, so input and the match's start tick
## and clock run exactly as without it.
##
## Who changed the screen is not asked: `source` (a Callable returning a key for
## what is on screen) is read every frame, after GameMain's own frame
## (process_priority), and a new key covers. So the new screen is never shown one
## frame bare before the cover.

const LAYER: int = 50 ## over every UI layer (HUD text, results 8, lobby / pause 9, menu 10)
const START_ALPHA: float = 0.85
const SECONDS: float = 0.25
## A long frame (a screen being built) counts as at most this much fade, so the
## hitch does not eat the whole fade.
const MAX_STEP: float = 0.05

## Returns a StringName for what is on screen; a change covers. Unset = only
## `cover()` covers.
var source: Callable = Callable()

var _rect: ColorRect = null
var _elapsed: float = SECONDS
var _shown: StringName = &""

func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_rect = ColorRect.new()
	_rect.name = "Fade"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.focus_mode = Control.FOCUS_NONE
	add_child(_rect)
	_apply()

## How dark the cover is `elapsed` seconds after it began: START_ALPHA at 0,
## easing out (quick first, then slow) to 0 at SECONDS, never above START_ALPHA.
static func alpha_at(elapsed: float) -> float:
	var t: float = clampf(elapsed / SECONDS, 0.0, 1.0)
	return START_ALPHA * (1.0 - t) * (1.0 - t)

## Starts the fade over whatever is on screen now (again from the top if one is
## running).
func cover() -> void:
	_elapsed = 0.0
	_apply()

## Moves the fade on by `delta` seconds (a long frame counts as MAX_STEP).
func step(delta: float) -> void:
	_elapsed += clampf(delta, 0.0, MAX_STEP)
	_apply()

func alpha() -> float:
	return _rect.color.a

func rect() -> ColorRect:
	return _rect

func _process(delta: float) -> void:
	if source.is_valid():
		var now: StringName = source.call()
		if now != _shown:
			var first: bool = _shown == &""
			_shown = now
			if not first:
				cover()
				return
	step(delta)

func _apply() -> void:
	var a: float = alpha_at(_elapsed)
	_rect.color = Color(0.0, 0.0, 0.0, a)
	visible = a > 0.0
