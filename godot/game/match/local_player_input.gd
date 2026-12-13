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
## How far a stick must move to count as "the pad was used" (PA-5, `note_event`).
const USED_AXIS: float = 0.5

## PA-5: the device this machine's player touched last, for the help text (pad
## names or key names), and the pad it was. Static: one player at the keyboard.
static var last_device: Device = Device.KEYBOARD_MOUSE
static var last_pad: int = -1

var device: Device = Device.KEYBOARD_MOUSE
## A GAMEPAD seat's pad (the split keeps one pad a seat). A KEYBOARD_MOUSE seat
## reads the most recently used connected pad as well (single view, PA-5).
var pad_id: int = 0
var actor_id: int = SimEntity.NO_ENTITY
var camera: ChaseCamera = null
## Held while a pause panel is up: the seat sends a zero intent and no verbs.
var suspended: bool = false

## Buttons are edge-latched: a tap between two ticks must not be lost, and a
## 30 Hz tick is 33 ms - comfortably shorter than a deliberate press.
## Which actions were down last frame, so a press can be told from a hold.
var _held: Dictionary[StringName, bool] = {}
## E: seize or free, whichever CaptureSystem.contextual_verb says (PT10-3).
var _interact_pressed: bool = false
var _carry_pressed: bool = false
var _jump_pressed: bool = false
var _throw_pressed: bool = false
## PT15-7: a grab or RB press since the last `take_watch_press` (the jail watch).
var _watch_pressed: bool = false

## True once per grab / throw-button press, read every frame by GameMain.
func take_watch_press() -> bool:
	var pressed: bool = _watch_pressed
	_watch_pressed = false
	return pressed

## PT15-8: the emote wheel. While the emote binding (T) is held on a keyboard
## seat the wheel is open: the mouse moves `wheel_aim` instead of the camera, 1-4
## pick an emote at once, and letting go fires the slot the mouse points at (if
## it moved past WHEEL_DEAD). The pad fires one on each D-pad press, no wheel.
## Slots: up clap, right shrug, down point, left money rub (EmoteCommand order).
const WHEEL_RADIUS: float = 120.0
const WHEEL_DEAD: float = 25.0
const DPAD: Array[int] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]
var wheel_open: bool = false
var wheel_aim: Vector2 = Vector2.ZERO
var _wheel_number_used: bool = false
var _emote_pressed: int = 0
var _emote_held: Dictionary[int, bool] = {}

## The wheel slot (EmoteCommand.CLAP .. RUB) `aim` points at in screen terms
## (+x right, +y down), 0 inside `dead`. Ties go to up / down.
static func wheel_slot(aim: Vector2, dead: float = WHEEL_DEAD) -> int:
	if aim.length() < dead:
		return 0
	if absf(aim.x) > absf(aim.y):
		return EmoteCommand.SHRUG if aim.x > 0.0 else EmoteCommand.RUB
	return EmoteCommand.CLAP if aim.y < 0.0 else EmoteCommand.POINT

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

## The binding for an action (a key, or minus a mouse button), from the player's
## settings (defaults in a capture or pilot run).
func _key(action: StringName) -> int:
	return PlayerSettings.current().key_for(action)

## Whether a binding is held: a physical key, or (negative) a mouse button.
static func binding_down(code: int) -> bool:
	if code > 0:
		return Input.is_physical_key_pressed(code as Key)
	if code < 0:
		return Input.is_mouse_button_pressed((-code) as MouseButton)
	return false

## The pad a single-view seat reads: the last one used if still connected, else
## the first connected one, else -1 (none).
static func shared_pad() -> int:
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.has(last_pad):
		return last_pad
	return pads[0] if not pads.is_empty() else -1

## Whether `action` is held on the keyboard / mouse or on the shared pad (for a
## held action read outside a seat: the big map).
static func action_held(action: StringName) -> bool:
	if binding_down(PlayerSettings.current().key_for(action)):
		return true
	var pad: int = shared_pad()
	return pad >= 0 and PlayerSettings.PAD_BUTTONS.has(action) \
		and Input.is_joy_button_pressed(pad, PlayerSettings.PAD_BUTTONS[action] as JoyButton)

