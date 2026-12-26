class_name FigureAnimator
extends RefCounted
## Drives one drawn figure from the simulation's state (P2-3).
##
## PRESENTATION ONLY. It reads a SimEntity and never writes one; nothing in the
## simulation reads anything here. What it reads is the state MovementSystem
## owns (motion_state, is_grounded, stance, velocity) and the carry/capture
## flags; it never infers motion by differencing drawn positions (SimEntity's
## MotionState comment says why).
##
## One AnimationTree per figure, advanced by hand from MatchRender._render so the
## pose is current when the carried bundle is placed between the hands:
##
##   loco (Transition: every base clip, cross-faded)
##     -> rate (TimeScale: playback from the clip's stride_speed, so feet do not slide)
##     -> action (OneShot, ARMS ONLY: throw / grab / interact over whatever the legs do)
##     -> output
##
## The base clip is chosen by `base_clip` (a pure function of the state, so the
## rules for it are in one place). Clips and their deadpan picks are P2-2's
## (`tools/build_figure_anims.gd`).

## Horizontal speed (world units/s) under which a body counts as standing still.
## D9: standing still is fully motionless, so below this the idle frame holds.
const STILL_SPEED: float = 20.0
## How long a moving body must stay under STILL_SPEED before it is drawn still.
## Bots stop for a single tick between errands; without this the clip flipped
## to idle and back, and the jog restarted from its first frame (a hitch seen in
## the P2-3 seize sheet).
const STILL_GRACE: float = 0.1
## Below this fraction of move_speed a standing body walks; above, it jogs.
## Keyboard input goes 0 -> move_speed at once, so this is for slow drifts (a
## bot easing into a spot, a stick held half-way).
const WALK_FRACTION: float = 0.45
## A body off the ground for less than this is a step down a stair or a kerb,
## not a fall: the legs keep walking.
const AIR_GRACE: float = 0.12
## Cross-fade between base clips, seconds.
const XFADE: float = 0.15
## Playback-rate limits, so a near-still drift does not freeze mid-stride and a
## clip is never driven absurdly fast.
const MIN_RATE: float = 0.35
## 4.2 since P0-11: the crouch-walk's stride is 73/s and the sim crouches at
## 297 (0.55 x 540), so it plays at x4.07; a 3.2 cap would slide the feet by a fifth.
const MAX_RATE: float = 4.2
## One-shots: playback speed for each (interact is a 2 s clip; seize and free
## are instant in the sim, D9, so the reach is brief).
const ACTION_SPEED: Dictionary[StringName, float] = {
	&"throw": 1.2, &"grab": 1.6, &"interact": 1.6,
}
## The part of the clip a one-shot plays, seconds (from, to); whole clip if
## absent. The sim releases a thrown bundle on the tick of the command, so the
## throw skips its wind-up (hands drawn back, 0-0.12 s) and starts as the hands
## come forward: started at 0 the cash flew off ahead of hands still behind the
## head. Interact's reach peaks at 0.8-1.2 s of 2 s; played whole at 2.2x it
## was barely visible in the seize/free sheets.
const ACTION_SPAN: Dictionary[StringName, Vector2] = {
	&"throw": Vector2(0.2, 0.9), &"interact": Vector2(0.4, 1.6),
}

## Landing settle (P4-2, D9 "tiny landing wobble"): on every landing from a real
## jump or fall, standing or running, the drawn figure dips this far and comes
## back up over SETTLE_TIME, once, with no overshoot (D2: no squash and stretch).
## Drawn only; it ends at exactly 0, so a body that stands still afterwards is in
## its plain idle pose.
const SETTLE_DEPTH: float = 6.0
const SETTLE_TIME: float = 0.2
## Spotted startle (PT2-2): a carrier seen by the family whose cash it holds
## jolts once, drawn only: up STARTLE_HEIGHT over STARTLE_RISE, back to 0 by
## STARTLE_TIME, leaning back up to STARTLE_LEAN degrees about the feet. No clip,
## no speed change; it ends at exactly 0 (D2: stiff, no squash and stretch).
const STARTLE_HEIGHT: float = 10.0
const STARTLE_RISE: float = 0.08
const STARTLE_TIME: float = 0.5
const STARTLE_LEAN: float = 4.0
## One-shot fade-in, seconds. The grab has none: the carry clip lifts the arms
## (and the bundle drawn on the hands) the frame carrying begins, so a fade-in
## showed the bundle overhead for a moment before the reach down to take it.
const ACTION_FADE_IN: float = 0.1
const NO_FADE_IN: Array[StringName] = [&"grab"]

