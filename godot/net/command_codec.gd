class_name CommandCodec
extends RefCounted
## Puts commands on the wire and takes them off again. See ARCHITECTURE.md §1.
##
## The first piece of the network layer, and deliberately the piece that needs
## no transport decision: whether this ends up on ENet, Steam sockets or a
## loopback, a command stream has to survive the trip EXACTLY. The whole design
## rests on it - clients predict by running the same step() locally and the
## server's result reconciles because both ran identical logic on identical
## commands. A codec that rounds a direction vector by one bit breaks that, and
## breaks it as a slow desync rather than as an error.
##
## So the round trip is lossless by construction. Vector3 components are already
## 32-bit floats (§6), so writing them as 32-bit floats returns the same bits;
## tests/command_codec_test.gd asserts that on the bit pattern, not on an
## approximate compare, because approximate is exactly what a desync looks like
## before it becomes obvious.
##
## Knows sim/, never scenes (§1). It is below presentation and above nothing.

## Wire codes. The index IS the code, so entries may only ever be APPENDED -
## inserting one renumbers every command after it and a client on the old build
## silently reads a Drop as a Capture. Removing one is equally forbidden; retire
## a command by leaving its slot dead.
const KINDS: Array[StringName] = [
	MoveCommand.KIND_MOVE,
	CarryCommand.KIND_PICK_UP,
	CarryCommand.KIND_DROP,
	CaptureCommand.KIND_CAPTURE,
	CaptureCommand.KIND_RELEASE,
	MatchCommand.KIND_START_MATCH,
	MatchCommand.KIND_REMATCH,
	StanceCommand.KIND_STANCE,
	JumpCommand.KIND_JUMP,
	ThrowCommand.KIND_THROW,
	EmoteCommand.KIND_EMOTE,
]

## Ceiling on how many commands one batch may claim to hold.
##
## Nothing legitimate approaches it - a tick carries a handful - and without it
## a malformed length field asks for an allocation the size of the number it
## happened to contain. Everything arriving here is untrusted.
const MAX_BATCH: int = 1024

## One command as bytes, or an empty buffer if it is not a kind we can send.
static func encode(command: SimCommand) -> PackedByteArray:
	var code: int = KINDS.find(command.kind)
	if code < 0:
		push_error("command codec: no wire code for '%s'" % command.kind)
		return PackedByteArray()

	var buffer: StreamPeerBuffer = _buffer()
	buffer.put_u8(code)
	buffer.put_32(command.actor_id)
	buffer.put_32(command.issued_tick)

	match command.kind:
		MoveCommand.KIND_MOVE:
			var move: MoveCommand = command as MoveCommand
			# 32-bit, matching the storage. Widening to a double here would be
			# a lie about the precision the simulation actually carries.
			buffer.put_float(move.intent.x)
			buffer.put_float(move.intent.y)
			buffer.put_float(move.intent.z)
		CarryCommand.KIND_PICK_UP:
			buffer.put_32((command as CarryCommand).target_id)
		CaptureCommand.KIND_CAPTURE, CaptureCommand.KIND_RELEASE:
			buffer.put_32((command as CaptureCommand).target_id)
		StanceCommand.KIND_STANCE:
			buffer.put_u8(1 if (command as StanceCommand).wants_crouch else 0)
		ThrowCommand.KIND_THROW:
			var aim: ThrowCommand = command as ThrowCommand
			buffer.put_float(aim.direction.x)
			buffer.put_float(aim.direction.y)
			buffer.put_float(aim.direction.z)
		EmoteCommand.KIND_EMOTE:
			buffer.put_u8((command as EmoteCommand).emote & 0xFF)
		MatchCommand.KIND_START_MATCH, MatchCommand.KIND_REMATCH:
			# The match seed (PT14-1), 0 = no reseed.
			var started: MatchCommand = command as MatchCommand
			buffer.put_64(started.seed_value)
			# PT16-2: the roster, a count byte and an id each; nothing = everyone.
			if not started.roster.is_empty():
				var count: int = mini(started.roster.size(), MatchCommand.MAX_ROSTER)
				buffer.put_u8(count)
				for i: int in count:
					buffer.put_32(started.roster[i])
		_:
			pass # Drop and jump carry only the header
	return buffer.data_array

## One tick's worth of commands, length-prefixed.
static func encode_batch(commands: Array[SimCommand]) -> PackedByteArray:
	var buffer: StreamPeerBuffer = _buffer()
	buffer.put_32(commands.size())
	for command: SimCommand in commands:
		var encoded: PackedByteArray = encode(command)
		if encoded.is_empty():
			continue
		buffer.put_32(encoded.size())
		buffer.put_data(encoded)
	return buffer.data_array

## Ceiling on how many ticks one multi-tick packet may claim (PT14-2).
const MAX_TICKS: int = 16

## Several ticks' batches in one packet (PT14-2), each already encoded by
## `encode_batch`, keyed by tick: one count byte, then per tick its number and
## the length-prefixed batch, in ascending tick order. The packets go
## unreliable and each repeats the last few ticks, so one lost packet costs
## nothing: the next carries what it did.
static func encode_ticks(batches: Dictionary[int, PackedByteArray]) -> PackedByteArray:
	var ticks: Array[int] = []
	ticks.assign(batches.keys())
	ticks.sort()
	if ticks.size() > MAX_TICKS:
		ticks = ticks.slice(ticks.size() - MAX_TICKS)
	var buffer: StreamPeerBuffer = _buffer()
	buffer.put_u8(ticks.size())
	for tick: int in ticks:
		buffer.put_32(tick)
		buffer.put_32(batches[tick].size())
		buffer.put_data(batches[tick])
	return buffer.data_array

