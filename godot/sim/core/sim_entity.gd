class_name SimEntity
extends RefCounted
## An actor or a carriable. See ARCHITECTURE.md §3.
##
## State only - no rules. Every field here is read and written by systems;
## the entity itself decides nothing. The few methods below are derived
## queries over its own fields, not decisions.
##
## Positions are Vector3 from the first commit (§6).

enum Kind {
	ACTOR, ## A player or bot: moves, carries, captures, is captured.
	CARRIABLE, ## Cash: picked up, carried, deposited, returned.
}

## What an actor is doing, as far as the rules are concerned.
##
## Presentation READS this to choose an animation and never writes it, and
## never infers motion by differencing positions between frames either -
## MovementSystem is the only thing that decides which state an actor is in.
## That is the whole reason the state is explicit rather than derived: two
## machines must agree on the state, and a value computed from render-side
## position deltas would not survive interpolation, packet loss, or a pause.
enum MotionState {
	IDLE, ## Standing: no intent, or intent too small to act on.
	MOVING, ## Displacing this tick.
	BLOCKED, ## Pushing into geometry: intent, but nowhere to go.
	HELD, ## Captured. Cannot act until released.
	AIRBORNE, ## Off the ground under its own impulse, or falling.
}

## How tall the body is right now. Separate from MotionState because it is
## orthogonal to it: an actor can be CROUCHED and IDLE, CROUCHED and MOVING, or
## CROUCHED and BLOCKED, and folding the two into one enum would multiply out
## every combination (ARCHITECTURE.md §9 - movement is a state machine, and this
## is the second axis of it).
##
## Owned by MovementSystem, like MotionState, and for the same reason: two
## machines must agree, and a value derived from what the renderer is drawing
## would not survive interpolation or a dropped packet.
enum Stance {
	STANDING, ## Full height. The default, and what every rule assumes.
	CROUCHED, ## Reduced height: fits under a crouch_gap, and moves slower.
}

## Sentinel for "no entity" in id-valued fields. Real ids start at 1, assigned
## by SimWorld, so 0 is unambiguous.
const NO_ENTITY: int = 0

var id: int = NO_ENTITY
var kind: Kind = Kind.ACTOR
## Owning team for an actor; for a carriable, the team it originally belongs to.
var team: StringName = &""
## Roster slot within its team, for spawn placement. Meaningless for carriables.
var slot: int = 0
var is_bot: bool = false

var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
## Owned by MovementSystem. See MotionState.
var motion_state: MotionState = MotionState.IDLE
## Standing on something solid. Owned by MovementSystem; presentation reads it
## alongside motion_state to tell walking from falling, and never derives it
## from position deltas.
var is_grounded: bool = false
## Owned by MovementSystem. See Stance.
var stance: Stance = Stance.STANDING
## Whether this actor is ASKING to be crouched. Intent, exactly like
## move_intent, and for the same reason: the client says what it wants and the
## simulation decides whether it gets it. An actor under a counter cannot stand
## up, so wanting to is not the same as doing it.
var crouch_intent: bool = false
## Whether this actor is ASKING to jump. Edge-triggered by the sender and
## cleared the moment it is spent, so a held button is one jump rather than a
## jump every tick - the same lesson the carry toggle taught.
var jump_intent: bool = false
## Jumps asked for while captured, owned by MovementSystem: 0-255, wrapping,
## back to 0 once free. Moves nothing; presentation draws a hop in place when
## it changes (D9: a jailed player can still jump, but not move).
var held_jumps: int = 0
## PT15-8: the emote playing (EmoteCommand.CLAP .. RUB), NO_EMOTE when none, and
## the tick the last one was accepted (-1: never). Owned by MovementSystem: set on
## an accepted EmoteCommand, cleared by moving, jumping, carrying, a seizure or
## the emote's own length running out. No rule reads them; presentation plays the
## clip when `emote_tick` changes and stops it when `emote_id` clears.
const NO_EMOTE: int = 0
var emote_id: int = NO_EMOTE
var emote_tick: int = -1
## Desired direction of travel, magnitude 0..1, in world space.
##
## Persists until the actor sends a different one, rather than being consumed
## each tick: a client emits these at input rate, not tick rate, and a dropped
## packet should not make an actor stutter to a halt. Stopping is an explicit
## zero intent.
var move_intent: Vector3 = Vector3.ZERO
## Zone containing `position`, refreshed by the system that moves this entity
## so downstream rules need not re-resolve it.
var zone_id: StringName = &""

