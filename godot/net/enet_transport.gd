class_name ENetTransport
extends SessionTransport
## Sessions over ENet. The backend we can run today.
##
## Uses raw ENetConnection rather than ENetMultiplayerPeer, because the latter
## exists to drive Godot's high-level RPC - node paths, scene tree, replicated
## properties - and this layer must know none of that (§1). What is wanted here
## is a socket that carries bytes.
##
## Everything ENet makes easy that Steam will not, this backend hides:
##
##   - ENet connects to an address. That is what it reads the opaque token as,
##     and it is the only code in the project entitled to.
##   - ENet has no identity, so ids are MINTED here and told to the client in a
##     control packet. Steam has SteamIDs and will not need the handshake. The
##     model above stays the same either way, which is the point.
##   - ENet connects promptly on a LAN. The contract still says asynchronous,
##     and this backend still reports READY through poll() rather than from
##     join_session, so nothing above can come to depend on it being quick.
##
## Direct addressing is NOT the shipping plan. Players behind home routers
## cannot accept connections, so this is for development, LAN and a relay-less
## fallback - never the assumption anything above is written against.

const _BACKEND: StringName = &"enet"
const CHANNELS: int = 2
const MAX_PEERS: int = 8
## Control traffic is prefixed so a payload can never be mistaken for a
## handshake. Everything off the wire is untrusted, including our own protocol.
const _TAG_PAYLOAD: int = 0
const _TAG_WELCOME: int = 1

var _host: ENetConnection = null
var _local: int = 0
var _state: State = State.IDLE
var _failure: String = ""
var _inbox: Array[NetEvent] = []
## Applied on the next poll(), so hosting reports readiness the same way joining
## does. Binding a socket really is immediate; a Steam lobby is not, and callers
## must not be able to tell which backend they are on.
var _becomes_ready: bool = false
## peer id -> the ENet peer object. Ids are ours; ENet knows nothing of them.
var _peers: Dictionary[int, ENetPacketPeer] = {}
var _next_peer: int = HOST_PEER + 1
var _server: ENetPacketPeer = null
## `--net-loss=0.03` (PT14-2, debug builds only): this end drops that share of
## its UNRELIABLE packets before they leave, so a two-process run (net_smoke)
## plays through loss. Reliable traffic is never touched (ENet resends it).
var loss: float = 0.0
## Packets `loss` dropped.
var dropped: int = 0
var _loss_rng: RandomNumberGenerator = null
## `--net-latency-ms=100` (PT16-7, debug builds only): every payload this end sends
## waits that long before it leaves (a LinkConditions due time, so each peer's
## reliable packets keep their order), and poll() sends the due ones before it
## services the socket. Null (the default, and always in a release build) = sent at
## once, exactly as before. The handshake and the disconnect are never delayed.
var latency: LinkConditions = null
## Payloads waiting for their due time: [due_ms, ENetPacketPeer, channel, bytes, flags].
var _delayed: Array[Array] = []

func _init() -> void:
	if not OS.is_debug_build():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--net-loss="):
			loss = clampf(float(arg.trim_prefix("--net-loss=")), 0.0, 0.9)
			_loss_rng = RandomNumberGenerator.new()
			_loss_rng.randomize()
		elif arg.begins_with("--net-latency-ms="):
			var ms: int = clampi(int(arg.trim_prefix("--net-latency-ms=")), 0, 2000)
			if ms > 0:
				# Loss stays with `loss` above (unreliable only); this only delays.
				latency = LinkConditions.new(ms, 0.0, 0, randi())

func backend_name() -> StringName:
	return _BACKEND

