class_name GameModeDef
extends Resource
## A ruleset: 2v2, 3v3, custom. See ARCHITECTURE.md §4.
##
## A new mode is a new .tres. Not a new code path, and not a constant edited at
## the top of a file.

@export var id: StringName = &""
@export var display_name: String = ""
@export var team_size: int = 2
@export var rounds_to_win: int = 2
@export var round_seconds: float = 300.0
@export var cash_per_team: int = 3
## Lockup timeout: how long a captured actor is held before automatic release.
## How long a seized actor is held when nobody comes for them.
##
## A FALLBACK, not the main way out - rescue is. That is why it is far shorter
## than it looks like it should be: rounds run one to two minutes, so a minute
## in the pen is elimination wearing a timer's clothes, and the player spends
## most of their round watching.
@export var capture_seconds: float = 20.0

## Added to the sentence for each previous capture in the same round.
##
## Being caught twice should cost more than being caught once, or the safest
## play is to throw yourself at the vault repeatedly and treat the pen as a slow
## respawn. Zero turns it off; the count resets between rounds, so a bad round
## is never carried into the next one.
@export var capture_escalation_seconds: float = 0.0
@export var pre_round_seconds: float = 3.0
## The countdown before the FIRST raid of a feud (PT6-9): the longer lineup that
## shows both families. 0 means the same as `pre_round_seconds`. Used while no
## raid of the match has been won yet (a drawn raid 1 replays with it too); every
## later raid counts down `pre_round_seconds` (MatchFlowSystem.countdown_seconds).
@export var first_pre_round_seconds: float = 0.0
## Raid 1's lineup (PT7-4): the wide shot of both families lasts this long, then
## the viewer's own family is shown close for the rest of the countdown.
## Presentation only: the sim never reads it.
@export var lineup_wide_seconds: float = 2.0
@export var round_end_seconds: float = 3.0

## What crouching does to being caught (PT6-5, REVIEW). Two versions, so both can
## be played:
## SNEAK: a crouched body is noticed by bots (and the spotted startle) only within
## TuningDef.sneak_notice_distance, and its footsteps are silent.
## LOW_CATCH: a crouched body can only be seized by a captor who is crouched too,
## and a body carrying cash cannot crouch (one already crouched under something
## stands as soon as there is room).
## Not authored per mode file: the host's setting is stamped onto the match's copy
## (GreyBoxLevel.build_mode duplicates the file) and sent to every guest in the
## lobby state, so every machine's sim reads the same rule from here.
enum CrouchRule { SNEAK, LOW_CATCH }
@export var crouch_rule: CrouchRule = CrouchRule.SNEAK

## The rule for a world with or without a mode: no mode is the default, SNEAK.
static func rule_of(mode: GameModeDef) -> CrouchRule:
	return mode.crouch_rule if mode != null else CrouchRule.SNEAK

## Bundles a team must hold to win a round. Both sides start holding
## `cash_per_team`, so a target of 2N-1 means winning the exchange by two.
func score_to_win() -> int:
	return cash_per_team * 2 - 1
