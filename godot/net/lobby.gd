class_name Lobby
extends RefCounted
## Who is in the match, which seat they hold, and what happens when they go.
##
## A pure model. It touches no transport, no world and no bots - it is given
## facts (someone arrived, someone vanished, a tick passed) and reports
## decisions as LobbyEvents for the caller to carry out. That is what lets the
## whole of it be tested headless, and it keeps the roster rules in one place
## instead of spread through the code that reacts to them.
##
## Three things are load-bearing here.
##
## AUTHORITY IS A ROLE, NEVER AN IDENTITY. Nothing asks "is this peer 1"; it
## asks who currently holds the role. Host migration is NOT built - a match ends
## when the host goes - but nothing here assumes the host is unique in what it
## KNOWS, because it is not: every guest already holds an identical confirmed
## world and could continue from it. Migration stays a matter of moving the role
## and picking a successor, rather than a rewrite.
##
## A SEAT OUTLIVES ITS OCCUPANT. Dropping out, a bot holding the place, and
## coming back are three changes to one seat, and the actor in the world never
## changes. Reconnecting is therefore the snapshot path that already exists,
## with nothing new underneath it.
##
## LEAVING IS NOT IMMEDIATE. A connection hiccup must not eject anybody. A seat
## goes quiet, waits out a grace window, and only then is handed to a bot - and
## the bot gives it straight back. Anything else punishes players for their
## router.

enum Phase {
	GATHERING, ## Assembling. Seats can still change hands freely.
	IN_MATCH, ## Playing. Seats change hands only through absence and return.
	ENDED, ## Over. See `ended_reason`.
}

## A player's member choice when they have not picked one (PT4-3). Any other
## value is a slot of their own family: slot n IS a member (dad, mom, ...), and
## only the slots that exist at the team size can be picked.
const RANDOM: int = -1

var phase: Phase = Phase.GATHERING
var seats: Array[LobbySeat] = []
## The peer currently holding the authority ROLE. Compared against, never
## assumed: see the note above about migration.
var authority: int = SessionTransport.HOST_PEER
## Opt-in, and the default is off. Nobody has to play against bots.
var bots_enabled: bool = false
## How long a seat stays a player's after they vanish, in ticks.
var grace_ticks: int = 0
var ended_reason: String = ""
## Why the last fill placed fewer bots than it could, from BotCrew.
var bots_declined: String = ""
## The host locked the teams (PT11-7): no player picks, moves or swaps until it
## unlocks. A new player may still join an open seat.
var locked: bool = false
## Identities the host removed (PT11-7). Not admitted again while this lobby
## lives (the host leaving the lobby ends it).
var kicked: PackedStringArray = PackedStringArray()
## PT16-2: actors the match was started WITHOUT (bots off, nobody seated): they were
## removed from the world at the start, so no draw or arriving player may be put on
## one. Set by the host at Start (`MatchLink.settle_roster`); empty = every seat has
## a body.
var bodiless: Array[int] = []

## What Start is refused with when a family would have nobody (PT16-2), a words key.
const START_EMPTY_FAMILY: StringName = &"start_empty_family"
const START_EMPTY_FAMILY_TEXT: String = "Each family needs at least one player: move someone or turn on bots."
## What a player arriving at a running match with no free body is told (PT16-2).
const NO_BODY_REFUSAL: String = "the feud started without bots; join the next one"

## What a seat change is refused with while the teams are locked.
const LOCKED_REFUSAL: String = "the host has locked the teams"
const STARTED_REFUSAL: String = "the match has started"

static func create(grace: int, allow_bots: bool = false) -> Lobby:
	var lobby: Lobby = Lobby.new()
	lobby.grace_ticks = maxi(0, grace)
	lobby.bots_enabled = allow_bots
	return lobby

## Lays out one seat per roster slot, mirroring the world's actors.
func seat_roster(world: SimWorld) -> void:
	seats.clear()
	for actor_id: int in world.actor_ids():
		var actor: SimEntity = world.get_entity(actor_id)
		seats.append(LobbySeat.make(actor.team, actor.slot, actor_id))

func holds_authority(local_peer: int) -> bool:
	return local_peer != 0 and local_peer == authority

func is_ended() -> bool:
	return phase == Phase.ENDED

# ---- arriving ----

