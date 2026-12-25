class_name MatchChannel
extends RefCounted
## What host and guest actually say to each other.
##
## The transport moves bytes and has no opinion about them; this is the one
## layer that decides what a message MEANS. Four kinds, and a tag byte in front
## so a snapshot can never be read as a command batch - the two are both "a
## PackedByteArray off the wire" and telling them apart by length or by trying
## each in turn is how a client ends up restoring a world from somebody's input.
##
## Framing lives here rather than in the game layer because it is protocol: two
## builds must agree on it, and a rule about what a byte means belongs next to
## the codec and the snapshot rather than next to the camera.

## Host to guest: everything applied on one tick. Retired by PT14-2 (TAG_TICKS);
## the number stays dead so an old build's packet is never read as a new one.
const TAG_COMMANDS: int = 1
## Host to guest: a full world. Sent on join, periodically, and on repair.
const TAG_SNAPSHOT: int = 2
## Guest to host: one player's input, already stamped with the tick it belongs on.
## Retired by PT14-2 (TAG_INPUTS); the number stays dead.
const TAG_INPUT: int = 3

## Host to guest (PT14-2): the batches of the last few ticks
## (`CommandCodec.encode_ticks`), sent UNRELIABLE every tick. Each tick rides in
## MatchLink.REDUNDANCY packets in a row, so a lost packet is covered by the
## next one instead of holding up every tick behind it (a reliable stream waits
## a round trip for the resend). The guest drops repeats and steps in tick order;
## a tick that never arrives is covered by the next keyframe (TAG_SNAPSHOT, still
## reliable).
const TAG_TICKS: int = 8
## Guest to host (PT14-2): this guest's stamped input of its last few ticks,
## grouped by stamp (`CommandCodec.encode_ticks`, keyed by the stamp), sent
## UNRELIABLE every tick while there is any. The host drops stamps it has seen.
const TAG_INPUTS: int = 9
## Both carry a small header in front of the ticks (PT14-2, the guest's clock):
##   TAG_INPUTS: the stamp the guest would give input now (s32), then the groups.
##   TAG_TICKS:  the newest such stamp the host heard from THIS guest (s32, -1 =
##               none yet) and how many ticks before the host's tick it arrived
##               (s8: 2 = two ticks early, -1 = one tick late), then the ticks.
## So the guest knows whether its input lands in time and can run its prediction
## clock just far enough ahead (MatchLink, SLACK_TARGET).
## Only these two travel unreliable. Everything else - hello, seat, lobby, kick,
## keyframes - stays reliable, on the transport's reliable channel.
## Guest to host: who I am, across connections.
##
## Sent once the session is usable, and BEFORE a seat is assigned - the host
## cannot know whether an arriving connection is a new player or somebody
## returning until it has been told, and a peer id cannot tell it (a reconnect
## has a new one). See PlayerIdentity.
const TAG_HELLO: int = 5

## Host to guest: which actor you are driving, and how many bodies a side.
##
## Sent once, after the first snapshot. A guest cannot work this out for itself
## - the roster is identical on both sides and nothing in it says "you" - and
## guessing by team or by slot would hand two guests the same body.
##
## The team size rides along because the guest built its world before it knew
## it, and the rules for a size live in that size's mode file: a guest at the
## wrong size has to rejoin at the right one. 0 = not said (an older host).
##
## So does the map (PT26-1), for the same reason: the guest built its worlds from
## a level file before it knew the host's. Sent as the map's index + 1, so 0 or a
## frame without it means "not said", which reads as the first map, House.
const TAG_SEAT: int = 4

## Both ways: the lobby state (`LobbyState`: the typed family names, PT3-3, and
## who plays which member, PT4-3). Host to guest it is the truth, sent on join,
## reconnect and every change. Guest to host it is that guest's own family name
## or a request for a member, which the host checks against the sender's seat.
## Never part of the sim, the snapshot or the input.
##
## A re-seat (a player moved to another member before the start) is a fresh
## TAG_SEAT with the new actor; a guest adopts it like the first one.
const TAG_LOBBY: int = 6

