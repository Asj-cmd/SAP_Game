class_name LocalPlayerInput
extends RefCounted
## One seat: a device, a camera, and the intent the two of them express.
##
## Movement is CAMERA-RELATIVE. Forward is wherever the camera is looking, not
## a fixed world axis, which is what makes look and move independent - you can
## back away from a doorway while watching it, or edge round a corner without
## turning to face the way you are travelling.
##
## Polled every rendered frame, drained once per simulation tick. Those are
## different rates and must stay different: input arrives whenever a stick
## moves, and the simulation only cares at 30 Hz. Sampling inside the tick
## would tie feel to the tick rate.
##
## Emits commands. It never touches the world.

enum Device { KEYBOARD_MOUSE, GAMEPAD }

const STICK_DEADZONE: float = 0.2

var device: Device = Device.KEYBOARD_MOUSE
var pad_id: int = 0
var actor_id: int = SimEntity.NO_ENTITY
var camera: ChaseCamera = null
## Held while a pause panel is up: the seat sends a zero intent and no verbs.
var suspended: bool = false

## Buttons are edge-latched: a tap between two ticks must not be lost, and a
## 30 Hz tick is 33 ms - comfortably shorter than a deliberate press.
## Which buttons were down last frame, so a press can be told from a hold.
var _held: Dictionary[int, bool] = {}
## E: seize or free, whichever CaptureSystem.contextual_verb says (PT10-3).
var _interact_pressed: bool = false
var _carry_pressed: bool = false
var _jump_pressed: bool = false
var _throw_pressed: bool = false

## Mouse motion accrues from events between frames rather than being polled.
var _mouse_motion: Vector2 = Vector2.ZERO

var _intent: Vector3 = Vector3.ZERO
## Held crouch, and the last value actually sent. Change-detected like _intent:
## a stance command every tick would be a packet per tick saying nothing new.
var _crouch: bool = false
var _last_crouch_sent: bool = false
var _has_sent_crouch: bool = false
## Last intent handed to the simulation. Intent persists there, so re-sending
## an unchanged one every tick would be noise.
var _last_sent: Vector3 = Vector3.ZERO
## The world's intent epoch as of the last command sent.
var _intent_epoch: int = -1
## The body the last commands went to.
var _sent_for: int = SimEntity.NO_ENTITY

## The keyboard key for an action, from the player's settings (defaults in a capture or pilot run).
func _key(action: StringName) -> Key:
	return PlayerSettings.current().key_for(action) as Key

func _init(input_device: Device, joypad: int = 0) -> void:
	device = input_device
	pad_id = joypad

func add_mouse_motion(motion: Vector2) -> void:
	if device == Device.KEYBOARD_MOUSE:
		_mouse_motion += motion

## Called every rendered frame: aims the camera, then reads travel relative to
## where it now points.
func poll(delta: float) -> void:
	if camera == null:
		return
	# A pause panel holds the seat: no look, no travel, no button. The sim keeps
	# running; the body just stands still.
	if suspended:
		_mouse_motion = Vector2.ZERO
		_intent = Vector3.ZERO
		_crouch = false
		# Keep the edge latches current so a key held through the panel is not
		# read as a fresh press when it closes.
		_read_button(_key(&"jump"), JOY_BUTTON_A)
		_read_button(_key(&"seize"), JOY_BUTTON_B)
		_read_mouse(MOUSE_BUTTON_LEFT, JOY_BUTTON_X)
		_read_mouse(MOUSE_BUTTON_RIGHT, JOY_BUTTON_RIGHT_SHOULDER)
		_read_throw_key()
		return

	if device == Device.KEYBOARD_MOUSE:
		camera.aim_from_mouse(_mouse_motion)
		_mouse_motion = Vector2.ZERO
	else:
		camera.aim_from_stick(Vector2(
			Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
		), delta)

	var travel: Vector2 = _read_travel()
	_intent = camera.intent_from(travel)

	# SPACE is jump - where every player's thumb already goes for it, and the
	# verb used most often by far.
	if _read_button(_key(&"jump"), JOY_BUTTON_A):
		_jump_pressed = true

	# E is the one interact button (PT10-3; there is no separate free key): seize
	# an intruder, or free a team-mate who has been seized. Which one is decided
	# at drain time by CaptureSystem.contextual_verb, and only that command goes.
	#
	# One button because the player already knows which they mean. Asking them to
	# also know which key expresses it is a second decision with no content in
	# it, and in a chase it is the one they get wrong.
	if _read_button(_key(&"seize"), JOY_BUTTON_B):
		_interact_pressed = true

	# Grab and drop on the left mouse button: the cash is the thing you reach
	# out and take, and it is the only verb aimed at an object in the world.
	if _read_mouse(MOUSE_BUTTON_LEFT, JOY_BUTTON_X):
		_carry_pressed = true

	# Throw on the right mouse button, beside grab, because it is the other
	# thing you do with what is in your hands. Refused by the rules when you
	# are carrying nothing, so it needs no state here. PT13-6: also on a key (Q by
	# default), for a Mac trackpad or a player without a right button. Both are read
	# every frame so each keeps its own edge latch.
	var throw_click: bool = _read_mouse(MOUSE_BUTTON_RIGHT, JOY_BUTTON_RIGHT_SHOULDER)
	var throw_key: bool = _read_throw_key()
	if throw_click or throw_key:
		_throw_pressed = true

	# Crouch is HELD, not pressed. Read level-triggered on purpose - the whole
	# feel of the verb is "stay down while I hold this", and a toggle would
	# leave a player crawling because they tapped it once ten seconds ago.
	# Sent only when it CHANGES, in drain(), like travel intent.
	_crouch = Input.is_physical_key_pressed(_key(&"crouch")) if device == Device.KEYBOARD_MOUSE 		else Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_STICK)