## Seats an arriving player, or gives them back the seat they left.
##
## Reclaiming comes FIRST and is matched on identity rather than on the peer id,
## because a peer id names a connection and a reconnecting player has a new one.
## Getting this the wrong way round would hand a returning player a fresh seat
## and leave a bot holding their old one for the rest of the match.
##
## `wanted` (PT4-3) is the member a NEW player asks for, as a slot of the family
## they are seated in, or RANDOM. A returning player keeps the seat, and so the
## member, they had; `wanted` is ignored for them. A wanted member that is not
## free leaves the player on Random rather than turning them away.
func admit(identity: String, peer: int, display_name: String, tick: int,
		wanted: int = RANDOM) -> LobbyEvent:
	if phase == Phase.ENDED:
		return LobbyEvent.ended(ended_reason)
	if kicked.has(identity):
		return LobbyEvent.about(LobbyEvent.Kind.SEAT_FREED, null, "removed by the host")

	var existing: LobbySeat = seat_of(identity)
	if existing != null:
		var was_held: bool = existing.is_being_held()
		existing.peer = peer
		existing.occupancy = LobbySeat.Occupancy.HUMAN
		existing.presence = LobbySeat.Presence.PRESENT
		existing.absent_since = -1
		existing.held_for = ""
		if display_name != "":
			existing.display_name = display_name
		# Reclaimed rather than joined: the caller must release the bot and send
		# a snapshot. Both are paths that already exist.
		return LobbyEvent.about(
			LobbyEvent.Kind.RECLAIMED if was_held else LobbyEvent.Kind.SEAT_TAKEN,
			existing
		)

	var seat: LobbySeat = _next_open_seat()
	if seat == null:
		return LobbyEvent.about(LobbyEvent.Kind.SEAT_FREED, null,
			"the match is full" if bodiless.is_empty() else NO_BODY_REFUSAL)

	seat.clear_occupant()
	seat.identity = identity
	seat.peer = peer
	seat.display_name = display_name
	seat.occupancy = LobbySeat.Occupancy.HUMAN
	if wanted != RANDOM:
		choose(identity, wanted)
	return LobbyEvent.about(LobbyEvent.Kind.SEAT_TAKEN, seat_of(identity))

## Keeps the sides even as players arrive: the emptier team gets the next one.
##
## Same principle as the bot fill - nobody should be handed an advantage by
## whoever happened to click first - and it means a lobby that fills up
## naturally needs no rebalancing at the end.
##
## An empty seat first, and failing that a seat a bot was merely FILLING. A bot
## exists so that a short-handed lobby still plays; it must never be the reason
## a real player cannot get in. This was found the hard way: a two-seat match
## with one host and one filler bot had no room for anybody, and a guest that
## asked to join was turned away without being told.
##
## A seat a bot is HOLDING for an absent player is not available. That seat is
## already somebody's, and they are expected back.
func _next_open_seat() -> LobbySeat:
	var empty: LobbySeat = _emptiest_where(true)
	return empty if empty != null else _emptiest_where(false)

## Teams are compared by the PEOPLE seated on them (PT10-7): a filler bot is not
## a reason to send a player to the other family. Counting bots too seated a
## guest in the host's family whenever "fill with bots" was on, because the fill
## leaves every family full and the first bot seat (the host's family) won.
func _emptiest_where(want_empty: bool) -> LobbySeat:
	var occupied: Dictionary[StringName, int] = {}
	for seat: LobbySeat in seats:
		occupied[seat.team] = occupied.get(seat.team, 0) + (1 if seat.is_persons() else 0)

	var best: LobbySeat = null
	for seat: LobbySeat in seats:
		var eligible: bool = seat.is_open() if want_empty else (
			seat.occupancy == LobbySeat.Occupancy.BOT and seat.held_for == ""
		)
		# PT16-2: a seat whose body was removed at the start has nothing to play.
		if not eligible or bodiless.has(seat.actor_id):
			continue
		if best == null or occupied[seat.team] < occupied[best.team]:
			best = seat
	return best

# ---- player names (PT5-1) ----

## Sets the name a seated player is shown as: `typed` cleaned
## (`LobbyState.clean_player`), "Player" when that leaves nothing, and numbered
## " 2", " 3", ... when another player's seat already shows it (case does not
## matter). Only the host calls this, so the host's copy decides the numbers.
## Returns the name given, or "" when `identity` holds no seat.
func rename(identity: String, typed: String) -> String:
	var mine: LobbySeat = seat_of(identity)
	if mine == null:
		return ""
	var base: String = LobbyState.clean_player(typed)
	if base == "":
		base = LobbyState.DEFAULT_PLAYER
	var shown: String = base
	var number: int = 1
	while _name_taken(shown, mine):
		number += 1
		shown = "%s %d" % [base, number]
	mine.display_name = shown
	return shown