## Binds a listening socket and returns the handle to join it by.
##
## The address inside that handle is only meaningful on a network where this
## machine is reachable. That is exactly the assumption Steam Datagram Relay
## exists to remove, and the reason no caller is allowed to read it.
func host_session() -> SessionHandle:
	_state = State.OPENING
	_host = ENetConnection.new()
	var port: int = 24545
	var opened: Error = _host.create_host_bound("*", port, MAX_PEERS, CHANNELS)
	if opened != OK:
		_fail("could not bind port %d (error %d)" % [port, opened])
		return SessionHandle.new()
	_local = HOST_PEER
	_becomes_ready = true
	return SessionHandle.new(_BACKEND, "127.0.0.1:%d" % port)

func join_session(handle: SessionHandle) -> void:
	if not handle.is_for(_BACKEND):
		_fail("handle is not an %s session" % _BACKEND)
		return
	var split: int = handle.token.rfind(":")
	if split <= 0:
		_fail("malformed session token")
		return

	_state = State.OPENING
	_host = ENetConnection.new()
	if _host.create_host(1, CHANNELS) != OK:
		_fail("could not create client host")
		return
	_server = _host.connect_to_host(
		handle.token.substr(0, split), int(handle.token.substr(split + 1)), CHANNELS
	)
	if _server == null:
		_fail("could not reach the session")
		return
	# Deliberately NOT ready yet. The id arrives in a welcome packet, and until
	# it does this machine does not know who it is - the same shape as being
	# admitted to a relayed session.

func state() -> State:
	return _state

func failure() -> String:
	return _failure

func local_peer() -> int:
	return _local if _state == State.READY else 0

func peers() -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	if _state != State.READY:
		return found
	if is_host():
		for peer_id: int in _peers:
			found.append(peer_id)
	elif _server != null:
		found.append(HOST_PEER)
	found.sort()
	return found

## PT15-5: ENet measures the round trip itself (its pings), so nothing is sent
## for it. A guest has one peer, the host.
func round_trip_ms(peer: int) -> int:
	var target: ENetPacketPeer = _enet_peer(peer)
	if target == null:
		return -1
	return maxi(0, int(target.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))

func packet_loss(peer: int) -> float:
	var target: ENetPacketPeer = _enet_peer(peer)
	if target == null:
		return 0.0
	return clampf(target.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)
		/ float(ENetPacketPeer.PACKET_LOSS_SCALE), 0.0, 1.0)

func _enet_peer(peer: int) -> ENetPacketPeer:
	if _state != State.READY:
		return null
	if not is_host():
		return _server if peer == HOST_PEER else null
	return _peers.get(peer, null)

func send(peer: int, payload: PackedByteArray, delivery: Delivery = Delivery.RELIABLE) -> void:
	if _state != State.READY:
		return
	var target: ENetPacketPeer = _server if not is_host() else _peers.get(peer, null)
	if target == null:
		return # gone between deciding to send and sending; not an error
	if loss > 0.0 and delivery == Delivery.UNRELIABLE and _loss_rng.randf() < loss:
		dropped += 1
		return
	var framed: PackedByteArray = PackedByteArray([_TAG_PAYLOAD])
	framed.append_array(payload)
	var channel: int = 0 if delivery == Delivery.RELIABLE else 1
	var flags: int = ENetPacketPeer.FLAG_RELIABLE if delivery == Delivery.RELIABLE else 0
	if latency != null:
		_delayed.append([latency.due_for(peer, delivery == Delivery.RELIABLE), target, channel, framed, flags])
		return
	target.send(channel, framed, flags)

## Sends the delayed payloads whose time has come, in the order they were sent
## (`--net-latency-ms`, debug). A peer that went away meanwhile gets nothing.
func _send_due() -> void:
	if _delayed.is_empty():
		return
	var now: int = latency.now_ms()
	var waiting: Array[Array] = []
	for item: Array in _delayed:
		if int(item[0]) > now:
			waiting.append(item)
			continue
		var target: ENetPacketPeer = item[1]
		if target != null and target.is_active():
			target.send(int(item[2]), item[3], int(item[4]))
	_delayed = waiting