## Screen-relative travel: +x right, -y forward. Turned into world space by
## the camera.
func _read_travel() -> Vector2:
	if device == Device.KEYBOARD_MOUSE:
		var keyed: Vector2 = Vector2(
			float(Input.is_physical_key_pressed(_key(&"right"))) - float(Input.is_physical_key_pressed(_key(&"left"))),
			float(Input.is_physical_key_pressed(_key(&"back"))) - float(Input.is_physical_key_pressed(_key(&"forward")))
		)
		# Normalised so a diagonal is not faster than a cardinal.
		return keyed.normalized() if keyed.length_squared() > 1.0 else keyed

	var stick: Vector2 = Vector2(
		Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
	)
	# A stick that never quite centres should read as released, or the actor
	# creeps forever and the movement test is judging drift.
	return Vector2.ZERO if stick.length() < STICK_DEADZONE else stick

## True on the frame a button goes DOWN, not while it is held.
##
## Level-triggered was wrong and the carry button showed it: grab and drop are
## one toggle, so holding Q for n ticks toggled n times and whether you ended up
## holding the cube came down to the parity of how long you leaned on the key.
## From the chair that reads as "sometimes I have to press it several times".
##
## Seize and free had the quieter version of the same fault - an attempt every
## tick for as long as the key was down, which is a spray of commands where the
## player asked for one thing once.
func _read_button(key: Key, button: JoyButton) -> bool:
	var down: bool = Input.is_physical_key_pressed(key) if device == Device.KEYBOARD_MOUSE 		else Input.is_joy_button_pressed(pad_id, button)
	var was: bool = _held.get(key, false)
	_held[key] = down
	return down and not was

## The throw key's edge (keyboard seats only; a pad throws on its shoulder button).
func _read_throw_key() -> bool:
	if device != Device.KEYBOARD_MOUSE:
		return false
	return _read_button(_key(&"throw"), JOY_BUTTON_INVALID)

## The same edge-latch for a mouse button.
##
## Latched under its own key space rather than the keyboard's: MouseButton and
## Key are separate enumerations that happen to share small integers, so one
## dictionary keyed on the raw value would have LEFT (1) shadowing whatever Key
## also numbers 1.
func _read_mouse(button: MouseButton, pad: JoyButton) -> bool:
	if device != Device.KEYBOARD_MOUSE:
		return _read_button(KEY_NONE, pad)
	var down: bool = Input.is_mouse_button_pressed(button)
	var slot: int = -int(button) - 1
	var was: bool = _held.get(slot, false)
	_held[slot] = down
	return down and not was