## Notes which device an event came from (`last_device`, `last_pad`). Mouse
## motion counts only when the mouse is captured (a pointer resting on a menu
## must not flip the help text back).
static func note_event(event: InputEvent) -> void:
	var pad_button: InputEventJoypadButton = event as InputEventJoypadButton
	var pad_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if (pad_button != null and pad_button.pressed) \
			or (pad_motion != null and absf(pad_motion.axis_value) >= USED_AXIS):
		last_device = Device.GAMEPAD
		last_pad = event.device
		return
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	if (key != null and key.pressed) or (click != null and click.pressed):
		last_device = Device.KEYBOARD_MOUSE

## PA-5: Godot's own ui_* actions already move the focus with the d-pad and the
## left stick, but accept and cancel have no pad button. A presses the focused
## button, B cancels (closes a dropdown). Added once, at start-up.
static func add_pad_menu_buttons() -> void:
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var press: InputEventJoypadButton = InputEventJoypadButton.new()
		press.button_index = pair[1]
		press.device = -1  # any pad
		if InputMap.has_action(pair[0]) and not InputMap.action_has_event(pair[0], press):
			InputMap.action_add_event(pair[0], press)

## True when the help text should name pad buttons.
static func pad_in_use() -> bool:
	return last_device == Device.GAMEPAD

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
		wheel_open = false
		_read_emote_presses(_pad())
		# Keep the edge latches current so a key held through the panel is not
		# read as a fresh press when it closes.
		for action: StringName in EDGE_ACTIONS:
			_read_button(action)
		return

	var pad: int = _pad()
	_read_emote_wheel()
	if device == Device.KEYBOARD_MOUSE:
		camera.aim_from_mouse(_mouse_motion)
		_mouse_motion = Vector2.ZERO
	if pad >= 0:
		camera.aim_from_stick(Vector2(
			Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		), delta)

	var travel: Vector2 = _read_travel()
	_intent = camera.intent_from(travel)

	# SPACE is jump - where every player's thumb already goes for it, and the
	# verb used most often by far.
	if _read_button(&"jump"):
		_jump_pressed = true

	# E is the one interact button (PT10-3; there is no separate free key): seize
	# an intruder, or free a team-mate who has been seized. Which one is decided
	# at drain time by CaptureSystem.contextual_verb, and only that command goes.
	#
	# One button because the player already knows which they mean. Asking them to
	# also know which key expresses it is a second decision with no content in
	# it, and in a chase it is the one they get wrong.
	if _read_button(&"seize"):
		_interact_pressed = true

	# Grab and drop on the left mouse button by default (PA-5: rebindable, pad X):
	# the cash is the thing you reach out and take, and it is the only verb aimed
	# at an object in the world.
	if _read_button(&"grab"):
		_carry_pressed = true
		_watch_pressed = true

	# Throw on the right mouse button, beside grab, because it is the other
	# thing you do with what is in your hands. Refused by the rules when you
	# are carrying nothing, so it needs no state here. PT13-6: also on a key (Q by
	# default), for a Mac trackpad or a player without a right button. PA-5: both
	# are bindings (`throw` Q, `throw_alt` right click; the pad's RB is `throw`'s),
	# each read every frame so each keeps its own edge latch.
	var throw_first: bool = _read_button(&"throw")
	var throw_second: bool = _read_button(&"throw_alt")
	if throw_first or throw_second:
		_throw_pressed = true
	# PT15-7: in jail, grab (LMB) or the pad's RB (throw's button) moves the camera
	# to the next free teammate. The verb's own command still goes (refused in jail).
	if throw_first:
		_watch_pressed = true

	# Crouch is HELD, not pressed. Read level-triggered on purpose - the whole
	# feel of the verb is "stay down while I hold this", and a toggle would
	# leave a player crawling because they tapped it once ten seconds ago.
	# Sent only when it CHANGES, in drain(), like travel intent.
	_crouch = _down(&"crouch")

	var dpad: int = _read_emote_presses(pad)
	if dpad != 0:
		_emote_pressed = dpad

