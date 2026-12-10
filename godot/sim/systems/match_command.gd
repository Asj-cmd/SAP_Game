class_name MatchCommand
extends SimCommand
## Instructions to the match itself rather than to an actor.
##
## Issued by whoever is running the lobby, not by a player in the world, so
## actor_id is NO_ENTITY - these are the system commands SimCommand.
## is_system_command() describes.

const KIND_START_MATCH: StringName = &"StartMatch"
## Reset scores and rounds and play again with the same roster.
const KIND_REMATCH: StringName = &"Rematch"

## The match's random seed (PT14-1): when the command takes effect the world's
## generator restarts from it, so every match (and rematch) plays out its own
## way while staying deterministic on every machine. 0 = keep the generator as it
## is, which every tool and test that starts a match without one relies on.
var seed_value: int = 0

func _init(command_kind: StringName = &"", tick: int = 0, match_seed: int = 0) -> void:
	super(command_kind, SimEntity.NO_ENTITY, tick)
	seed_value = match_seed

## The seed only when there is one, so an unseeded command digests as before.
func to_digest_string() -> String:
	return super() if seed_value == 0 else "%s|s%d" % [super(), seed_value]

static func start(tick: int = 0, match_seed: int = 0) -> MatchCommand:
	return MatchCommand.new(KIND_START_MATCH, tick, match_seed)

static func rematch(tick: int = 0, match_seed: int = 0) -> MatchCommand:
	return MatchCommand.new(KIND_REMATCH, tick, match_seed)