## Jail (P4-3, D9): a jailed body runs, crouches and jumps IN PLACE. Its keys
## reach the sim as intent, which never moves it; the clip is chosen from that
## intent, played as if it moved at the pace the intent asks for. A jump asked
## for in jail is counted by the sim (`SimEntity.held_jumps`); each new count is
## a drawn-only hop of HOP_HEIGHT over HOP_TIME (a parabola), smaller than a real
## jump (~200) so it stays inside the pen. The sim's y never moves.
const HOP_HEIGHT: float = 60.0
const HOP_TIME: float = 0.5
## The part of a hop drawn with the lift-off clip; the rest is the air pose.
const HOP_START: float = 0.18
## Without the carry arms (a grab's reach), the bundle's bottom over the wrists.
const CARRY_HANDS_LIFT: float = 3.0
## Intent shorter than this is no intent (MovementSystem.INTENT_DEADZONE).
const HELD_DEADZONE: float = 0.05

## The base clips the Transition holds. Order is the input order.
const BASE_CLIPS: Array[StringName] = [
	&"idle", &"walk", &"jog", &"crouch_idle", &"crouch_walk",
	&"jump_start", &"jump_air", &"jump_land",
	&"carry_idle", &"carry_walk", &"carry_jog", &"carry_crouch_idle",
	&"carry_crouch_walk", &"carry_jump_start", &"carry_jump_air", &"carry_jump_land",
]
## Bones the one-shot layer may move. Legs, pelvis and spine stay with the base
## clip, so a throw on the run keeps running.
const ARM_BONES: Array[String] = [
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
]

var tree: AnimationTree = null
var skeleton: Skeleton3D = null
## The drawn figure (the node ArtTheme.shape_figure scaled): its scale turns a
## clip's stride_speed (model units) into world units.
var art: Node3D = null
var clip: StringName = &"idle"
var _act_clip: AnimationNodeAnimation = null
var _action: AnimationNodeOneShot = null
var _settle_left: float = 0.0
## Seconds into a spotted startle; -1 when none is playing.
var _startle_for: float = -1.0
var _hand_l: int = -1
var _hand_r: int = -1
var _airborne_for: float = 0.0
var _jump_for: float = 0.0
var _land_left: float = 0.0
var _was_airborne: bool = false
var _was_carrying: bool = false
var _still_for: float = STILL_GRACE
var _moving_speed: float = 0.0
var _strides: Dictionary[StringName, float] = {}
var _held_jumps: int = 0
## Time into the current jail hop, or -1 when not hopping.
var _hop_for: float = -1.0
## PT11-1: the carry arms, solved on this figure after each advance (null when
## the skeleton lacks the bones), and how much of it is on (0..1).
var carry_ik: CarryIK = null
var _carry_weight: float = 0.0

## A driver for `art` (an instanced, shaped figure, already in the tree or about
## to be). Null when the animation set is not built or the figure has no
## skeleton where the set expects one: the figure then stands in its rest pose.
static func attach(art_root: Node3D) -> FigureAnimator:
	var clips: AnimationLibrary = FigureAnimation.library()
	if clips == null:
		return null
	var skeleton_path: String = String(clips.get_meta(&"skeleton_path", "Armature/Skeleton3D"))
	var bones: Skeleton3D = art_root.get_node_or_null(skeleton_path) as Skeleton3D
	if bones == null:
		return null
	for name: StringName in BASE_CLIPS:
		if not clips.has_animation(name):
			return null
	var made: FigureAnimator = FigureAnimator.new()
	made.art = art_root
	made.skeleton = bones
	made._hand_l = bones.find_bone("hand_l")
	made._hand_r = bones.find_bone("hand_r")
	for name: StringName in BASE_CLIPS:
		made._strides[name] = float(clips.get_animation(name).get_meta(&"stride_speed", 0.0))
	made._build_tree(clips, skeleton_path)
	# The holder (ArtTheme / MatchRender._figure_instance) carries the drawn height.
	var holder: Node = art_root.get_parent()
	var height: float = 180.0
	if holder != null and holder.has_meta(&"drawn_height"):
		height = float(holder.get_meta(&"drawn_height"))
	made.carry_ik = CarryIK.make(art_root, bones, height)
	return made