## PT15-8: the keyboard wheel, read before the camera takes the mouse (an open
## wheel takes the motion instead). See WHEEL_RADIUS.
func _read_emote_wheel() -> void:
	var held: bool = device == Device.KEYBOARD_MOUSE and binding_down(_key(&"emote"))
	if held:
		if not wheel_open:
			wheel_aim = Vector2.ZERO
			_wheel_number_used = false
		wheel_open = true
		wheel_aim = (wheel_aim + _mouse_motion).limit_length(WHEEL_RADIUS)
		_mouse_motion = Vector2.ZERO
		for i: int in EmoteCommand.COUNT:
			var down: bool = Input.is_physical_key_pressed((KEY_1 + i) as Key)
			if down and not _emote_held.get(-1 - i, false):
				_emote_pressed = i + 1
				_wheel_number_used = true
			_emote_held[-1 - i] = down
		return
	if wheel_open:
		wheel_open = false
		var slot: int = wheel_slot(wheel_aim)
		if not _wheel_number_used and slot != 0:
			_emote_pressed = slot

## D-pad presses (edge-latched per button) as an emote id, 0 for none.
func _read_emote_presses(pad: int) -> int:
	var fired: int = 0
	for i: int in DPAD.size():
		var down: bool = pad >= 0 and Input.is_joy_button_pressed(pad, DPAD[i] as JoyButton)
		if down and not _emote_held.get(DPAD[i], false):
			fired = i + 1
		_emote_held[DPAD[i]] = down
	return fired

## The actions read as presses (edge-latched), in the order poll reads them.
const EDGE_ACTIONS: Array[StringName] = [&"jump", &"seize", &"grab", &"throw", &"throw_alt"]

## The pad this seat reads, or -1: its own in the split, the shared one in single view.
func _pad() -> int:
	if device == Device.GAMEPAD:
		return pad_id
	return shared_pad()

## Whether `action` is held right now on this seat's devices.
func _down(action: StringName) -> bool:
	if device == Device.KEYBOARD_MOUSE and binding_down(_key(action)):
		return true
	var pad: int = _pad()
	return pad >= 0 and PlayerSettings.PAD_BUTTONS.has(action) \
		and Input.is_joy_button_pressed(pad, PlayerSettings.PAD_BUTTONS[action] as JoyButton)

## Screen-relative travel: +x right, -y forward. Turned into world space by
## the camera. Keys and the left stick add up (single view reads both), capped
## at full strength.
func _read_travel() -> Vector2:
	var travel: Vector2 = Vector2.ZERO
	if device == Device.KEYBOARD_MOUSE:
		travel = Vector2(
			float(binding_down(_key(&"right"))) - float(binding_down(_key(&"left"))),
			float(binding_down(_key(&"back"))) - float(binding_down(_key(&"forward")))
		)
	var pad: int = _pad()
	if pad >= 0:
		var stick: Vector2 = Vector2(
			Input.get_joy_axis(pad, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		)
		# A stick that never quite centres should read as released, or the actor
		# creeps forever and the movement test is judging drift.
		if stick.length() >= STICK_DEADZONE:
			travel += stick
	# Normalised so a diagonal is not faster than a cardinal.
	return travel.normalized() if travel.length_squared() > 1.0 else travel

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
##
## PA-5: latched per ACTION (its key or mouse button, or its pad button), so two
## actions never share a latch whatever they are bound to.
func _read_button(action: StringName) -> bool:
	var down: bool = _down(action)
	var was: bool = _held.get(action, false)
	_held[action] = down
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

	if _emote_pressed != 0:
		commands.append(EmoteCommand.make(actor_id, _emote_pressed, tick))
		_emote_pressed = 0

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
