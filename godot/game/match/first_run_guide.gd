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
##
## PA-7: the title screen's Practice forces the step line on for its match, with the
## raid clock in front ("Practice 1:23 · Step 2 of 5: ..."), and keeps it up after
## the five steps (a free-play line). The words are in `content/words.cfg` (the
## `guide_*` keys), with a pad version where the keyboard one names the mouse; the
## standard words below are only the fallbacks.

const STEP_COUNT: int = 5
## Standard words per step (words.cfg `guide_step_N`); %s is a binding where shown.
const STEP_TEXTS: Array[String] = [
	"Move with %s, look with the mouse.",
	"Cross the fence into the other family's yard.",
	"Find their cash and grab it (%s).",
	"Carry it back into your own house.",
	"Catch intruders at home with %s. If you get busted, a teammate breaks you out.",
]
## The pad's version where it differs (`guide_step_N_pad`); "" = the same words.
const STEP_TEXTS_PAD: Array[String] = [
	"Move with the left stick, look with the right stick.",
	"", "", "", "",
]
## Shown under a step after HELP_AFTER seconds on it (`guide_help_N`).
const STEP_HELP: Array[String] = [
	"Keep going; the houses are a short walk away.",
	"The other family's house is across the fence, on the far side of the street.",
	"Cash sits in the rooms of their house. Walk up to a bundle and press %s.",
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
## PA-7: this match is the title screen's Practice.
var _practice: bool = false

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

## A new match is starting: the strip timer and the steps start over. `practice`:
## the title screen's Practice (PA-7), the steps on whatever Hints says.
func begin(practice: bool = false) -> void:
	_step = 0
	_step_time = 0.0
	_moved = 0.0
	_have_last = false
	_score_at_step = 0
	_skipped = false
	_practice = practice
	_active = not PlayerSettings.transient() and (practice or PlayerSettings.current().hints)

func skip() -> void:
	_skipped = true
	if _active:
		_finish()

## Which lines show (PT6-4), as [step line, controls strip]. `steps_left`: the
## steps of this match are not all done; `running`: there is a body and the match
## has not ended; `practice` (PA-7): the step line and the strip show whatever the
## settings say, the step line also once the steps are done (free play and clock).
static func shows(hints: bool, first_round_done: bool, steps_left: bool, running: bool,
		practice: bool = false) -> Array[bool]:
	return [running and (practice or (hints and steps_left)),
		running and (practice or hints or not first_round_done)]

## Is step `step` (0-based) done? `moved`: distance walked on this step; `across`:
## standing on ground the other family owns; `carrying`: holding cash; `scored`:
## the own family's score went up since the step began; `step_time`: seconds on it.
static func step_done(step: int, moved: float, across: bool, carrying: bool, scored: bool,
		step_time: float) -> bool:
	match step:
		0:
			return moved >= MOVE_GOAL
		1:
			return across
		2:
			return carrying
		3:
			return scored
		4:
			return step_time >= FINAL_SECONDS
	return false

## The words of step `step` for the keyboard or the pad, the binding filled in.
static func step_text(step: int, settings: PlayerSettings, pad: bool) -> String:
	if step < 0 or step >= STEP_COUNT:
		return Words.say(&"guide_free_play", "Keep stealing and stashing until the clock runs out.")
	var key: String = "guide_step_%d" % (step + 1)
	var standard: String = STEP_TEXTS[step]
	if pad and STEP_TEXTS_PAD[step] != "":
		key += "_pad"
		standard = STEP_TEXTS_PAD[step]
	var binding: String = _binding(step, settings, pad)
	if standard.contains("%s"):
		return Words.fill(StringName(key), standard, [binding])
	return Words.say(StringName(key), standard)

## The help under step `step` ("" for none), the binding filled in.
static func help_text(step: int, settings: PlayerSettings, pad: bool) -> String:
	if step < 0 or step >= STEP_COUNT or STEP_HELP[step] == "":
		return ""
	var key: StringName = StringName("guide_help_%d" % (step + 1))
	if STEP_HELP[step].contains("%s"):
		return Words.fill(key, STEP_HELP[step], [_binding(step, settings, pad)])
	return Words.say(key, STEP_HELP[step])

## The binding a step names: the four move keys, grab, or seize / free.
static func _binding(step: int, settings: PlayerSettings, pad: bool) -> String:
	match step:
		0:
			return "%s%s%s%s" % [settings.label_for(&"forward"), settings.label_for(&"left"),
				settings.label_for(&"back"), settings.label_for(&"right")]
		2:
			return PlayerSettings.pad_label(&"grab") if pad else settings.label_for(&"grab")
		4:
			return PlayerSettings.pad_label(&"seize") if pad else settings.label_for(&"seize")
	return ""

## The whole step line: "Step 2 of 5: ...", the help under it after HELP_AFTER
## seconds; in practice (`practice_left` >= 0, the raid's seconds left) led by
## "Practice 1:23 · ", and after the last step the free-play line.
static func line_text(step: int, step_time: float, settings: PlayerSettings, pad: bool,
		practice_left: float = -1.0) -> String:
	var text: String = step_text(step, settings, pad)
	if step < STEP_COUNT:
		text = Words.fill(&"guide_step", "Step %d of %d: %s", [step + 1, STEP_COUNT, text])
	if practice_left >= 0.0:
		text = Words.fill(&"guide_practice", "Practice %s", [practice_clock(practice_left)]) + " · " + text
	var help: String = help_text(step, settings, pad)
	if step_time >= HELP_AFTER and help != "":
		text += "\n" + help
	return text

## "2:00", "1:05", "0:00": whole seconds rounded up, as the HUD clock.
static func practice_clock(seconds: float) -> String:
	var whole: int = maxi(ceili(seconds - 0.0001), 0)
	return "%d:%02d" % [whole / 60, whole % 60]

## The practice raid's seconds left: the clock while it plays, the full length
## during the countdown, 0 once it has ended.
static func practice_seconds(world: SimWorld) -> float:
	match world.match_phase:
		SimWorld.MatchPhase.PLAYING:
			return SimWorld.ticks_to_seconds(world.phase_ticks_remaining)
		SimWorld.MatchPhase.WAITING, SimWorld.MatchPhase.COUNTDOWN:
			return world.mode.round_seconds if world.mode != null else 0.0
	return 0.0

func is_practice() -> bool:
	return _practice

func is_active() -> bool:
	return _active

func _finish() -> void:
	_active = false
	var settings: PlayerSettings = PlayerSettings.current()
	settings.guide_done = true
	settings.save()

## PA-5: the bindings by their labels (mouse buttons too), or the pad's buttons
## when the pad was used last.
func strip_text() -> String:
	return controls_line(PlayerSettings.current(), LocalPlayerInput.pad_in_use())

static func controls_line(settings: PlayerSettings, pad: bool) -> String:
	if pad:
		return Words.fill(&"guide_strip_pad",
			"L stick move · R stick look · %s jump · %s crouch · %s grab/drop · %s throw · %s seize/free · Start menu", [
			PlayerSettings.pad_label(&"jump"), PlayerSettings.pad_label(&"crouch"),
			PlayerSettings.pad_label(&"grab"), PlayerSettings.pad_label(&"throw"),
			PlayerSettings.pad_label(&"seize")])
	return Words.fill(&"guide_strip_keys",
		"%s move · Mouse look · %s jump · %s crouch · %s grab/drop · %s or %s throw · %s seize/free · Esc menu", [
		_binding(0, settings, false), settings.label_for(&"jump"), settings.label_for(&"crouch"),
		settings.label_for(&"grab"), settings.label_for(&"throw_alt"), settings.label_for(&"throw"),
		settings.label_for(&"seize")])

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
	if running and (settings.hints or _practice) and not _active and _step < STEP_COUNT:
		_active = true
	var show: Array[bool] = shows(settings.hints, settings.first_round_done, _active, running, _practice)
	_line.visible = show[0]
	_strip.visible = show[1]
	var width: float = size.x
	_strip.text = strip_text()
	_strip.position = Vector2(0.0, size.y - 40.0)
	_strip.size = Vector2(width, 28.0)
	_line.position = Vector2(0.0, 132.0)  # under the top bar's names (MatchHud)
	_line.size = Vector2(width, 30.0)
	if mine == null or not (_active or _practice):
		return
	var own_team: StringName = mine.team
	var done: bool = false
	if _active:
		_step_time += delta
		if _step == 0 and _have_last:
			_moved += Vector2(mine.position.x - _last_position.x, mine.position.z - _last_position.z).length()
		var zone: ZoneDef = world.zone_at(mine.position)
		var across: bool = zone != null and zone.owner_team != &"" and zone.owner_team != own_team
		done = step_done(_step, _moved, across, mine.is_carrying(),
			world.score_for(own_team) > _score_at_step, _step_time)
	_last_position = mine.position
	_have_last = true
	_line.text = line_text(_step, _step_time, settings, LocalPlayerInput.pad_in_use(),
		practice_seconds(world) if _practice else -1.0)
	if done:
		_step += 1
		_step_time = 0.0
		_score_at_step = world.score_for(own_team)
		if _step >= STEP_COUNT:
			_finish()
