extends SceneTree
## A player joins mid-match, drops out, is covered by a bot, and comes back.
##
##   godot --headless --path godot --script res://tools/net_lobby.gd
##   godot --headless --path godot --script res://tools/net_lobby.gd -- --backend=enet
##   (`--level=<path>` plays another baked level than the house)
##
## The integration proof. Every piece built so far has been shown to work on its
## own; this is the one that shows they connect, and it walks the sequence a
## real player actually produces:
##
##   invite -> join mid-match -> snapshot -> play
##   drop -> grace window (nothing happens) -> bot takes the seat
##   reconnect -> reclaim the SAME seat -> snapshot -> play on
##
## What it is really checking is that none of that needed a new mechanism. The
## takeover is BotCrew.take_over, unchanged since it was written with no caller.
## The rejoin is the snapshot path, unchanged. The seat, and therefore the actor
## in the world, is the same one throughout - so nothing downstream ever learns
## that the person driving it changed.

const TICKS: int = 30 * 40
const DROP_AT: int = 300
const RETURN_AT: int = 700
## PA-3: a guest must hear that the host left within this (not ENet's ~30 s).
const HOST_LEFT_LIMIT_MS: int = 2000
const HOST_LEFT_WAIT_MS: int = 10000

func _initialize() -> void:
	var backend: String = "loopback"
	var level_path: String = MatchLevel.LEVEL_PATH
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--backend="):
			backend = arg.trim_prefix("--backend=")
		elif arg.begins_with("--level="):
			level_path = arg.trim_prefix("--level=")

	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, level_path)
	if not level.is_loaded():
		print("no baked level - run tools/bake_blockout.gd")
		quit(1)
		return

	var host: SimWorld = _world(level)
	var guest: PredictedSession = PredictedSession.create(
		_world(level), _world(level), level.tuning.input_delay_ticks, _world(level)
	)
	if host == null or guest.confirmed == null:
		quit(1)
		return

	# Authority is a ROLE. The host holds it here; nothing below asks who it is
	# by name, which is what keeps migration a later decision rather than a
	# rewrite.
	var lobby: Lobby = Lobby.create(
		SimWorld.seconds_to_ticks(level.tuning.reconnect_grace_seconds), true
	)
	lobby.seat_roster(host)
	lobby.authority = SessionTransport.HOST_PEER

	var crew: BotCrew = BotCrew.create(
		level.bot_profile, NavGraph.of(host.surface), host.rng.state
	)

	var report: Dictionary = _run(host, guest, lobby, crew, backend)
	var seat: LobbySeat = report["seat"]
	# PA-3, over ENet's real sockets whatever the backend above: how long a guest
	# waits to hear that the host closed, and a guest of another version refused.
	var left_ms: int = _host_leaves()
	var refusal: String = _version_refused()
	var left_ok: bool = left_ms >= 0 and left_ms <= HOST_LEFT_LIMIT_MS
	var refused_ok: bool = refusal == "0.0.0-older|%s" % MatchChannel.game_version()
	report["ok"] = report["ok"] and left_ok and refused_ok

	print("")
	print("--- %s over %s ---" % ["SEAT KEPT" if report["ok"] else "SEAT LOST", backend])
	print("session       %s" % report["code"])
	print("joined        tick %d, by snapshot (%d bytes)" % [report["joined_at"], report["snapshot"]])
	print("dropped       tick %d" % DROP_AT)
	print("grace         %d ticks, expired at %d" % [lobby.grace_ticks, report["takeover_at"]])
	print("covered by    a bot on %s[%d], actor %d" % [seat.team, seat.slot, seat.actor_id])
	print("reclaimed     tick %d, same actor %s" % [
		report["reclaim_at"], "yes" if report["same_actor"] else "NO",
	])
	print("bots now      %d" % crew.count())
	print("final         %s" % ("host and guest agree" if report["consistent"] else "DIVERGED"))
	print("host left     guest told in %d ms over enet (limit %d)%s" % [left_ms, HOST_LEFT_LIMIT_MS,
		"" if left_ok else "  FAILED"])
	print("old version   %s%s" % [refusal, "" if refused_ok else "  FAILED"])
	quit(0 if report["ok"] else 1)

## PA-3 (a): ms from the host closing to its seated guest's PEER_LEFT; -1 = never
## within the wait (ENet's own timeout would take ~30 s).
func _host_leaves() -> int:
	var server: ENetTransport = ENetTransport.new()
	var client: ENetTransport = ENetTransport.new()
	client.join_session(server.host_session())
	_settle(server, client)
	if client.state() != SessionTransport.State.READY:
		server.close()
		client.close()
		return -1
	var closed_at: int = Time.get_ticks_msec()
	server.close()
	var told: int = -1
	while told < 0 and Time.get_ticks_msec() - closed_at < HOST_LEFT_WAIT_MS:
		for event: NetEvent in client.poll():
			if event.kind == NetEvent.Kind.PEER_LEFT and event.peer == SessionTransport.HOST_PEER:
				told = Time.get_ticks_msec() - closed_at
		OS.delay_msec(1)
	client.close()
	return told

