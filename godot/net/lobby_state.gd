class_name LobbyState
extends RefCounted
## What the lobby tells everyone that is not the match: the family names the
## players typed (PT3-3) and who plays which family member (PT4-3). The body of
## a `MatchChannel.TAG_LOBBY` frame.
##
## Host to guest: the host's copy, which is the truth (sent on join, on
## reconnect and on every change), with `notice` set only on the copy sent back
## to a player whose request was refused. Guest to host: either the guest's own
## family's name as it typed it (`wanted` = NO_REQUEST; the host takes ONLY the
## entry for the sender's family), or a request to play a member (`wanted` = a
## slot or `Lobby.RANDOM`; the names are then ignored). No seats either way.
##
## Version 3 (PT5-1): every guest frame also carries the name the guest typed
## (`player`), which the host cleans, numbers if another player already shows it
## (`Lobby.rename`) and puts on the guest's seat; the host's copy leaves it empty.
## A guest that has only its name to say sends `wanted` = PLAYER_ONLY (on
## connecting), so the host neither changes a family name nor a member.
##
## Version 4 (PT6-5): the host's crouch rule (`GameModeDef.CrouchRule`) as one
## byte after `player`. Only the host's copy means anything; a guest writes it
## into its match's mode before play. A guest's own frames carry 0, ignored.
##
## Version 5 (PT6-9): the host's lineup title seed (`title_seed`, drawn by the
## host's own generator at Start and before every rematch) as four bytes,
## little-endian, after the crouch rule. Every machine picks the lineup titles
## from it, so all show the same. A guest's own frames carry 0, ignored.
##
## Version 6 (PT8-4): the family of a member request (`wanted_team`) as one byte
## after `wanted`: 0 = the sender's own family (every frame that is not a request
## to cross), 1 = team_a, 2 = team_b. The lobby's seat cards may take an empty or
## bot-held member of the other family (`Lobby.choose`).
##
## Version 7 (PT11-7): the host's "Lock teams" switch (`locked`) as one byte
## (0 or 1) after the title seed. Only the host's copy means anything; a guest's
## panel shows the teams locked and greys its cards. A guest's own frames carry 0.
##
## Version 8 (PT14-1): the host's match seed (`match_seed`, drawn at Start and
## before every rematch) as four bytes, little-endian, after locked. The start
## and rematch commands carry the seed that counts; this copy is for display (the
## debug HUD) and replays (`--seed=`). A guest's own frames carry 0.
##
## Layout, version 8: one version byte; for team_a and team_b in that order one
## length byte and that many bytes of UTF-8; `wanted` as one byte (255 = no
## request, 254 = Random, 253 = only the player's name, else the slot);
## `wanted_team` as one byte (0, or 1 + the index in TEAMS); `notice`
## as a length byte and UTF-8; `player` as a length byte and UTF-8; the crouch
## rule as one byte (0 or 1); the title seed as four bytes; locked as one byte
## (0 or 1); the match seed as four bytes; a seat count
## byte, then per seat: team index (0 = team_a, 1 = team_b), slot,
## occupant (`Occupant`), chosen (0 or 1), and the player's name as a length
## byte and UTF-8. Everything off the wire is untrusted: a body that is short,
## long, of another version, out of range or not UTF-8 decodes to null and is
## ignored, and every text that does decode is cleaned before anyone sees it.