func _build_tree(clips: AnimationLibrary, skeleton_path: String) -> void:
	var root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var loco: AnimationNodeTransition = AnimationNodeTransition.new()
	loco.xfade_time = XFADE
	loco.input_count = BASE_CLIPS.size()
	for i: int in BASE_CLIPS.size():
		loco.set_input_name(i, String(BASE_CLIPS[i]))
		var play: AnimationNodeAnimation = AnimationNodeAnimation.new()
		play.animation = BASE_CLIPS[i]
		root.add_node(BASE_CLIPS[i], play, Vector2(0, i * 60))
	root.add_node(&"loco", loco, Vector2(300, 0))
	for i: int in BASE_CLIPS.size():
		root.connect_node(&"loco", i, BASE_CLIPS[i])
	var rate: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	root.add_node(&"rate", rate, Vector2(500, 0))
	root.connect_node(&"rate", 0, &"loco")

	_act_clip = AnimationNodeAnimation.new()
	_act_clip.animation = &"throw"
	root.add_node(&"act_clip", _act_clip, Vector2(300, 400))
	var act_rate: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	root.add_node(&"act_rate", act_rate, Vector2(500, 400))
	root.connect_node(&"act_rate", 0, &"act_clip")
	var action: AnimationNodeOneShot = AnimationNodeOneShot.new()
	_action = action
	action.fadein_time = ACTION_FADE_IN
	action.fadeout_time = 0.2
	action.filter_enabled = true
	for bone: String in ARM_BONES:
		action.set_filter_path(NodePath("%s:%s" % [skeleton_path, bone]), true)
	root.add_node(&"action", action, Vector2(700, 0))
	root.connect_node(&"action", 0, &"rate")
	root.connect_node(&"action", 1, &"act_rate")
	root.connect_node(&"output", 0, &"action")

	tree = AnimationTree.new()
	tree.name = "FigureAnimator"
	tree.add_animation_library(&"", clips)
	tree.tree_root = root
	# Advanced by hand (`update`), so the pose is current when it is read.
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	art.add_child(tree)
	tree.root_node = NodePath("..")
	tree.active = true
	tree.set(&"parameters/rate/scale", 1.0)

## The base clip for a body in `entity`'s state, moving at `speed` horizontally
## (world units/s), against the tuning's `move_speed`. `airborne_for` is how
## long it has been off the ground (AIR_GRACE), `jump_for` how long since it
## left it upward, `land_left` how much of a landing is still to play, `hop_for`
## how far into a jail hop it is (-1: none). For a jailed body `speed` is the
## pace its intent asks for, not its velocity (which is zero).
## Static and pure: the whole choice in one place.
static func base_clip(entity: SimEntity, carrying: bool, captured: bool, speed: float,
		move_speed: float, airborne_for: float, jump_for: float, land_left: float,
		hop_for: float = -1.0) -> StringName:
	var carry: String = "carry_" if carrying else ""
	var crouched: bool = entity.stance == SimEntity.Stance.CROUCHED
	if captured or entity.motion_state == SimEntity.MotionState.HELD:
		# In place, from the intent (D9). Never a carry clip (a seized carrier
		# drops the cash).
		if hop_for >= 0.0:
			return &"jump_start" if hop_for < HOP_START else &"jump_air"
		if land_left > 0.0 and speed < STILL_SPEED:
			return &"jump_land"
		if entity.crouch_intent:
			return &"crouch_idle" if speed < STILL_SPEED else &"crouch_walk"
		if speed < STILL_SPEED:
			return &"idle"
		return &"walk" if speed < move_speed * WALK_FRACTION else &"jog"
	if not entity.is_grounded and airborne_for >= AIR_GRACE:
		var rising: bool = entity.velocity.y > 0.0
		if rising and jump_for < 0.33:
			return StringName(carry + "jump_start")
		return StringName(carry + "jump_air")
	if land_left > 0.0 and speed < STILL_SPEED:
		return StringName(carry + "jump_land")
	if crouched:
		return StringName(carry + ("crouch_idle" if speed < STILL_SPEED else "crouch_walk"))
	if speed < STILL_SPEED:
		return StringName(carry + "idle")
	if speed < move_speed * WALK_FRACTION:
		return StringName(carry + "walk")
	return StringName(carry + "jog")