func _name_taken(shown: String, mine: LobbySeat) -> bool:
	for seat: LobbySeat in seats:
		if seat != mine and seat.is_persons() and seat.display_name.to_lower() == shown.to_lower():
			return true
	return false

# ---- choosing a member (PT4-3) ----

## A player asks to play member `slot` of their own family, or RANDOM. Returns
## "" when done, else why not (shown to that player). Only while GATHERING, and
## never another family: players do not change sides here.
##
## A member somebody PICKED is theirs: asking for it is refused, naming them. A
## member a Random player only sits on provisionally is not: the two swap, so
## the Random player lands on the asker's old seat. An empty member or one a
## filler bot holds is simply taken (the caller releases the bot and refills).
##
## `team` (PT8-4, REVIEW): a member of the OTHER family, from the lobby's seat
## cards. Only an empty member or one a filler bot holds; a seat that is a
## person's (picked or Random, or held for one) is refused, naming them: players
## never swap across families. &"" or the player's own family = as above.
func choose(identity: String, slot: int, team: StringName = &"") -> String:
	if phase != Phase.GATHERING:
		return STARTED_REFUSAL
	if locked:
		return LOCKED_REFUSAL
	var mine: LobbySeat = seat_of(identity)
	if mine == null:
		return "you are not seated"
	if slot == RANDOM:
		mine.chosen = false
		return ""
	var crossing: bool = team != &"" and team != mine.team
	var target: LobbySeat = seat_at(team if crossing else mine.team, slot)
	if target == null:
		return "there is no such member at this team size"
	if crossing and target.is_persons():
		return "taken by %s" % (target.display_name if target.display_name != "" else "another player")
	if target != mine:
		if target.is_persons():
			if target.chosen:
				var who: String = target.display_name if target.display_name != "" else "another player"
				return "taken by %s" % who
			var mover: LobbySeat = LobbySeat.new()
			mover.copy_occupant_from(mine)
			mine.copy_occupant_from(target)
			target.copy_occupant_from(mover)
		else:
			target.copy_occupant_from(mine)
			mine.clear_occupant()
	target.chosen = true
	return ""

# ---- the host arranging the teams (PT11-7) ----

## The host puts player `identity` on member `slot` of `team`: an empty seat or
## one a filler bot holds, of EITHER family (the host is arranging the teams;
## players still never cross onto a person, `choose`). Their old seat empties and
## the move counts as their pick. A person's seat is refused, naming them (swap
## instead). Returns "" or why not. Only while gathering and unlocked.
func host_move(identity: String, team: StringName, slot: int) -> String:
	var refused: String = _arranging()
	if refused != "":
		return refused
	var mine: LobbySeat = seat_of(identity)
	if mine == null:
		return "that player is not seated"
	var target: LobbySeat = seat_at(team, slot)
	if target == null:
		return "there is no such member at this team size"
	if target != mine:
		if target.is_persons():
			return "taken by %s" % (target.display_name if target.display_name != "" else "another player")
		target.copy_occupant_from(mine)
		mine.clear_occupant()
	target.chosen = true
	return ""

## The host exchanges the seats of two players (any families). Both count as
## picked. Returns "" or why not. Only while gathering and unlocked.
func host_swap(identity_a: String, identity_b: String) -> String:
	var refused: String = _arranging()
	if refused != "":
		return refused
	var a: LobbySeat = seat_of(identity_a)
	var b: LobbySeat = seat_of(identity_b)
	if a == null or b == null:
		return "that player is not seated"
	if a != b:
		var mover: LobbySeat = LobbySeat.new()
		mover.copy_occupant_from(a)
		a.copy_occupant_from(b)
		b.copy_occupant_from(mover)
	a.chosen = true
	b.chosen = true
	return ""

## The host removes player `identity` from the lobby: their seat empties (the
## caller refills it) and they are not admitted again while this lobby lives.
## Never the host itself; only while gathering (a lock does not stop it).
func kick(identity: String) -> String:
	if phase != Phase.GATHERING:
		return STARTED_REFUSAL
	var seat: LobbySeat = seat_of(identity)
	if seat == null:
		return "that player is not seated"
	if seat.peer == authority:
		return "the host cannot be removed"
	seat.clear_occupant()
	if not kicked.has(identity):
		kicked.append(identity)
	return ""

