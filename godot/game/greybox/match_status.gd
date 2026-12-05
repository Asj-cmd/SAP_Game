class_name MatchStatus
extends RefCounted
## The two lines a player cannot play without, until the real HUD (P5-2).
##
## The debug HUD is off by default, which left a player with no clock, no score
## and no word that a round or the match had ended: the bodies froze, reset and
## carried on, and the only way to find out who won was F1. These read the
## confirmed world and are presentation only.

## One line, top of the screen: round, clock, each team's cash and rounds, and
## what is true about your own body.
static func line(world: SimWorld, level: GreyBoxLevel, mine: SimEntity) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%s  %s" % [Words.fill(&"status_round", "ROUND %d", [world.round_number]),
		_clock(world)])
	var teams: PackedStringArray = PackedStringArray()
	for team: TeamDef in level.teams:
		teams.append("%s%s %d (%s)" % [
			"> " if mine != null and mine.team == team.id else "",
			FamilyNames.name_of(team.id), world.score_for(team.id),
			Words.fill(&"status_raids", "rounds %d", [world.round_wins_for(team.id)]),
		])
	parts.append("   ".join(teams))
	parts.append(Words.fill(&"status_target", "cash to win %d", [world.mode.score_to_win()]))
	if mine != null:
		if mine.is_captured:
			parts.append("JAILED %.0fs" % SimWorld.ticks_to_seconds(mine.capture_ticks_remaining))
		elif mine.is_carrying():
			parts.append("CARRYING CASH")
	return "     ".join(parts)

## The big centred message between rounds, or empty while play is on.
static func headline(world: SimWorld, level: GreyBoxLevel, can_rematch: bool) -> String:
	match world.match_phase:
		SimWorld.MatchPhase.COUNTDOWN:
			return "%s\n%.0f" % [Words.fill(&"countdown", "ROUND %d", [world.round_number]),
				ceilf(SimWorld.ticks_to_seconds(world.phase_ticks_remaining))]
		SimWorld.MatchPhase.ROUND_END:
			if world.round_winner == &"":
				return Words.fill(&"round_drawn", "ROUND %d DRAWN - replayed", [world.round_number])
			# Plural (PT7-1): a family name is plural, "KUMAR FAMILY WIN".
			return Words.fill(&"round_won", "%s WIN ROUND %d",
				[_name(level, world.round_winner), world.round_number])
		SimWorld.MatchPhase.MATCH_END:
			var way_on: String = Words.say(&"way_on_host", "[Enter] play again    [F10] menu") \
				if can_rematch else Words.say(&"way_on_guest", "waiting for the host    [F10] menu")
			return "%s  %s\n%s" % [
				Words.fill(&"match_won", "%s WIN THE MATCH", [_name(level, world.match_winner)]),
				_rounds(world, level), way_on]
	return ""

## PT8-5: the small hint line at the top left. Debug text (the network status,
## "[F1] debug HUD") never shows unless the debug HUD is on, in every build; with
## it on, the hint hides and the HUD's first line carries the network status. The
## one exception is a guest still connecting: no match exists yet, so its
## "connecting ... [F10] cancel" line (`network`) overlaps nothing.
static func hint_text(debug_on: bool, role: MatchLink.Role, link_ready: bool, network: String) -> String:
	if debug_on:
		return ""
	if role == MatchLink.Role.GUEST and not link_ready:
		return network
	return ""

## The first family's share of the top bar: 0.5 when both have nothing banked,
## otherwise first / (first + second). A pure function of the two counts.
static func cash_split(first: int, second: int) -> float:
	var total: int = first + second
	if total <= 0:
		return 0.5
	return float(first) / float(total)

static func clock_text(world: SimWorld) -> String:
	return _clock(world)

static func _clock(world: SimWorld) -> String:
	if world.match_phase != SimWorld.MatchPhase.PLAYING:
		return "--:--"
	var seconds: int = ceili(SimWorld.ticks_to_seconds(world.phase_ticks_remaining))
	return "%d:%02d" % [seconds / 60, seconds % 60]

## "2-1": round wins, in team order.
static func rounds_text(world: SimWorld, level: GreyBoxLevel) -> String:
	return _rounds(world, level)

static func _rounds(world: SimWorld, level: GreyBoxLevel) -> String:
	var wins: PackedStringArray = PackedStringArray()
	for team: TeamDef in level.teams:
		wins.append(str(world.round_wins_for(team.id)))
	return "-".join(wins)

## A team's display name (FamilyNames), never its internal id or TeamDef label.
static func _name(_level: GreyBoxLevel, team_id: StringName) -> String:
	return FamilyNames.name_of(team_id).to_upper()