## PA-3 (c): a guest says HELLO as version "0.0.0-older"; the host checks it as
## MatchLink does and refuses. Returns "<guest's version>|<version the refusal
## names>", or what went wrong.
func _version_refused() -> String:
	var server: ENetTransport = ENetTransport.new()
	var client: ENetTransport = ENetTransport.new()
	client.join_session(server.host_session())
	_settle(server, client)
	client.send(SessionTransport.HOST_PEER, MatchChannel.frame_hello("player:old", "Old", "0.0.0-older"))
	var result: String = "no refusal heard"
	var deadline: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline and result == "no refusal heard":
		for event: NetEvent in server.poll():
			if event.kind != NetEvent.Kind.PAYLOAD \
					or MatchChannel.tag_of(event.payload) != MatchChannel.TAG_HELLO:
				continue
			var hello: PackedByteArray = MatchChannel.body_of(event.payload)
			if MatchChannel.hello_matches(hello):
				result = "accepted (wrong)"
			else:
				server.send(event.peer, MatchChannel.frame_refuse())
		for event: NetEvent in client.poll():
			if event.kind == NetEvent.Kind.PAYLOAD \
					and MatchChannel.tag_of(event.payload) == MatchChannel.TAG_REFUSE:
				result = "0.0.0-older|%s" % MatchChannel.refused_version_of(MatchChannel.body_of(event.payload))
		OS.delay_msec(1)
	server.close()
	client.close()
	return result

func _run(
	host: SimWorld,
	guest: PredictedSession,
	lobby: Lobby,
	crew: BotCrew,
	backend: String
) -> Dictionary:
	var server: SessionTransport = _transport(backend)
	var client: SessionTransport = _transport(backend)
	var handle: SessionHandle = server.host_session()
	# The code is the fallback; the handle itself is what an invite carries.
	var code: String = LobbyCode.encode(handle)
	client.join_session(handle)
	_settle(server, client)

	# The player's identity, stable across connections. Steam supplies one; here
	# it stands in for a SteamID. Matching on this rather than on a peer id is
	# what makes a reclaim possible at all.
	const WHO: String = "player:ana"

	var joined_at: int = -1
	var takeover_at: int = -1
	var reclaim_at: int = -1
	var snapshot_size: int = 0
	var seat: LobbySeat = null
	var same_actor: bool = false
	var connected: bool = false

	host.step([MatchCommand.start()] as Array[SimCommand])

	for tick: int in TICKS:
		# --- the lobby's own clock: grace windows, and nothing else ---
		for event: LobbyEvent in lobby.advance(host.tick):
			if event.kind != LobbyEvent.Kind.TAKEOVER_DUE:
				continue
			takeover_at = host.tick
			# The capability written with no caller, finally called.
			crew.take_over(host, event.seat.actor_id)

		# --- joining, mid-match, through the invite ---
		if tick == 60:
			var seated: LobbyEvent = lobby.admit(WHO, client.local_peer(), "Ana", host.tick)
			seat = seated.seat
			connected = true
			joined_at = host.tick
			# Opt-in bots fill whatever the humans did not take, symmetrically.
			lobby.note_fill(
				crew.fill_lobby(host, lobby.human_actor_ids(), host.actor_ids().size()),
				crew.declined_reason
			)
			var opening: PackedByteArray = WorldSnapshot.capture(host)
			snapshot_size = opening.size()
			guest.reconcile(opening)

		# --- the connection drops ---
		if tick == DROP_AT:
			connected = false
			for event: LobbyEvent in lobby.note_absence(client.local_peer(), host.tick):
				if event.kind == LobbyEvent.Kind.ENDED:
					break

		# --- and comes back, on a NEW connection ---
		if tick == RETURN_AT:
			var back: LobbyEvent = lobby.admit(WHO, client.local_peer() + 50, "Ana", host.tick)
			reclaim_at = host.tick
			same_actor = back.seat == seat
			if back.kind == LobbyEvent.Kind.RECLAIMED:
				crew.release(host, seat.actor_id)
			connected = true
			# Rejoining is the same snapshot path as joining. No new mechanism.
			guest.reconcile(WorldSnapshot.capture(host))

		var batch: Array[SimCommand] = crew.drain(host, host.tick)
		host.step(batch)

		if connected:
			server.broadcast(CommandCodec.encode_batch(batch))
			server.poll()
			for event: NetEvent in client.poll():
				if event.kind == NetEvent.Kind.PAYLOAD:
					guest.confirm(CommandCodec.decode_batch(event.payload))
		else:
			# Nothing is delivered while they are away. The guest simply stops,
			# and the snapshot on return is what catches it up.
			server.poll()
			client.poll()

	guest.reconcile(WorldSnapshot.capture(host))
	var consistent: bool = guest.confirmed.state_digest() == host.state_digest()
	server.close()
	client.close()

	return {
		"ok": same_actor and consistent and takeover_at > 0 and seat != null and seat.is_played(),
		"seat": seat,
		"code": code,
		"joined_at": joined_at,
		"takeover_at": takeover_at,
		"reclaim_at": reclaim_at,
		"snapshot": snapshot_size,
		"same_actor": same_actor,
		"consistent": consistent,
	}

func _transport(backend: String) -> SessionTransport:
	match backend:
		"loopback":
			return LoopbackTransport.new()
		"steam":
			return SteamTransport.new()
	return ENetTransport.new()

func _settle(server: SessionTransport, client: SessionTransport) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		server.poll()
		client.poll()
		if server.state() == SessionTransport.State.READY \
			and client.state() == SessionTransport.State.READY \
			and not server.peers().is_empty():
			return
		OS.delay_msec(1)

func _world(level: MatchLevel) -> SimWorld:
	var world: SimWorld = SimWorld.new(20260802)
	if not world.configure(
		level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface
	):
		for failure: String in world.content_failures:
			print("content rejected: %s" % failure)
		return null
	world.add_system(MovementSystem.new())
	world.add_system(CarrySystem.new())
	world.add_system(CaptureSystem.new())
	world.add_system(ScoringSystem.new())
	world.add_system(MatchFlowSystem.new())
	world.populate_roster()
	return world
