class_name FirstRunGuide
extends Control
## The first-run guide (P5-5): a controls strip along the bottom and a step line
## under the top bar. It is a plain step list over a normal match, not a tutorial
## mode: it reads the confirmed world for the local actor and never touches the
## simulation, the camera or the player's control.
##
## When each shows (PT6-4, `shows`): the step line only with Settings "Hints" on
## (default off), from the start of every match until its five steps are done; the
## controls strip in the player's first round ever (until a round has ended on this
## machine, remembered in the settings file) or whenever Hints is on. F9 hides both
## for the rest of the match.
##
## Presentation only. Off in capture, pilot and net-smoke runs.

const STEP_TEXTS: Array[String] = [
	"Move with %s, look with the mouse.",
	"Cross the fence into the other family's yard.",
	"Find their cash and grab it (left mouse button).",
	"Carry it back into your own house.",
	"Catch intruders at home with %s. If you get busted, a teammate breaks you out.",
]
const STEP_HELP: Array[String] = [
	"Keep going; the houses are a short walk away.",
	"The other family's house is across the fence, on the far side of the street.",
	"Cash sits in the rooms of their house. Walk up to a bundle and click.",
	"Your own house is the one in your colour. Stay low if someone is chasing you.",
	"",
]
const MOVE_GOAL: float = 300.0
const HELP_AFTER: float = 20.0
const FINAL_SECONDS: float = 8.0

var _line: Label = null
var _strip: Label = null
var _active: bool = false
var _step: int = 0
var _step_time: float = 0.0
## F9 this match: neither line shows until the next match.
var _skipped: bool = false
var _moved: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _have_last: bool = false
var _score_at_step: int = 0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = _label(20)
	_strip = _label(16)

func _label(size: int) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.theme = UiTheme.current()
	label.theme_type_variation = UiTheme.HUD
	label.add_theme_font_size_override("font_size", size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

## A new match is starting: the strip timer and the steps start over.
func begin() -> void:
	_step = 0
	_step_time = 0.0
	_moved = 0.0
	_have_last = false
	_score_at_step = 0
	_skipped = false
	_active = not PlayerSettings.transient() and PlayerSettings.current().hints

func skip() -> void:
	_skipped = true
	if _active:
		_finish()

## Which lines show (PT6-4), as [step line, controls strip]. `steps_left`: the
## steps of this match are not all done; `running`: there is a body and the match
## has not ended.
static func shows(hints: bool, first_round_done: bool, steps_left: bool, running: bool) -> Array[bool]:
	return [running and hints and steps_left, running and (hints or not first_round_done)]

func is_active() -> bool:
	return _active

func _finish() -> void:
	_active = false
	var settings: PlayerSettings = PlayerSettings.current()
	settings.guide_done = true
	settings.save()

func _key_name(action: StringName) -> String:
	return PlayerSettings.current().label_for(action)

## PA-5: the bindings by their labels (mouse buttons too), or the pad's buttons
## when the pad was used last.
func strip_text() -> String:
	return controls_line(PlayerSettings.current(), LocalPlayerInput.pad_in_use())

static func controls_line(settings: PlayerSettings, pad: bool) -> String:
	if pad:
		return "L stick move · R stick look · %s jump · %s crouch · %s grab/drop · %s throw · %s seize/free · Start menu" % [
			PlayerSettings.pad_label(&"jump"), PlayerSettings.pad_label(&"crouch"),
			PlayerSettings.pad_label(&"grab"), PlayerSettings.pad_label(&"throw"),
			PlayerSettings.pad_label(&"seize")]
	return "%s%s%s%s move · Mouse look · %s jump · %s crouch · %s grab/drop · %s or %s throw · %s seize/free · Esc menu" % [
		settings.label_for(&"forward"), settings.label_for(&"left"), settings.label_for(&"back"),
		settings.label_for(&"right"), settings.label_for(&"jump"), settings.label_for(&"crouch"),
		settings.label_for(&"grab"), settings.label_for(&"throw_alt"), settings.label_for(&"throw"),
		settings.label_for(&"seize")]

func refresh(world: SimWorld, mine: SimEntity, delta: float) -> void:
	var transient: bool = PlayerSettings.transient()
	var settings: PlayerSettings = PlayerSettings.current()
	var ended: bool = world.match_phase == SimWorld.MatchPhase.ROUND_END \
		or world.match_phase == SimWorld.MatchPhase.MATCH_END
	if not transient and mine != null and ended:
		settings.mark_first_round_done()
	var running: bool = mine != null and world.match_phase != SimWorld.MatchPhase.MATCH_END \
		and not transient and not _skipped
	# Hints switched on from the pause menu: the steps start where this match is.
	if running and settings.hints and not _active and _step < STEP_TEXTS.size():
		_active = true
	var show: Array[bool] = shows(settings.hints, settings.first_round_done, _active, running)
	_line.visible = show[0]
	_strip.visible = show[1]
	var width: float = size.x
	_strip.text = strip_text()
	_strip.position = Vector2(0.0, size.y - 40.0)
	_strip.size = Vector2(width, 28.0)
	_line.position = Vector2(0.0, 132.0)  # under the top bar's names (MatchHud)
	_line.size = Vector2(width, 30.0)
	if not _active or mine == null:
		return
	_step_time += delta
	var done: bool = false
	var own_team: StringName = mine.team
	match _step:
		0:
			if _have_last:
				_moved += Vector2(mine.position.x - _last_position.x, mine.position.z - _last_position.z).length()
			done = _moved >= MOVE_GOAL
		1:
			var zone: ZoneDef = world.zone_at(mine.position)
			done = zone != null and zone.owner_team != &"" and zone.owner_team != own_team
		2:
			done = mine.is_carrying()
		3:
			done = world.score_for(own_team) > _score_at_step
		4:
			done = _step_time >= FINAL_SECONDS
	_last_position = mine.position
	_have_last = true
	var text: String = "Step %d of %d: %s" % [_step + 1, STEP_TEXTS.size(), _step_text()]
	if _step_time >= HELP_AFTER and STEP_HELP[_step] != "":
		text += "\n" + STEP_HELP[_step]
	_line.text = text
	if done:
		_step += 1
		_step_time = 0.0
		_score_at_step = world.score_for(own_team)
		if _step >= STEP_TEXTS.size():
			_finish()

func _step_text() -> String:
	var text: String = STEP_TEXTS[_step]
	if _step == 0:
		return text % ("%s%s%s%s" % [_key_name(&"forward"), _key_name(&"left"),
			_key_name(&"back"), _key_name(&"right")])
	if _step == 4:
		return text % _key_name(&"seize")
	return text