## Version 9 (PT14-2): the same layout as 8. Bumped because the match messages
## changed underneath it (the tick stream and guest input are now multi-tick
## and unreliable, MatchChannel.TAG_TICKS / TAG_INPUTS), so a version-8 build
## is refused in the lobby instead of joining and never seeing a tick.
##
## Version 10 (PT14-8): the host's bot difficulty (`bot_difficulty`, an index in
## MatchLevel's easy / medium / hard) as one byte after the match seed, clamped
## on read (a larger number reads as the hardest). Shown on a guest's lobby; the
## bots run on the host only. A guest's own frames carry the default, ignored.
##
## Version 11 (PA-3): each seat's "picked" byte is now flags: 1 chosen, 2 away
## (a player whose connection dropped, inside the grace), 4 held (a bot keeping the
## seat for a player who dropped). A held seat reads as a BOT with no name, where
## version 10 showed it as its player. Every machine turns the changes into the
## "dropped" / "back" lines (`seat_news`).
##
## Version 12 (PT15-2): the host's Kid Swap (`kid_swap`, 0 or 1) as one byte
## after the bot difficulty. It changes which member each seat is, so every
## machine names and draws the host's choice (TeamTell.match_kid_swap). A
## guest's own frames carry its saved setting, ignored.
##
## Version 13 (PT15-5): each seat carries its player's ping (`ping_ms`) as two
## bytes, little-endian, after the flags: the host's round trip to that seat's
## peer, 0xFFFF = unknown (bots, empty seats, the host's own seat). Display only.
##
## Layout, version 13: as version 8 above up to the match seed; then the bot
## difficulty (one byte) and Kid Swap (one byte); then the seat count and the
## seats: team index, slot, occupant, the flags of version 11, the ping (two
## bytes), and the player's name as a length byte and UTF-8.
##
## Version 14 (PT16-2): one byte after Kid Swap, `start_blocked` (0 or 1): the
## host's Start is refused because a family has nobody (bots off). A guest's lobby
## shows why the match has not started. A guest's own frames carry 0.
##
## Version 15 (PT26-1): the host's map (`map_index`, an index in MatchLevel.MAPS) as
## one byte straight after the bot difficulty, before Kid Swap. A byte outside the
## list reads as the first map, House. Shown on a guest's lobby; what makes a guest
## load the map is the seat message (MatchChannel.TAG_SEAT). A guest's own frames
## carry House, ignored.
const VERSION: int = 15
## How many maps the wire knows (MatchLevel.MAPS; lobby_test keeps the two equal).
const MAP_COUNT: int = 2
## What a frame says when nobody chose, and what an unknown map reads as (House).
const DEFAULT_MAP: int = 0
## A seat's ping on the wire when nobody measured one.
const _WIRE_NO_PING: int = 0xFFFF
## The largest ping a seat can say (anything slower reads as this).
const MAX_PING_MS: int = 0xFFFE
## Seat flags on the wire (the byte after the occupant).
const _SEAT_CHOSEN: int = 1
const _SEAT_AWAY: int = 2
const _SEAT_HELD: int = 4
## The largest bot difficulty on the wire (Hard).
const MAX_BOT_DIFFICULTY: int = 2
## What a frame says when nobody chose (Medium).
const DEFAULT_BOT_DIFFICULTY: int = 1
## The largest crouch rule on the wire (GameModeDef.CrouchRule.LOW_CATCH).
const MAX_CROUCH_RULE: int = 1
const TEAMS: Array[StringName] = [&"team_a", &"team_b"]
## Longest typed name, in characters.
const MAX_TYPED: int = 16
## Longest typed PLAYER name (PT5-1). The wire allows MAX_PLAYER, which leaves
## room for the " 2" the host adds to a second player of the same name.
const MAX_TYPED_PLAYER: int = 16
## What a player who typed no name is called.
const DEFAULT_PLAYER: String = "Player"
## A cleaned name is at most 16 characters, each at most 4 bytes of UTF-8.
const MAX_NAME_BYTES: int = 64
## A player's shown name ("Player 3", a Steam name) and a refusal notice.
const MAX_PLAYER: int = 24
const MAX_NOTICE: int = 60
## Bytes, as above: 4 bytes a character at most.
const MAX_PLAYER_BYTES: int = MAX_PLAYER * 4
const MAX_NOTICE_BYTES: int = MAX_NOTICE * 4
## 4v4 is the largest match.
const MAX_SEATS: int = 8
const MAX_SLOT: int = 7