## The host locks or unlocks the teams. Locking marks every seated person as
## having picked their member, so Start's Random draw moves nobody: the seats
## stop changing (REVIEW). Unlocking does not undo that. Only while gathering.
func set_locked(on: bool) -> String:
	if phase != Phase.GATHERING:
		return STARTED_REFUSAL
	locked = on
	if on:
		for seat: LobbySeat in seats:
			if seat.is_persons():
				seat.chosen = true
	return ""

func _arranging() -> String:
	if phase != Phase.GATHERING:
		return STARTED_REFUSAL
	if locked:
		return LOCKED_REFUSAL
	return ""

## At Start: every Random player of each family draws one of the places left
## for them (their own provisional seat, an empty one, or one a filler bot
## holds), from `rng` - the host's own generator, never the sim's. Picked
## members are never drawn. Places nobody draws keep their bot or stay empty
## for the bot fill that follows.
func resolve_random(rng: RandomNumberGenerator) -> void:
	if phase == Phase.GATHERING:
		_draw_random(rng)

## Before each rematch (PT6-1): Random players draw again, by the same rule as at
## Start, so "Play again" does not keep the member the first match drew. Without
## it a whole session played through rematches had ONE draw (the user always
## got the mom). Only players who are here draw; a seat a bot holds for an absent
## player, or a player whose connection hiccupped, stays where it is.
func redraw_random(rng: RandomNumberGenerator) -> void:
	if phase == Phase.IN_MATCH:
		_draw_random(rng)

func _draw_random(rng: RandomNumberGenerator) -> void:
	var teams: Array[StringName] = []
	for seat: LobbySeat in seats:
		if not teams.has(seat.team):
			teams.append(seat.team)
	for team_id: StringName in teams:
		var drawers: Array[LobbySeat] = []
		var places: Array[LobbySeat] = []
		for slot: int in offered_slots(team_id):
			var seat: LobbySeat = seat_at(team_id, slot)
			if seat.is_persons() and (seat.chosen or not seat.is_played()):
				continue
			# PT16-2: never onto a body the match was started without (a rematch).
			if bodiless.has(seat.actor_id):
				continue
			places.append(seat)
			if seat.is_persons():
				var copy: LobbySeat = LobbySeat.new()
				copy.copy_occupant_from(seat)
				drawers.append(copy)
				seat.clear_occupant()
		for drawer: LobbySeat in drawers:
			var at: int = rng.randi_range(0, places.size() - 1)
			places[at].copy_occupant_from(drawer)
			places.remove_at(at)

## Why Start may not go yet (PT16-2): `START_EMPTY_FAMILY` when bots are off and
## a family has nobody seated (a person, or a seat held for one), else &"". With
## bots on the fill brings every family up to full, so it never refuses.
func start_refusal() -> StringName:
	if bots_enabled:
		return &""
	var teams: Array[StringName] = []
	for seat: LobbySeat in seats:
		if not teams.has(seat.team):
			teams.append(seat.team)
	var seated: Array[int] = human_actor_ids()
	for team_id: StringName in teams:
		var anyone: bool = false
		for seat: LobbySeat in seats:
			if seat.team == team_id and seated.has(seat.actor_id):
				anyone = true
				break
		if not anyone:
			return START_EMPTY_FAMILY
	return &""

## The bodies a match starts with (PT16-2): every seat a person holds (or is held
## for) and every actor in `driven` (the bots), sorted; the rest are recorded in
## `bodiless`. Empty when every seat has someone, so a full match carries no list
## and plays exactly as before.
func body_roster(driven: Array[int]) -> Array[int]:
	var keep: Array[int] = human_actor_ids()
	for actor_id: int in driven:
		if not keep.has(actor_id):
			keep.append(actor_id)
	keep.sort()
	bodiless.clear()
	for seat: LobbySeat in seats:
		if not keep.has(seat.actor_id):
			bodiless.append(seat.actor_id)
	bodiless.sort()
	return [] as Array[int] if bodiless.is_empty() else keep

## The match has started: choices are fixed from here on.
func begin() -> void:
	if phase == Phase.GATHERING:
		phase = Phase.IN_MATCH

## The seat of member `slot` in `team_id`, or null at this team size.
func seat_at(team_id: StringName, slot: int) -> LobbySeat:
	for seat: LobbySeat in seats:
		if seat.team == team_id and seat.slot == slot:
			return seat
	return null

