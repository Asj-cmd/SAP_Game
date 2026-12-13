class_name EmoteCommand
extends SimCommand
## An actor's deadpan emote (PT15-8): a slow clap, a shrug, a point or a money
## rub. Edge-triggered like a jump. NO GAMEPLAY EFFECT: MovementSystem records it
## on the actor (SimEntity.emote_id / emote_tick) for presentation to play, and
## nothing else in the simulation reads it. It goes through the sim rather than a
## side channel because that is the one path that reaches every guest, includes
## bots, and keeps the rules below in one tested place.

const KIND_EMOTE: StringName = &"Emote"

## The four emotes, by id. The wheel and the pad's D-pad use this order:
## up, right, down, left.
const CLAP: int = 1
const SHRUG: int = 2
const POINT: int = 3
const RUB: int = 4
const COUNT: int = 4

## One emote per this many ticks (2 s at 30 Hz), counted from the last accepted
## one. REVIEW.
const COOLDOWN_TICKS: int = 60

## How long each one lasts, ticks: its clip's length (tools/build_figure_anims.gd,
## the `emote_*` rows). After this the sim clears it by itself.
const DURATION_TICKS: Array[int] = [0, 54, 36, 36, 45]

## Which emote: CLAP .. RUB. Anything else is refused by the sim.
var emote: int = 0

func _init(actor: int = SimEntity.NO_ENTITY, which: int = 0, tick: int = 0) -> void:
	super(KIND_EMOTE, actor, tick)
	emote = which

static func make(actor: int, which: int, tick: int = 0) -> EmoteCommand:
	return EmoteCommand.new(actor, which, tick)

## The ticks emote `which` lasts, 0 for an unknown id.
static func duration_of(which: int) -> int:
	return DURATION_TICKS[which] if which >= 1 and which <= COUNT else 0

func to_digest_string() -> String:
	return "%s|e%d" % [super(), emote]