## `wanted` when the frame asks for nothing (a name update, or the host's copy).
const NO_REQUEST: int = -2
## `wanted` when a guest says only its player name (PT5-1).
const PLAYER_ONLY: int = -3
const _WIRE_NO_REQUEST: int = 255
const _WIRE_RANDOM: int = 254
const _WIRE_PLAYER_ONLY: int = 253

enum Occupant { EMPTY, HUMAN, BOT }

## One family member's place as the lobby shows it.
class Seat:
	extends RefCounted
	var team: StringName = &""
	var slot: int = 0
	var occupant: Occupant = Occupant.EMPTY
	## The occupant picked this member (false = they are on Random).
	var chosen: bool = false
	## Who plays it: a player's shown name; "" for a bot or nobody.
	var name: String = ""
	## PA-3: a HUMAN seat whose player dropped and may still come back (grace).
	var away: bool = false
	## PA-3: a BOT seat kept for a player who dropped past the grace.
	var held: bool = false
	## PT15-5: the host's round trip to this seat's player in ms; -1 = unknown.
	var ping_ms: int = -1

	static func make(seat_team: StringName, seat_slot: int, who: Occupant,
			picked: bool, shown: String, gone: bool = false, kept: bool = false) -> Seat:
		var seat: Seat = Seat.new()
		seat.team = seat_team
		seat.slot = seat_slot
		seat.occupant = who
		seat.chosen = picked
		seat.name = shown
		seat.away = gone and who == Occupant.HUMAN
		seat.held = kept and who == Occupant.BOT
		return seat

var names: Dictionary[StringName, String] = {}
var wanted: int = NO_REQUEST
## The family `wanted` is a member of (PT8-4); &"" = the sender's own.
var wanted_team: StringName = &""
var notice: String = ""
## The sender's typed player name (guest to host); "" on the host's copy.
var player: String = ""
## The host's crouch rule (PT6-5), as `GameModeDef.CrouchRule`'s value.
var crouch_rule: int = 0
## The host's lineup title seed (PT6-9), 0 to 2^32 - 1; 0 on a guest's frames.
var title_seed: int = 0
## The host locked the teams (PT11-7); false on a guest's frames.
var locked: bool = false
## The host's match seed (PT14-1), 0 to 2^32 - 1; 0 on a guest's frames.
var match_seed: int = 0
## The host's bot difficulty (PT14-8), 0 easy to MAX_BOT_DIFFICULTY hard.
var bot_difficulty: int = DEFAULT_BOT_DIFFICULTY
## The host's map (PT26-1), 0 (House) to MAP_COUNT - 1.
var map_index: int = DEFAULT_MAP
## The host's Kid Swap (PT15-2); only the host's copy means anything.
var kid_swap: bool = false
## PT16-2: the host's Start is refused (a family has nobody, bots off).
var start_blocked: bool = false
var seats: Array[Seat] = []

static func of_names(typed: Dictionary[StringName, String], typed_player: String = "") -> LobbyState:
	var state: LobbyState = LobbyState.new()
	state.names = typed.duplicate()
	state.player = typed_player
	return state

## A guest asking to play member `slot` (or `Lobby.RANDOM`) of its own family,
## or of `team` (PT8-4).
static func request(slot: int, typed_player: String = "", team: StringName = &"") -> LobbyState:
	var state: LobbyState = LobbyState.new()
	state.wanted = slot
	state.player = typed_player
	state.wanted_team = team if TEAMS.has(team) else &""
	return state

## A guest saying only what it is called (PT5-1), sent once it has a seat.
static func introduce(typed_player: String) -> LobbyState:
	return request(PLAYER_ONLY, typed_player)