## Host to one guest: its input timing, then `ticks` (CommandCodec.encode_ticks).
static func frame_ticks(stamp_heard: int, slack: int, ticks: PackedByteArray) -> PackedByteArray:
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_32(stamp_heard)
	buffer.put_8(clampi(slack, -128, 127))
	buffer.put_data(ticks)
	return frame(TAG_TICKS, buffer.data_array)

## Guest to host: the stamp it would give input now, then `groups`.
static func frame_inputs(now_stamp: int, groups: PackedByteArray) -> PackedByteArray:
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_32(now_stamp)
	buffer.put_data(groups)
	return frame(TAG_INPUTS, buffer.data_array)

## A TAG_TICKS body's timing header: (stamp heard, slack); (-1, 0) when short.
static func timing_of(body: PackedByteArray) -> Vector2i:
	if body.size() < 5:
		return Vector2i(-1, 0)
	return Vector2i(body.decode_s32(0), body.decode_s8(4))

## A TAG_TICKS body without its header.
static func ticks_of(body: PackedByteArray) -> PackedByteArray:
	return body.slice(5) if body.size() >= 5 else PackedByteArray()

## A TAG_INPUTS body's stamp, -1 when short.
static func stamp_of(body: PackedByteArray) -> int:
	return body.decode_s32(0) if body.size() >= 4 else -1

## A TAG_INPUTS body without its stamp.
static func groups_of(body: PackedByteArray) -> PackedByteArray:
	return body.slice(4) if body.size() >= 4 else PackedByteArray()

static func frame(tag: int, payload: PackedByteArray) -> PackedByteArray:
	var framed: PackedByteArray = PackedByteArray([tag])
	framed.append_array(payload)
	return framed

## The tag, or 0 for anything too short to have one.
static func tag_of(bytes: PackedByteArray) -> int:
	return bytes[0] if bytes.size() >= 1 else 0

static func body_of(bytes: PackedByteArray) -> PackedByteArray:
	return bytes.slice(1) if bytes.size() >= 1 else PackedByteArray()

## A seat assignment is one integer, but it still gets a length check on the way
## back in - everything off the wire is untrusted, including our own protocol.
static func frame_seat(actor_id: int, team_size: int = 0, map_index: int = -1) -> PackedByteArray:
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_32(actor_id)
	buffer.put_32(team_size)
	buffer.put_32(map_index + 1)
	return frame(TAG_SEAT, buffer.data_array)

## The host's map as an index (PT26-1), 0 (House) when the frame does not say. May
## be a map this build does not have: the caller checks.
static func map_of(body: PackedByteArray) -> int:
	return maxi(0, body.decode_s32(8) - 1) if body.size() >= 12 else 0

## The host's bodies a side, or 0 when the frame does not say.
static func team_size_of(body: PackedByteArray) -> int:
	if body.size() < 8:
		return 0
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = body
	buffer.get_32()
	return buffer.get_32()

static func seat_of(body: PackedByteArray) -> int:
	if body.size() < 4:
		return SimEntity.NO_ENTITY
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = body
	return buffer.get_32()

## Host to guest (PT11-7): the host removed you from the lobby. Empty body. The
## guest closes its own session; a kicked identity that says HELLO again is told
## again.
const TAG_KICK: int = 7

## Host to guest (PA-3): you were not seated because your game is another version.
## Body: the host's version as UTF-8. The guest closes its own session and says so.
const TAG_REFUSE: int = 10

## PA-3: the wire protocol's number, sent in every HELLO next to the game version.
## Bump it when the bytes change in a way the version string alone would not say
## (it always changes with the version too: both must match exactly).
const PROTOCOL: int = 1
## The longest version string a HELLO or a refusal carries.
const MAX_VERSION_BYTES: int = 32