## The members a family has at this team size, as slots in order.
func offered_slots(team_id: StringName) -> Array[int]:
	var slots: Array[int] = []
	for seat: LobbySeat in seats:
		if seat.team == team_id:
			slots.append(seat.slot)
	slots.sort()
	return slots

# ---- leaving ----

## Notes that a peer has gone. NOT the same as them leaving.
##
## The seat goes quiet and the grace window starts. Nothing is taken away yet,
## because most disconnections are a few seconds of nothing and ejecting
## somebody for their router is the worst possible reading of it.
func note_absence(peer: int, tick: int) -> Array[LobbyEvent]:
	var events: Array[LobbyEvent] = []
	if peer == authority:
		# No migration yet, deliberately. Every guest holds an identical
		# confirmed world, so this is a decision not to continue rather than an
		# inability to - which is what keeps migration available later.
		phase = Phase.ENDED
		ended_reason = "the host left"
		events.append(LobbyEvent.ended(ended_reason))
		return events

	for seat: LobbySeat in seats:
		if seat.peer != peer or seat.occupancy != LobbySeat.Occupancy.HUMAN:
			continue
		seat.presence = LobbySeat.Presence.HICCUP
		seat.absent_since = tick
		events.append(LobbyEvent.about(LobbyEvent.Kind.SEAT_FREED, seat, "connection lost"))
	return events

## Runs the grace clocks. Called once per simulation tick, never on a wall clock.
func advance(tick: int) -> Array[LobbyEvent]:
	var events: Array[LobbyEvent] = []
	if phase == Phase.ENDED:
		return events
	for seat: LobbySeat in seats:
		if seat.presence != LobbySeat.Presence.HICCUP:
			continue
		if tick - seat.absent_since < grace_ticks:
			continue
		# Grace is up. A bot takes the seat, and remembers whose it is.
		seat.presence = LobbySeat.Presence.VACATED
		seat.occupancy = LobbySeat.Occupancy.BOT
		seat.held_for = seat.identity
		events.append(LobbyEvent.about(LobbyEvent.Kind.TAKEOVER_DUE, seat))
	return events

# ---- bots ----

## Records the outcome of a lobby fill. The fill itself is BotCrew's - it
## already knows how to keep the teams even and to decline rather than tilt
## them - and this only reports what it did.
func note_fill(filled: Array[int], declined: String) -> Array[LobbyEvent]:
	var events: Array[LobbyEvent] = []
	bots_declined = declined
	if not filled.is_empty():
		for actor_id: int in filled:
			var seat: LobbySeat = seat_for_actor(actor_id)
			if seat == null:
				continue
			seat.occupancy = LobbySeat.Occupancy.BOT
			seat.display_name = "Bot"
			events.append(LobbyEvent.about(LobbyEvent.Kind.BOTS_FILLED, seat))
	if declined != "":
		events.append(LobbyEvent.about(LobbyEvent.Kind.BOTS_DECLINED, null, declined))
	return events

## Seats a human should be counted as holding, for BotCrew.fill_lobby.
##
## A seat being held FOR someone counts as theirs. Otherwise a player who
## dropped out would be filled over as though they had never been there, and
## would find their seat gone when they came back.
func human_actor_ids() -> Array[int]:
	var ids: Array[int] = []
	for seat: LobbySeat in seats:
		if seat.occupancy == LobbySeat.Occupancy.HUMAN or seat.is_being_held():
			ids.append(seat.actor_id)
	return ids

# ---- queries ----

func seat_of(identity: String) -> LobbySeat:
	if identity == "":
		return null
	for seat: LobbySeat in seats:
		if seat.identity == identity:
			return seat
	return null

func seat_for_actor(actor_id: int) -> LobbySeat:
	for seat: LobbySeat in seats:
		if seat.actor_id == actor_id:
			return seat
	return null

func occupied_count() -> int:
	var total: int = 0
	for seat: LobbySeat in seats:
		if not seat.is_open():
			total += 1
	return total

func humans_present() -> int:
	var total: int = 0
	for seat: LobbySeat in seats:
		if seat.is_played():
			total += 1
	return total

## Are the sides level? Reported rather than enforced, so a caller can show it.
func is_balanced() -> bool:
	var per_team: Dictionary[StringName, int] = {}
	for seat: LobbySeat in seats:
		if not seat.is_open():
			per_team[seat.team] = per_team.get(seat.team, 0) + 1
	var seen: int = -1
	for team_id: StringName in per_team:
		if seen >= 0 and per_team[team_id] != seen:
			return false
		seen = per_team[team_id]
	return true