## The lobby as everyone sees it: the names and every seat, from the host's copy.
static func of_lobby(lobby: Lobby, typed: Dictionary[StringName, String],
		rule: int = 0, seed: int = 0, played_seed: int = 0) -> LobbyState:
	var state: LobbyState = of_names(typed)
	state.crouch_rule = rule
	state.title_seed = seed & 0xFFFFFFFF
	state.match_seed = played_seed & 0xFFFFFFFF
	if lobby == null:
		return state
	state.locked = lobby.locked
	for seat: LobbySeat in lobby.seats:
		var who: Occupant = Occupant.EMPTY
		# PA-3: a bot holding a dropped player's seat reads as the bot it is.
		if seat.occupancy == LobbySeat.Occupancy.HUMAN:
			who = Occupant.HUMAN
		elif seat.occupancy == LobbySeat.Occupancy.BOT:
			who = Occupant.BOT
		state.seats.append(Seat.make(seat.team, seat.slot, who, seat.chosen and who == Occupant.HUMAN,
			seat.display_name if who == Occupant.HUMAN else "",
			seat.presence == LobbySeat.Presence.HICCUP, seat.is_being_held()))
	return state

## PA-3: what happened to the players between two lobby states (the host's copy
## before and after), as [kind, name] pairs in seat order: &"dropped" (connection
## lost, inside the grace), &"bot_took" (the grace ran out, a bot plays it now),
## &"back" (the same player again, from away or from a held seat). `before` null =
## nothing to compare with (the first state heard): no news.
static func seat_news(before: LobbyState, after: LobbyState) -> Array[Array]:
	var news: Array[Array] = []
	if before == null or after == null:
		return news
	for now: Seat in after.seats:
		var was: Seat = before.seat_at(now.team, now.slot)
		if was == null:
			continue
		var was_playing: bool = was.occupant == Occupant.HUMAN and not was.away
		var was_waited_for: bool = (was.occupant == Occupant.HUMAN and was.away) or was.held
		if now.occupant == Occupant.HUMAN and now.away and was_playing:
			news.append([&"dropped", now.name])
		elif now.held and was.occupant == Occupant.HUMAN and was.away:
			news.append([&"bot_took", was.name])
		elif now.occupant == Occupant.HUMAN and not now.away and was_waited_for:
			news.append([&"back", now.name])
	return news

## The seat of member `slot` in `team_id`, or null.
func seat_at(team_id: StringName, slot: int) -> Seat:
	for seat: Seat in seats:
		if seat.team == team_id and seat.slot == slot:
			return seat
	return null

func encode() -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray([VERSION])
	for team_id: StringName in TEAMS:
		_put_text(body, clean_name(names.get(team_id, "")))
	if wanted == NO_REQUEST:
		body.append(_WIRE_NO_REQUEST)
	elif wanted == Lobby.RANDOM:
		body.append(_WIRE_RANDOM)
	elif wanted == PLAYER_ONLY:
		body.append(_WIRE_PLAYER_ONLY)
	else:
		body.append(clampi(wanted, 0, MAX_SLOT))
	body.append(TEAMS.find(wanted_team) + 1)
	_put_text(body, clean_text(notice, MAX_NOTICE))
	_put_text(body, clean_player(player))
	body.append(clampi(crouch_rule, 0, MAX_CROUCH_RULE))
	for shift: int in [0, 8, 16, 24]:
		body.append((title_seed >> shift) & 0xFF)
	body.append(1 if locked else 0)
	for shift: int in [0, 8, 16, 24]:
		body.append((match_seed >> shift) & 0xFF)
	body.append(clampi(bot_difficulty, 0, MAX_BOT_DIFFICULTY))
	body.append(_known_map(map_index))
	body.append(1 if kid_swap else 0)
	body.append(1 if start_blocked else 0)
	var count: int = mini(seats.size(), MAX_SEATS)
	body.append(count)
	for i: int in count:
		var seat: Seat = seats[i]
		body.append(maxi(0, TEAMS.find(seat.team)))
		body.append(clampi(seat.slot, 0, MAX_SLOT))
		body.append(int(seat.occupant))
		body.append((_SEAT_CHOSEN if seat.chosen else 0) | (_SEAT_AWAY if seat.away else 0)
			| (_SEAT_HELD if seat.held else 0))
		var ping: int = _WIRE_NO_PING if seat.ping_ms < 0 else mini(seat.ping_ms, MAX_PING_MS)
		body.append(ping & 0xFF)
		body.append((ping >> 8) & 0xFF)
		_put_text(body, clean_text(seat.name, MAX_PLAYER))
	return body