## Drains one tick's worth of input into commands.
##
## At most one MoveCommand, and only when the intent actually changed -
## including the change to zero, which is what MoveCommand.stop() is for.
func drain(world: SimWorld, tick: int) -> Array[SimCommand]:
	var commands: Array[SimCommand] = []
	if actor_id == SimEntity.NO_ENTITY:
		return commands

	# The world invalidates standing intent when play restarts, because commands
	# sent while it was not listening were discarded. Forgetting what was last
	# sent is what makes the next tick re-declare it - otherwise a player who
	# held one direction straight through the whistle would never move, having
	# already "said" it during the countdown (SimWorld.invalidate_intent).
	# A new body (a member picked, Random drawn, a rematch) has heard nothing from
	# this seat: re-declare travel and crouch to it, as after an invalidation
	# (PT10-1: the crouch otherwise reached it only on the next key change).
	if _intent_epoch != world.intent_epoch or _sent_for != actor_id:
		_intent_epoch = world.intent_epoch
		_sent_for = actor_id
		_last_sent = Vector3.ZERO
		# Stance is standing intent too, and is discarded by the same
		# invalidation - so it has to be re-declared for the same reason.
		_has_sent_crouch = false

	if not _intent.is_equal_approx(_last_sent):
		_last_sent = _intent
		if _intent == Vector3.ZERO:
			commands.append(MoveCommand.stop(actor_id, tick))
		else:
			commands.append(MoveCommand.move(actor_id, _intent, tick))

	if _jump_pressed:
		_jump_pressed = false
		commands.append(JumpCommand.jump(actor_id, tick))

	if _throw_pressed:
		_throw_pressed = false
		# Thrown where the camera is looking. The arc is fixed by tuning, so
		# this is the whole of the player's aim - which is the point (see
		# ThrowCommand).
		var aim: Vector3 = camera.intent_from(Vector2(0.0, -1.0)) if camera != null 			else Vector3.ZERO
		if aim != Vector3.ZERO:
			commands.append(ThrowCommand.throw(actor_id, aim, tick))

	if not _has_sent_crouch or _crouch != _last_crouch_sent:
		_has_sent_crouch = true
		_last_crouch_sent = _crouch
		commands.append(StanceCommand.new(actor_id, _crouch, tick))

	# Targets are chosen here by proximity, exactly as a bot director would
	# choose them. The simulation re-checks every condition, so a bad pick is
	# refused rather than trusted (§3).
	if _interact_pressed:
		_interact_pressed = false
		var verb: StringName = CaptureSystem.contextual_verb(world, actor_id)
		if verb == &"free":
			var ally: int = _nearest(world, _is_rescue_target, world.tuning.rescue_range)
			if ally != SimEntity.NO_ENTITY:
				commands.append(CaptureCommand.release(actor_id, ally, tick))
		elif verb == &"seize":
			var enemy: int = _nearest(world, _is_capture_target, world.tuning.capture_range, true)
			if enemy != SimEntity.NO_ENTITY:
				commands.append(CaptureCommand.capture(actor_id, enemy, tick))

	if _carry_pressed:
		_carry_pressed = false
		var me: SimEntity = world.get_entity(actor_id)
		if me != null and me.is_carrying():
			commands.append(CarryCommand.drop(actor_id, tick))
		else:
			var loot: int = _nearest(world, _is_carriable_target, world.tuning.pickup_range)
			if loot != SimEntity.NO_ENTITY:
				commands.append(CarryCommand.pick_up(actor_id, loot, tick))

	return commands

## `seize_reach`: measure as a seizure does (CaptureSystem.reach_gap_squared,
## PT10-4: flat for a body standing on a prop), not in plain 3D.
func _nearest(world: SimWorld, predicate: Callable, range_limit: float, seize_reach: bool = false) -> int:
	var me: SimEntity = world.get_entity(actor_id)
	if me == null:
		return SimEntity.NO_ENTITY
	var best: int = SimEntity.NO_ENTITY
	var best_distance: float = range_limit * range_limit
	for entity_id: int in world.sorted_entity_ids():
		var candidate: SimEntity = world.entities[entity_id]
		if entity_id == actor_id or not predicate.call(me, candidate):
			continue
		var distance: float = CaptureSystem.reach_gap_squared(world, me.position, candidate.position) \
			if seize_reach else me.position.distance_squared_to(candidate.position)
		if distance <= best_distance:
			best_distance = distance
			best = entity_id
	return best

## Read-only: a jailed teammate E would free right now, or NO_ENTITY (the HUD's
## "FREE A TEAMMATE" prompt shows exactly when E means free).
func rescue_target(world: SimWorld) -> int:
	if CaptureSystem.contextual_verb(world, actor_id) != &"free":
		return SimEntity.NO_ENTITY
	return _nearest(world, _is_rescue_target, world.tuning.rescue_range)

func _is_capture_target(me: SimEntity, other: SimEntity) -> bool:
	return other.is_actor() and other.team != me.team and not other.is_captured

func _is_rescue_target(me: SimEntity, other: SimEntity) -> bool:
	return other.is_actor() and other.team == me.team and other.is_captured

func _is_carriable_target(_me: SimEntity, other: SimEntity) -> bool:
	return other.is_carriable() and not other.is_held()

func device_name() -> String:
	return "mouse + keys" if device == Device.KEYBOARD_MOUSE else "pad %d" % pad_id
