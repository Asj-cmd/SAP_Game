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
## The bodies the match plays with (PT16-2): when the command takes effect every
## actor NOT in it is removed from the world, so with bots off only seated players
## have bodies. Empty = every actor plays, which solo, bot matches and every tool
## and test that starts a match without one rely on.
var roster: Array[int] = []
## A roster can never be longer than the largest match (4v4).
const MAX_ROSTER: int = 8

func _init(command_kind: StringName = &"", tick: int = 0, match_seed: int = 0,
		bodies: Array[int] = []) -> void:
	super(command_kind, SimEntity.NO_ENTITY, tick)
	seed_value = match_seed
	roster = bodies.duplicate()

## The seed and roster only when there are any, so a plain command digests as before.
func to_digest_string() -> String:
	var said: String = super() if seed_value == 0 else "%s|s%d" % [super(), seed_value]
	return said if roster.is_empty() else "%s|r%s" % [said, ",".join(PackedStringArray(roster))]

static func start(tick: int = 0, match_seed: int = 0, bodies: Array[int] = []) -> MatchCommand:
	return MatchCommand.new(KIND_START_MATCH, tick, match_seed, bodies)

static func rematch(tick: int = 0, match_seed: int = 0, bodies: Array[int] = []) -> MatchCommand:
	return MatchCommand.new(KIND_REMATCH, tick, match_seed, bodies)