## Advances the figure by `delta` seconds. `entity` gives the MOTION to draw
## (for your own body the predicted one, so a jump or crouch answers the key at
## once); `carrying` and `captured` are OUTCOMES and come from the confirmed
## world (MatchRender._render: a guest never guesses at an outcome). `placed`:
## the raid has not begun and the body only stands on its start spot. The sim has
## not stepped it, so its is_grounded says nothing yet (PT28-3).
func update(entity: SimEntity, carrying: bool, captured: bool, move_speed: float,
		delta: float, crouch_scale: float = 0.55, placed: bool = false) -> void:
	if tree == null:
		return
	var speed: float = Vector2(entity.velocity.x, entity.velocity.z).length()
	if captured:
		# Run in place: the pace the keys ask for, which the sim never grants.
		var intent: float = minf(1.0, Vector2(entity.move_intent.x, entity.move_intent.z).length())
		speed = 0.0 if intent < HELD_DEADZONE else intent * move_speed \
			* (crouch_scale if entity.crouch_intent else 1.0)
		# A new jailed jump (any change in the count; it wraps at 256).
		if entity.held_jumps != _held_jumps and _hop_for < 0.0:
			_hop_for = 0.0
		elif _hop_for >= 0.0:
			_hop_for += delta
			if _hop_for >= HOP_TIME:
				_hop_for = -1.0
				_land_left = tree.get_animation(&"jump_land").length
				_settle_left = SETTLE_TIME
	else:
		_hop_for = -1.0
	_held_jumps = entity.held_jumps
	if speed < STILL_SPEED:
		_still_for += delta
		if _still_for < STILL_GRACE:
			speed = _moving_speed
	else:
		_still_for = 0.0
		_moving_speed = speed
	var airborne: bool = not entity.is_grounded and not captured and not placed
	if placed:
		_was_airborne = false # last raid's fall does not land on this one's start
	if airborne:
		_airborne_for += delta
		if entity.velocity.y > 0.0 or _jump_for > 0.0:
			_jump_for += delta
	else:
		# A real fall or jump just ended: play the landing (if it stays still).
		if _was_airborne and _airborne_for >= AIR_GRACE:
			_land_left = tree.get_animation(&"jump_land").length
			_settle_left = SETTLE_TIME
		_airborne_for = 0.0
		_jump_for = 0.0
	_was_airborne = airborne
	_land_left = maxf(0.0, _land_left - delta)
	if airborne:
		_settle_left = 0.0
	else:
		_settle_left = maxf(0.0, _settle_left - delta)

	var wanted: StringName = base_clip(entity, carrying, captured, speed, move_speed,
		_airborne_for, _jump_for, _land_left, _hop_for)
	if wanted != clip:
		clip = wanted
		tree.set(&"parameters/loco/transition_request", String(wanted))
	tree.set(&"parameters/rate/scale", rate_for(_strides.get(wanted, 0.0), speed, absf(art.scale.x)))

	# Grab: the arms reach down as the bundle is taken, then go overhead.
	if carrying and not _was_carrying:
		act(&"grab")
	_was_carrying = carrying
	if _startle_for >= 0.0:
		_startle_for += delta
		if _startle_for >= STARTLE_TIME:
			_startle_for = -1.0
	tree.advance(delta)
	_carry_arms(delta)

## PT17-5 (REVIEW): THE stride rule, for every place a figure walks or runs (a
## match, the end sequence; the menu backdrop and the lobby line-up stand still):
## a clip with a `stride_speed` (model units / s at the model's own size, the
## speed at which its feet do not slide) plays at ground speed / (stride x the
## figure's scale), held to MIN_RATE..MAX_RATE; a clip without one (0) at 1.
## PT15-15's winners' mom jogged her lap at 140 cm/s against a jog whose feet hold
## at ~515: x0.27, the slow motion the user saw.
static func rate_for(clip_stride: float, ground_speed: float, figure_scale: float) -> float:
	var stride: float = clip_stride * figure_scale
	if stride <= 0.0:
		return 1.0
	return clampf(ground_speed / stride, MIN_RATE, MAX_RATE)

## PT11-1: on a carry clip the arms are solved on this figure so the palms hold
## the bundle just over its own head (CarryIK); eased in and out over XFADE like
## the clips, and off at once while a one-shot (grab, throw) has the arms.
func _carry_arms(delta: float) -> void:
	if carry_ik == null:
		return
	var acting: bool = bool(tree.get(&"parameters/action/active"))
	var want: float = 1.0 if String(clip).begins_with("carry_") and not acting else 0.0
	_carry_weight = 0.0 if acting else move_toward(_carry_weight, want, delta / XFADE)
	carry_ik.apply(_carry_weight)