## PA-3: a lobby frame that says it is another VERSION (another build of the game).
static func other_version(body: PackedByteArray) -> bool:
	return body.size() >= 1 and body[0] != VERSION

## The state in `body`, cleaned, or null when it is not a valid one of this VERSION.
static func decode(body: PackedByteArray) -> LobbyState:
	if body.size() < 1 or body[0] != VERSION:
		return null
	var state: LobbyState = LobbyState.new()
	var at: Array[int] = [1]
	for team_id: StringName in TEAMS:
		var text: Variant = _take_text(body, at, MAX_NAME_BYTES)
		if text == null:
			return null
		state.names[team_id] = clean_name(String(text))
	if at[0] >= body.size():
		return null
	var raw_wanted: int = body[at[0]]
	at[0] += 1
	if raw_wanted == _WIRE_NO_REQUEST:
		state.wanted = NO_REQUEST
	elif raw_wanted == _WIRE_RANDOM:
		state.wanted = Lobby.RANDOM
	elif raw_wanted == _WIRE_PLAYER_ONLY:
		state.wanted = PLAYER_ONLY
	elif raw_wanted <= MAX_SLOT:
		state.wanted = raw_wanted
	else:
		return null
	if at[0] >= body.size() or body[at[0]] > TEAMS.size():
		return null
	state.wanted_team = TEAMS[body[at[0]] - 1] if body[at[0]] > 0 else &""
	at[0] += 1
	var said: Variant = _take_text(body, at, MAX_NOTICE_BYTES)
	if said == null:
		return null
	state.notice = clean_text(String(said), MAX_NOTICE)
	var typed_player: Variant = _take_text(body, at, MAX_PLAYER_BYTES)
	if typed_player == null:
		return null
	state.player = clean_player(String(typed_player))
	if at[0] >= body.size() or body[at[0]] > MAX_CROUCH_RULE:
		return null
	state.crouch_rule = body[at[0]]
	at[0] += 1
	if at[0] + 4 > body.size():
		return null
	state.title_seed = body[at[0]] | (body[at[0] + 1] << 8) | (body[at[0] + 2] << 16) \
		| (body[at[0] + 3] << 24)
	at[0] += 4
	if at[0] >= body.size() or body[at[0]] > 1:
		return null
	state.locked = body[at[0]] == 1
	at[0] += 1
	if at[0] + 4 > body.size():
		return null
	state.match_seed = body[at[0]] | (body[at[0] + 1] << 8) | (body[at[0] + 2] << 16) \
		| (body[at[0] + 3] << 24)
	at[0] += 4
	if at[0] >= body.size():
		return null
	state.bot_difficulty = mini(body[at[0]], MAX_BOT_DIFFICULTY)
	at[0] += 1
	if at[0] >= body.size():
		return null
	state.map_index = _known_map(body[at[0]])
	at[0] += 1
	if at[0] >= body.size() or body[at[0]] > 1:
		return null
	state.kid_swap = body[at[0]] == 1
	at[0] += 1
	if at[0] >= body.size() or body[at[0]] > 1:
		return null
	state.start_blocked = body[at[0]] == 1
	at[0] += 1
	if at[0] >= body.size():
		return null
	var count: int = body[at[0]]
	at[0] += 1
	if count > MAX_SEATS:
		return null
	for i: int in count:
		if at[0] + 6 > body.size():
			return null
		var team_index: int = body[at[0]]
		var slot: int = body[at[0] + 1]
		var who: int = body[at[0] + 2]
		var picked: int = body[at[0] + 3]
		var ping: int = body[at[0] + 4] | (body[at[0] + 5] << 8)
		at[0] += 6
		if team_index >= TEAMS.size() or slot > MAX_SLOT or who > Occupant.BOT \
				or picked > (_SEAT_CHOSEN | _SEAT_AWAY | _SEAT_HELD):
			return null
		var shown: Variant = _take_text(body, at, MAX_PLAYER_BYTES)
		if shown == null:
			return null
		var seat: Seat = Seat.make(TEAMS[team_index], slot, who as Occupant, (picked & _SEAT_CHOSEN) != 0,
			clean_text(String(shown), MAX_PLAYER), (picked & _SEAT_AWAY) != 0, (picked & _SEAT_HELD) != 0)
		# A ping means something only on a player's seat.
		seat.ping_ms = ping if ping != _WIRE_NO_PING and who == Occupant.HUMAN else -1
		state.seats.append(seat)
	if at[0] != body.size():
		return null
	return state