## A player's identity and (PT11-7) the name they typed, so the host can show it
## on their seat the moment they are seated. Layout: one length byte, the token
## as UTF-8, the name as UTF-8 (may be empty), then (PA-3) a 0 byte, PROTOCOL,
## and the game version as UTF-8. A name never holds a 0 byte, so a HELLO from an
## older build (no trailer) reads as having no version, which never matches.
## Length-checked on the way back in like everything else off the wire.
static func frame_hello(token: String, player: String = "", version: String = game_version(),
		protocol: int = PROTOCOL) -> PackedByteArray:
	var raw: PackedByteArray = token.to_utf8_buffer()
	var body: PackedByteArray = PackedByteArray([raw.size()])
	body.append_array(raw)
	body.append_array(LobbyState.clean_player(player).to_utf8_buffer())
	body.append(0)
	body.append(protocol & 0xFF)
	body.append_array(version.to_utf8_buffer().slice(0, MAX_VERSION_BYTES))
	return frame(TAG_HELLO, body)

## This build's version (project.godot `application/config/version`).
static func game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

## The game version in a TAG_HELLO body, "" when it has none (an older build).
static func version_of(body: PackedByteArray) -> String:
	var trailer: int = _trailer_at(body)
	if trailer < 0 or trailer + 2 > body.size():
		return ""
	return body.slice(trailer + 2).get_string_from_utf8()

## The protocol number in a TAG_HELLO body, 0 when it has none.
static func protocol_of(body: PackedByteArray) -> int:
	var trailer: int = _trailer_at(body)
	return body[trailer + 1] if trailer >= 0 and trailer + 1 < body.size() else 0

## Does a HELLO come from a build that can play with this one? The same protocol
## and exactly the same version; a HELLO without them never does.
static func hello_matches(body: PackedByteArray, version: String = game_version()) -> bool:
	return protocol_of(body) == PROTOCOL and version != "" and version_of(body) == version

static func frame_refuse(version: String = game_version()) -> PackedByteArray:
	return frame(TAG_REFUSE, version.to_utf8_buffer().slice(0, MAX_VERSION_BYTES))

## The host's version in a TAG_REFUSE body.
static func refused_version_of(body: PackedByteArray) -> String:
	return body.slice(0, MAX_VERSION_BYTES).get_string_from_utf8()

## Where the 0 byte after the name is, or -1 (no trailer, or not a HELLO).
static func _trailer_at(body: PackedByteArray) -> int:
	if body.is_empty() or body[0] == 0 or 1 + body[0] > body.size():
		return -1
	var at: int = body.find(0, 1 + body[0])
	return at

static func frame_kick() -> PackedByteArray:
	return frame(TAG_KICK, PackedByteArray())

static func frame_lobby(state: LobbyState) -> PackedByteArray:
	return frame(TAG_LOBBY, state.encode())

## The lobby state in a TAG_LOBBY body, cleaned; null when it is not a valid one.
static func lobby_state_of(body: PackedByteArray) -> LobbyState:
	return LobbyState.decode(body)

## The identity in a TAG_HELLO body, or "" when it is not a valid one.
static func token_of(body: PackedByteArray) -> String:
	if not _hello_fits(body):
		return ""
	return body.slice(1, 1 + body[0]).get_string_from_utf8()

## The typed player name in a TAG_HELLO body, cleaned; "" when none or invalid.
static func player_of(body: PackedByteArray) -> String:
	if not _hello_fits(body):
		return ""
	var trailer: int = _trailer_at(body)
	var name_end: int = trailer if trailer >= 0 else body.size()
	return LobbyState.clean_player(body.slice(1 + body[0], name_end).get_string_from_utf8())

static func _hello_fits(body: PackedByteArray) -> bool:
	if body.is_empty() or body[0] == 0 or body[0] > PlayerIdentity.MAX_LENGTH:
		return false
	if 1 + body[0] > body.size():
		return false
	# The name and (PA-3) the version trailer each within their own limit.
	var trailer: int = _trailer_at(body)
	var name_end: int = trailer if trailer >= 0 else body.size()
	if name_end - (1 + body[0]) > LobbyState.MAX_PLAYER_BYTES:
		return false
	return trailer < 0 or body.size() - trailer <= 2 + MAX_VERSION_BYTES