## ACTOR: the carriable it holds. CARRIABLE: NO_ENTITY (see carried_by).
var carrying_id: int = NO_ENTITY
## CARRIABLE: the actor holding it, or NO_ENTITY when at rest.
var carried_by: int = NO_ENTITY
## CARRIABLE: in flight after a throw, and still moving.
##
## A thrown bundle is NOT a physics body (ARCHITECTURE §2 - physics is not
## bit-identical across platforms, so it cannot be lockstepped). It is a
## deterministic ballistic arc integrated by CarrySystem at the fixed timestep,
## which makes it an ordinary part of the simulation that rolls back and
## replays like anything else.
var in_flight: bool = false
## CARRIABLE: zone whose score it currently counts toward, empty when in transit.
var scored_for_team: StringName = &""
## Where this entity belongs at the start of a round: an actor's spawn, a
## carriable's home. MatchFlowSystem restores it between rounds, so a round
## reset needs no knowledge of content layout beyond what was stamped here.
var origin_position: Vector3 = Vector3.ZERO

var is_captured: bool = false
## Times this actor has been seized in the current round.
##
## Drives the escalating sentence, and is reset by MatchFlowSystem between
## rounds so a bad round is never carried into the next one.
var captures_this_round: int = 0
## Ticks of lockup remaining. Counted down by the capture system; never a clock (§3).
var capture_ticks_remaining: int = 0
## Tick on which this actor was seized, -1 when free.
##
## Commands resolve before per-tick updates, so without this the countdown
## would take its first step on the very tick of the capture and a two-second
## sentence would run 1.967s. The sentence starts the tick AFTER the grab.
var captured_on_tick: int = -1

## Ticks value meaning "this grant never runs out on its own", used for a zone
## whose safe_duration_seconds says the shelter has no timer. Deliberately does
## not name the authored number: which value carries that meaning is content's
## business, and restating it here is the drift WORLD_AUTHORING.md §9 is about.
const SAFE_UNLIMITED: int = -1

## Safe-room protection, owned entirely by CaptureSystem.
##
## The zone currently granting protection, empty when unprotected. Held as an
## id rather than a bool so that leaving and re-entering restarts the grant -
## which is what makes a timed safe room a repeatable tactic rather than a
## once-per-round consumable.
var safe_zone_id: StringName = &""
## Ticks of protection left: SAFE_UNLIMITED for no limit, 0 once lapsed.
var safe_ticks_remaining: int = 0
## Protection given up early (by pickup) rather than run out. Cleared on
## re-entry, so it records this visit only.
var safe_forfeited: bool = false

func _init(entity_id: int = NO_ENTITY, entity_kind: Kind = Kind.ACTOR) -> void:
	id = entity_id
	kind = entity_kind

func is_actor() -> bool:
	return kind == Kind.ACTOR

func is_carriable() -> bool:
	return kind == Kind.CARRIABLE

func is_carrying() -> bool:
	return carrying_id != NO_ENTITY

func is_held() -> bool:
	return carried_by != NO_ENTITY

## Can this actor act at all this tick? Captured actors are inert until freed.
func is_active() -> bool:
	return not is_captured

## Is this actor currently shielded from capture by a safe room?
func is_protected() -> bool:
	if safe_zone_id == &"" or safe_forfeited:
		return false
	return safe_ticks_remaining != 0

## Drops all safe-room protection. Called on leaving a safe zone, and on being
## captured, so a released actor never carries a stale grant back out.
func clear_safety() -> void:
	safe_zone_id = &""
	safe_ticks_remaining = 0
	safe_forfeited = false