static func _known_map(index: int) -> int:
	return index if index >= 0 and index < MAP_COUNT else DEFAULT_MAP

static func _put_text(body: PackedByteArray, text: String) -> void:
	var bytes: PackedByteArray = text.to_utf8_buffer()
	body.append(bytes.size())
	body.append_array(bytes)

## A length byte and that much UTF-8 at `at[0]`, advancing it; null when short,
## too long or not UTF-8.
static func _take_text(body: PackedByteArray, at: Array[int], limit: int) -> Variant:
	if at[0] >= body.size():
		return null
	var length: int = body[at[0]]
	at[0] += 1
	if length > limit or at[0] + length > body.size():
		return null
	var raw: PackedByteArray = body.slice(at[0], at[0] + length)
	at[0] += length
	var text: String = raw.get_string_from_utf8()
	# Bytes that are not UTF-8 come back as an empty or shorter string;
	# re-encoding tells the two apart.
	if text.to_utf8_buffer() != raw:
		return null
	return text

## The one rule for a typed family name (`FamilyNames.clean` is this), applied
## where text is typed AND where it arrives off the wire: letters (any alphabet
## with upper and lower case, accents kept), spaces, hyphens and apostrophes;
## anything else is removed, runs of spaces become one, the ends are trimmed,
## and it is cut to MAX_TYPED characters (trimmed again after the cut).
## Lives here, not in game/, because the network layer must not reach upward.
static func clean_name(text: String) -> String:
	var kept: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if c == " " or c == "-" or c == "'" or _is_letter(c):
			if c == " " and (kept == "" or kept.ends_with(" ")):
				continue
			kept += c
	return kept.strip_edges().left(MAX_TYPED).strip_edges()

## The one rule for a typed PLAYER name (PT5-1), applied where it is typed, where
## it is loaded from the settings file AND where it arrives off the wire: the
## family-name rule plus the digits 0-9 ("Sam2"). "" stays "" (callers that show
## a name use DEFAULT_PLAYER for it), so a test can tell the two apart.
static func clean_player(text: String) -> String:
	var kept: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if c == " " or c == "-" or c == "'" or (c >= "0" and c <= "9") or _is_letter(c):
			if c == " " and (kept == "" or kept.ends_with(" ")):
				continue
			kept += c
	return kept.strip_edges().left(MAX_TYPED_PLAYER).strip_edges()

## A player's name or a notice: anything printable (digits too: "Player 3"),
## control characters removed, ends trimmed, cut to `limit` characters.
static func clean_text(text: String, limit: int) -> String:
	var kept: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			kept += c
	return kept.strip_edges().left(limit).strip_edges()

## A letter is a character whose upper and lower case forms differ. Uncased
## scripts (CJK), emoji, digits and symbols are not letters here: the display
## font has no glyphs for most of them anyway.
static func _is_letter(c: String) -> bool:
	return c.to_upper() != c.to_lower()