## Where the carried bundle's bottom centre is drawn, world space: on the palms
## while the carry arms are on, else CARRY_HANDS_LIFT over the wrists' midpoint
## (the grab's reach). Vector3.INF when there is no skeleton.
func bundle_point() -> Vector3:
	if carry_ik != null and _carry_weight > 0.0:
		var on_palms: Vector3 = carry_ik.base_point()
		if on_palms != Vector3.INF:
			return on_palms
	var hands: Vector3 = hands_point()
	return hands if hands == Vector3.INF else hands + Vector3(0.0, CARRY_HANDS_LIFT, 0.0)

## Starts the spotted startle (PT2-2) from the top; presentation only.
func startle() -> void:
	_startle_for = 0.0

## How far above its feet the figure is drawn by the startle (world units, >= 0):
## a quick rise, then a slower straight fall back to 0.
func startle_lift() -> float:
	if _startle_for < 0.0:
		return 0.0
	if _startle_for < STARTLE_RISE:
		return STARTLE_HEIGHT * _startle_for / STARTLE_RISE
	return STARTLE_HEIGHT * maxf(0.0, 1.0 - (_startle_for - STARTLE_RISE) / (STARTLE_TIME - STARTLE_RISE))

## The startle's lean back, radians, following the lift.
func startle_lean() -> float:
	return deg_to_rad(STARTLE_LEAN) * startle_lift() / STARTLE_HEIGHT

## Plays a one-shot over the arms: throw, grab or interact (seize / free).
func act(name: StringName) -> void:
	if tree == null or not tree.has_animation(name):
		return
	_act_clip.animation = name
	_act_clip.use_custom_timeline = ACTION_SPAN.has(name)
	if ACTION_SPAN.has(name):
		var span: Vector2 = ACTION_SPAN[name]
		_act_clip.start_offset = span.x
		_act_clip.timeline_length = span.y - span.x
		_act_clip.stretch_time_scale = false
		_act_clip.loop_mode = Animation.LOOP_NONE
	_action.fadein_time = 0.0 if NO_FADE_IN.has(name) else ACTION_FADE_IN
	tree.set(&"parameters/act_rate/scale", ACTION_SPEED.get(name, 1.0))
	tree.set(&"parameters/action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

## PT18-2: the clip the arms show now (the one-shot while it plays, else the
## base clip), for the wall nudge's reach (ContactShadows.clip_reach).
func shown_clip() -> StringName:
	if tree != null and _act_clip != null and bool(tree.get(&"parameters/action/active")):
		return _act_clip.animation
	return clip

## PT15-8: ends an emote one-shot early (the sim cleared it: the body moved,
## jumped or was seized). Any other one-shot plays on.
func stop_emote() -> void:
	if tree == null or _act_clip == null or not String(_act_clip.animation).begins_with("emote_"):
		return
	tree.set(&"parameters/action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

## The emote clip for an EmoteCommand id, &"" for none.
static func emote_clip(which: int) -> StringName:
	match which:
		EmoteCommand.CLAP: return &"emote_clap"
		EmoteCommand.SHRUG: return &"emote_shrug"
		EmoteCommand.POINT: return &"emote_point"
		EmoteCommand.RUB: return &"emote_rub"
	return &""

## How far below its feet the figure is drawn this frame by the landing settle
## (world units, >= 0): one half sine, 0 -> SETTLE_DEPTH -> 0 over SETTLE_TIME.
func settle_dip() -> float:
	if _settle_left <= 0.0:
		return 0.0
	return SETTLE_DEPTH * sin(PI * (1.0 - _settle_left / SETTLE_TIME))

## How far above its feet the figure is drawn this frame by a jail hop (world
## units, >= 0): a parabola, 0 -> HOP_HEIGHT -> 0 over HOP_TIME.
func hop_lift() -> float:
	if _hop_for < 0.0:
		return 0.0
	var t: float = clampf(_hop_for / HOP_TIME, 0.0, 1.0)
	return HOP_HEIGHT * 4.0 * t * (1.0 - t)

## Where the carried bundle sits: between the two hands, in world space, as
## posed this frame. Null-safe: Vector3.INF when there is no skeleton.
func hands_point() -> Vector3:
	if skeleton == null or _hand_l < 0 or _hand_r < 0:
		return Vector3.INF
	var mid: Vector3 = (skeleton.get_bone_global_pose(_hand_l).origin
		+ skeleton.get_bone_global_pose(_hand_r).origin) * 0.5
	return skeleton.global_transform * mid