## Field-by-field copy. SimWorld snapshots through this, so a stored state
## cannot alias the live one and drift as the simulation continues.
func duplicate_entity() -> SimEntity:
	var copy: SimEntity = SimEntity.new(id, kind)
	copy.team = team
	copy.slot = slot
	copy.is_bot = is_bot
	copy.position = position
	copy.velocity = velocity
	copy.motion_state = motion_state
	copy.is_grounded = is_grounded
	copy.stance = stance
	copy.crouch_intent = crouch_intent
	copy.jump_intent = jump_intent
	copy.held_jumps = held_jumps
	copy.emote_id = emote_id
	copy.emote_tick = emote_tick
	copy.move_intent = move_intent
	copy.zone_id = zone_id
	copy.carrying_id = carrying_id
	copy.carried_by = carried_by
	copy.scored_for_team = scored_for_team
	copy.in_flight = in_flight
	copy.origin_position = origin_position
	copy.is_captured = is_captured
	copy.captures_this_round = captures_this_round
	copy.capture_ticks_remaining = capture_ticks_remaining
	copy.captured_on_tick = captured_on_tick
	copy.safe_zone_id = safe_zone_id
	copy.safe_ticks_remaining = safe_ticks_remaining
	copy.safe_forfeited = safe_forfeited
	return copy

## Scratch buffer for float_bits(). Reused rather than allocated per call:
## the digest walks six floats per entity and may run every tick as a desync
## check. The simulation is single-threaded, so sharing one buffer is safe.
static var _float_scratch: PackedByteArray = _new_float_scratch()

static func _new_float_scratch() -> PackedByteArray:
	var buffer: PackedByteArray = PackedByteArray()
	buffer.resize(8)
	return buffer

## Exact IEEE-754 bit pattern of `value`, as a signed 64-bit integer.
##
## The digest compares these rather than a rounded decimal. A %.4f rendering
## hides every divergence below 1e-4 - which is the scale cross-platform float
## drift STARTS at, and precisely what the digest exists to catch. A digest
## that rounds away the errors it is looking for is worse than no digest,
## because it reports agreement that was never verified.
static func float_bits(value: float) -> int:
	_float_scratch.encode_double(0, value)
	return _float_scratch.decode_s64(0)

## Canonical text form, fed into SimWorld's state digest. Floats appear as raw
## bits; use to_debug_string() when a human needs to read it.
func to_digest_string() -> String:
	return "E%d|k%d|t%s|s%d|p%d,%d,%d|v%d,%d,%d|m%d,%d|w%d,%d,%d|F%d|i%d,%d,%d|z%s|c%d|h%d|f%s,%d|g%d,%d,%d|x%d|r%d|o%d|n%d|S%s,%d,%d|e%d,%d" % [
		id, kind, team, slot,
		float_bits(position.x), float_bits(position.y), float_bits(position.z),
		float_bits(velocity.x), float_bits(velocity.y), float_bits(velocity.z),
		motion_state, 1 if is_grounded else 0,
		stance, 1 if crouch_intent else 0, 1 if jump_intent else 0,
		held_jumps,
		float_bits(move_intent.x), float_bits(move_intent.y), float_bits(move_intent.z),
		zone_id, carrying_id, carried_by, scored_for_team,
		1 if in_flight else 0,
		float_bits(origin_position.x), float_bits(origin_position.y), float_bits(origin_position.z),
		1 if is_captured else 0, capture_ticks_remaining, captured_on_tick,
		captures_this_round,
		safe_zone_id, safe_ticks_remaining, 1 if safe_forfeited else 0,
		emote_id, emote_tick,
	]

## Human-readable rendering for logs and debugging. Deliberately NOT what the
## digest hashes: rounded decimals are for eyes, exact bits are for
## correctness. Changing this cannot affect desync detection.
func to_debug_string() -> String:
	return "E%d|k%d|t%s|s%d|p%.4f,%.4f,%.4f|v%.4f,%.4f,%.4f|z%s|c%d|h%d|f%s,%d|g%d,%d,%d|x%d|r%d" % [
		id, kind, team, slot,
		position.x, position.y, position.z,
		velocity.x, velocity.y, velocity.z,
		zone_id, carrying_id, carried_by, scored_for_team,
		1 if in_flight else 0,
		float_bits(origin_position.x), float_bits(origin_position.y), float_bits(origin_position.z),
		1 if is_captured else 0, capture_ticks_remaining,
	]