func poll() -> Array[NetEvent]:
	# Before servicing, so a host is itself before it starts admitting anyone.
	if _becomes_ready:
		_becomes_ready = false
		_state = State.READY
		_inbox.append(NetEvent.session_ready(_local))
	if latency != null and _host != null:
		_send_due()
	if _host != null:
		# Zero timeout: this is called from a loop that has its own pacing, and
		# a transport that blocks would set the tick rate.
		var event: Array = _host.service(0)
		while event.size() > 0 and int(event[0]) != ENetConnection.EVENT_NONE:
			_handle(event)
			event = _host.service(0)
	var drained: Array[NetEvent] = _inbox.duplicate()
	_inbox.clear()
	return drained

func _handle(event: Array) -> void:
	var kind: int = int(event[0])
	var peer: ENetPacketPeer = event[1]
	match kind:
		ENetConnection.EVENT_CONNECT:
			if is_host():
				_admit(peer)
		ENetConnection.EVENT_DISCONNECT:
			_forget(peer)
		ENetConnection.EVENT_RECEIVE:
			_receive(peer)
		ENetConnection.EVENT_ERROR:
			_fail("transport error")

## Mints an id for an arriving peer and tells it what it is.
##
## The handshake exists only because ENet has no notion of who anyone is. Steam
## does, so its backend will delete this and change nothing above.
func _admit(peer: ENetPacketPeer) -> void:
	var assigned: int = _next_peer
	_next_peer += 1
	_peers[assigned] = peer

	var welcome: PackedByteArray = PackedByteArray([_TAG_WELCOME])
	welcome.append_array(PackedByteArray([assigned & 0xFF, (assigned >> 8) & 0xFF]))
	peer.send(0, welcome, ENetPacketPeer.FLAG_RELIABLE)
	_inbox.append(NetEvent.peer_joined(assigned))

func _forget(peer: ENetPacketPeer) -> void:
	if is_host():
		for peer_id: int in _peers.keys():
			if _peers[peer_id] == peer:
				_peers.erase(peer_id)
				_inbox.append(NetEvent.peer_left(peer_id))
				return
		return
	_server = null
	_state = State.CLOSED
	_inbox.append(NetEvent.peer_left(HOST_PEER, "host went away"))

func _receive(peer: ENetPacketPeer) -> void:
	var packet: PackedByteArray = peer.get_packet()
	if packet.is_empty():
		return
	var tag: int = packet[0]
	var body: PackedByteArray = packet.slice(1)

	if tag == _TAG_WELCOME:
		# Only meaningful to a client that has not been told who it is. A host
		# receiving one, or a second one arriving, is a peer talking nonsense.
		if is_host() or _state == State.READY or body.size() < 2:
			return
		_local = body[0] | (body[1] << 8)
		_state = State.READY
		_inbox.append(NetEvent.session_ready(_local))
		_inbox.append(NetEvent.peer_joined(HOST_PEER))
		return

	if tag != _TAG_PAYLOAD:
		return # unknown framing: dropped, never guessed at
	_inbox.append(NetEvent.payload_from(_peer_id_of(peer), body))

func _peer_id_of(peer: ENetPacketPeer) -> int:
	if not is_host():
		return HOST_PEER
	for peer_id: int in _peers:
		if _peers[peer_id] == peer:
			return peer_id
	return 0

## PA-3: tells every peer first (a guest: its host) and flushes, so the other end
## sees the disconnect at once instead of after ENet's ~30 s timeout.
func close() -> void:
	_delayed.clear()
	if _host != null:
		for peer: ENetPacketPeer in _peers.values():
			peer.peer_disconnect()
		if _server != null:
			_server.peer_disconnect()
		_host.flush()
		_host.destroy()
		_host = null
	_peers.clear()
	_server = null
	_local = 0
	_state = State.CLOSED

func _fail(why: String) -> void:
	_failure = why
	_state = State.FAILED
	_inbox.append(NetEvent.session_failed(why))