## Reads a multi-tick packet back: tick -> its commands (Array[SimCommand]).
## Like `decode_batch`, never trusts the bytes: a short or lying packet yields
## the ticks read before the fault and nothing invented.
static func decode_ticks(bytes: PackedByteArray) -> Dictionary[int, Array]:
	var found: Dictionary[int, Array] = {}
	var buffer: StreamPeerBuffer = _buffer()
	buffer.data_array = bytes
	if buffer.get_available_bytes() < 1:
		return found
	var claimed: int = buffer.get_u8()
	if claimed > MAX_TICKS:
		push_error("command codec: packet claims %d ticks - refused" % claimed)
		return found
	for i: int in claimed:
		if buffer.get_available_bytes() < 8:
			return found
		var tick: int = buffer.get_32()
		var length: int = buffer.get_32()
		if tick < 0 or length < 4 or length > buffer.get_available_bytes():
			push_error("command codec: tick %d claims %d bytes - refused" % [tick, length])
			return found
		found[tick] = decode_batch(buffer.get_data(length)[1])
	return found

## Reads a batch back. Returns what it could decode and reports the rest.
##
## Never trusts the buffer. A truncated or hostile packet yields fewer commands
## and an error, never a fabricated command and never a crash - the simulation
## downstream re-validates everything anyway, but a decoder that invents an
## actor id is handing it something to validate that nobody sent.
static func decode_batch(bytes: PackedByteArray) -> Array[SimCommand]:
	var commands: Array[SimCommand] = []
	var buffer: StreamPeerBuffer = _buffer()
	buffer.data_array = bytes
	if buffer.get_available_bytes() < 4:
		return commands

	var claimed: int = buffer.get_32()
	if claimed < 0 or claimed > MAX_BATCH:
		push_error("command codec: batch claims %d commands - refused" % claimed)
		return commands

	for i: int in claimed:
		if buffer.get_available_bytes() < 4:
			push_error("command codec: batch ended early, %d of %d read" % [i, claimed])
			return commands
		var length: int = buffer.get_32()
		if length <= 0 or length > buffer.get_available_bytes():
			push_error("command codec: command %d claims %d bytes - refused" % [i, length])
			return commands
		var command: SimCommand = decode(buffer.get_data(length)[1])
		if command != null:
			commands.append(command)
	return commands

## One command from bytes, or null if it cannot be read.
static func decode(bytes: PackedByteArray) -> SimCommand:
	if bytes.size() < 9: # kind + actor + tick
		return null
	var buffer: StreamPeerBuffer = _buffer()
	buffer.data_array = bytes

	var code: int = buffer.get_u8()
	if code < 0 or code >= KINDS.size():
		push_error("command codec: unknown wire code %d" % code)
		return null
	var kind: StringName = KINDS[code]
	var actor: int = buffer.get_32()
	var tick: int = buffer.get_32()

	match kind:
		MoveCommand.KIND_MOVE:
			if buffer.get_available_bytes() < 12:
				return null
			var intent: Vector3 = Vector3(
				buffer.get_float(), buffer.get_float(), buffer.get_float()
			)
			return MoveCommand.new(actor, intent, tick)
		CarryCommand.KIND_PICK_UP:
			if buffer.get_available_bytes() < 4:
				return null
			return CarryCommand.pick_up(actor, buffer.get_32(), tick)
		CarryCommand.KIND_DROP:
			return CarryCommand.drop(actor, tick)
		CaptureCommand.KIND_CAPTURE:
			if buffer.get_available_bytes() < 4:
				return null
			return CaptureCommand.capture(actor, buffer.get_32(), tick)
		CaptureCommand.KIND_RELEASE:
			if buffer.get_available_bytes() < 4:
				return null
			return CaptureCommand.release(actor, buffer.get_32(), tick)
		MatchCommand.KIND_START_MATCH, MatchCommand.KIND_REMATCH:
			if buffer.get_available_bytes() < 8:
				return null
			var seed_value: int = buffer.get_64()
			var bodies: Array[int] = []
			if buffer.get_available_bytes() >= 1:
				var count: int = buffer.get_u8()
				if count > MatchCommand.MAX_ROSTER or buffer.get_available_bytes() < count * 4:
					return null
				for i: int in count:
					bodies.append(buffer.get_32())
			return MatchCommand.new(kind, tick, seed_value, bodies)
		StanceCommand.KIND_STANCE:
			if buffer.get_available_bytes() < 1:
				return null
			return StanceCommand.new(actor, buffer.get_u8() != 0, tick)
		JumpCommand.KIND_JUMP:
			return JumpCommand.jump(actor, tick)
		EmoteCommand.KIND_EMOTE:
			if buffer.get_available_bytes() < 1:
				return null
			return EmoteCommand.make(actor, buffer.get_u8(), tick)
		ThrowCommand.KIND_THROW:
			if buffer.get_available_bytes() < 12:
				return null
			return ThrowCommand.throw(actor, Vector3(
				buffer.get_float(), buffer.get_float(), buffer.get_float()), tick)
	return null

## Byte order is fixed rather than left to the platform. Two machines that
## disagree about it decode every integer backwards, and the symptom is a desync
## rather than anything that says "endianness".
static func _buffer() -> StreamPeerBuffer:
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.big_endian = false
	return buffer
