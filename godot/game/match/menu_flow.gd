class_name MenuFlow
extends RefCounted
## Menus and sessions for GameMain (moved out of it in PA-4, unchanged): the
## title menu's buttons (solo, host, join, Steam), the lobby panel's seats, bots
## and family names, launching a session, every way back to the menu or the Join
## card, tearing a session down, and the menu backdrop with its orbit camera.

## The game scene; the state shared with the rest of the match lives there.
var main: GameMain = null

func _init(game: GameMain) -> void:
	main = game

## The menu is for a player starting the game plainly. Any flag that already
## says what to do - a role, a frame capture, the debug split - skips it, which
## is what keeps every tool and unattended capture working unchanged.
## The `--capture-screen` names that are cards of the menu (PT6-14).
const MENU_SCREENS: PackedStringArray = ["menu", "settings", "setup", "multi", "join", "howto", "credits"]

func _wants_menu() -> bool:
	if OS.get_cmdline_user_args().has("--menu"):
		return true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for screen: String in MENU_SCREENS:
		if args.has("--capture-screen=" + screen):
			return true
	if _invite_lobby() != "":
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--host" or arg == "--dedicated" or arg == "--solo" or arg == "--split" or arg == "--practice" \
				or arg.begins_with("--join") or arg.begins_with("--capture"):
			return false
	return true

## Solo: the names typed in the menu's two boxes are already in FamilyNames;
## `member` is the menu's "Play as" choice (a slot, or Lobby.RANDOM).
func _on_solo(team_size: int, member: int) -> void:
	main._practice = false
	main._team_size = team_size
	main._wanted_member = member
	_launch(MatchLink.Role.LOCAL, "", "")

## PA-7: Practice, a solo 2v2 under `content/modes/practice.tres` (one 120 s raid),
## Easy bots and the step line for this match only; the saved settings are untouched.
func _on_practice(member: int) -> void:
	main._practice = true
	main._team_size = PRACTICE_TEAM_SIZE
	main._wanted_member = member if member < PRACTICE_TEAM_SIZE else Lobby.RANDOM
	main._bots_enabled = true
	_launch(MatchLink.Role.LOCAL, "", "")

const PRACTICE_TEAM_SIZE: int = 2
## Practice's bots: Easy (MatchLevel.BOT_DIFFICULTIES).
const PRACTICE_BOT_DIFFICULTY: int = 0
## How long "PRACTICE DONE" shows before the title screen comes back: under the
## mode's 3 s round end, so a drawn raid never reaches its replay's countdown.
const PRACTICE_DONE_SECONDS: float = 2.5
var _practice_done_clock: float = 0.0

## The practice's raid has ended and the title screen is coming (PA-7).
func practice_over() -> bool:
	return main._practice and _practice_done_clock > 0.0

## In a practice match, once the raid has ended (time or target): "PRACTICE DONE"
## over the frozen raid for PRACTICE_DONE_SECONDS, then the title screen. The end
## sequence and results are skipped (EndFlow / MatchHudDriver read `main._practice`).
func _practice_tick(delta: float) -> void:
	if not main._practice or main.link == null or not main.link.is_ready():
		_practice_done_clock = 0.0
		return
	# Once started the clock runs on: a drawn raid goes back to a countdown after
	# its own 3 s, and the practice must not replay it.
	var phase: SimWorld.MatchPhase = main.link.outcome_world().match_phase
	if _practice_done_clock == 0.0 and phase != SimWorld.MatchPhase.ROUND_END \
			and phase != SimWorld.MatchPhase.MATCH_END:
		return
	_practice_done_clock += delta
	if _practice_done_clock >= PRACTICE_DONE_SECONDS:
		_practice_done_clock = 0.0
		print("PRACTICE: done (raid %d, phase %d, scores %s), back to the title" % [
			main.link.outcome_world().round_number, main.link.outcome_world().match_phase,
			MatchStatus.rounds_text(main.link.outcome_world(), main.level)])
		_return_to_menu("")

## A hosted or joined game starts with empty name boxes: the lobby types them.
## The member is picked in the lobby; until then the player is on Random.
func _on_host(address: String, team_size: int) -> void:
	FamilyNames.clear_typed()
	main._team_size = team_size
	main._wanted_member = Lobby.RANDOM
	main._backend = main._argument("--backend=", "enet") # undo a cancelled Steam host
	_launch(MatchLink.Role.HOST, "", address)

func _on_host_steam(team_size: int) -> void:
	FamilyNames.clear_typed()
	main._team_size = team_size
	main._wanted_member = Lobby.RANDOM
	main._backend = "steam"
	_launch(MatchLink.Role.HOST, "", "")

func _on_join(code: String) -> void:
	FamilyNames.clear_typed()
	main._wanted_member = Lobby.RANDOM
	_launch(MatchLink.Role.GUEST, code, "")

## A lobby seat card or Random (PT4-3, PT8-4): the host decides at once, a guest asks.
func _on_member_chosen(team_id: StringName, slot: int) -> void:
	if main.link != null and main.link.in_lobby():
		main.link.request_member(slot, team_id)

## The host's "Fill empty seats with bots" switch (PT8-4): live, so the seat cards
## show bots or empty seats as they will start.
func _on_lobby_bots(on: bool) -> void:
	if main.link == null or main.link.role == MatchLink.Role.GUEST or not main.link.in_lobby():
		return
	main._bots_enabled = on
	main.link.set_bots(on)

## Is the title screen, one of its cards or the lobby up (PT8-4)? Then nothing of
## the match HUD shows: score bar, strips, headline, guide, minimap, hint, banner.
func _menu_or_lobby_open() -> bool:
	return (main._menu != null and main._menu.visible) or main._lobby_wait or (main._lobby != null and main._lobby.is_open())

## Keeps the open lobby panel's seat cards in step with the lobby state.
func _lobby_members() -> void:
	if main.link == null or main._lobby == null or not main._lobby.is_open():
		return
	var mine: int = -1
	var truth: SimWorld = main.link.outcome_world()
	if truth != null and truth.has_entity(main.link.actor_id):
		mine = truth.get_entity(main.link.actor_id).slot
	# PT15-5: a guest's own seat shows its own round trip to the host.
	var own_ping: int = main.link.shown_ping_ms() if main.link.role == MatchLink.Role.GUEST else -1
	main._lobby.show_members(main.link.lobby_view(), main.link.own_team(), mine, main.link.member_notice,
		PlayerSettings.current().shown_name(), own_ping)

## A name typed in the lobby (PT3-3). Only the player's own family on a guest
## (the host checks that too); the host may type either (PT7-1: a family of bots
## had no one who could name it). Stored here at once, then sent: the host
## broadcasts its copy, a guest asks the host.
func _on_family_name_edited(team_id: StringName, text: String) -> void:
	if main.link == null:
		return
	if main.link.role == MatchLink.Role.GUEST and team_id != main.link.own_team():
		return
	FamilyNames.set_typed(team_id, text)
	main.link.publish_names()

## The host's Clear button, for either family.
func _on_family_name_cleared(team_id: StringName) -> void:
	if main.link == null or main.link.role == MatchLink.Role.GUEST:
		return
	FamilyNames.set_typed(team_id, "")
	main.link.publish_names()

## A seated guest sees the lobby panel (its own family's name box) while the
## host has not started; it closes when the confirmed world leaves WAITING.
func _guest_lobby() -> void:
	if main.link.role != MatchLink.Role.GUEST or main._lobby == null or main._split_screen:
		return
	var waiting: bool = main.link.actor_id != SimEntity.NO_ENTITY and main.link.in_lobby()
	if waiting and not main._lobby.is_open():
		main._lobby.open_guest(main._team_size, main.link.own_team())
		main._capture_mouse(false)
	elif not waiting and main._lobby.is_open() and main._lobby.is_guest():
		main._lobby.close()
		if not main._pause.is_open():
			main._capture_mouse(true)

## A friend's invite accepted while the game is running (Steam overlay).
func _on_steam_invite(lobby_id: int) -> void:
	if main.link != null:
		return # already in a session or match
	_on_join("steam:%d" % lobby_id)

func _launch(role: MatchLink.Role, code: String, address: String) -> void:
	main._role = role
	main._join_code = code
	main._advertise = address
	main._from_menu = true
	# PT16-4: a guest keeps the menu up; `_start` puts the connecting card on it.
	if role != MatchLink.Role.GUEST:
		main._menu.close()
	main._lobby_wait = role == MatchLink.Role.HOST
	main._capture_mouse(not main._split_screen and not main._lobby_wait)
	main._start(MatchLevel.SafeVariant.B)
	if main._lobby_wait:
		if main.link != null and main.link.failure == "":
			var steam_token: String = ""
			if main._backend == "steam":
				steam_token = LobbyCode.decode(main.link.session_code()).token
			main._lobby.open(main.link.session_code(), main._team_size, steam_token, main.link.own_team())
			# PT8-4: the switch is live; the seat cards show the bots it will start with.
			main._lobby.set_bots(main._bots_enabled)
			main.link.set_bots(main._bots_enabled)
		else:
			main._lobby_wait = false
		return
	# The code is what the host has to give somebody, and reading fourteen
	# characters off a screen to a friend is where they get mistyped.
	# PT8-5: copied quietly; the "Code copied" banner was debug text over the
	# match (the lobby's Copy button is the player-facing way, PT8-4).
	if main.link != null and main.link.failure == "" and main.link.role == MatchLink.Role.HOST:
		DisplayServer.clipboard_set(main.link.session_code())

## Back to the menu, closing the session cleanly - a host's port is released
## and a guest's peer goes quiet rather than timing out on the far end.
func _return_to_menu(problem: String) -> void:
	_tear_down()
	main.audio.reset()
	main.audio.set_screen(&"menu")
	main._capture_mouse(false)
	_show_menu_backdrop(true)
	main._menu.open(problem)

## A join that failed (PT11-7): back to the menu ON THE JOIN CARD, the code the
## player typed kept, and the reason in plain words.
func _return_to_join(failure: String) -> void:
	var code: String = main._join_code
	_return_to_menu("")
	main._menu.show_join_problem(MainMenu.join_problem(failure), code)

## PT16-4: a guest waiting for its seat sees the connecting card over the menu
## backdrop, never the match view (it showed the empty world from under the
## ground). True from `begin_connecting` until seated, cancelled or failed.
var connecting: bool = false

## Called by `GameMain._start` for a guest whose link is not seated yet. Not in a
## headless run (nobody sees it; net_smoke's guest keeps its timing).
func begin_connecting() -> void:
	if DisplayServer.get_name() == "headless" or main._split_screen:
		return
	connecting = true
	_show_menu_backdrop(true)
	main._capture_mouse(false)
	main._menu.show_connecting(main._join_code)

## Every frame of a session: once seated, the card goes and the match view comes
## back (the lobby panel or the match, as before).
func connecting_tick() -> void:
	if not connecting or main.link == null or not main.link.is_ready():
		return
	connecting = false
	_show_menu_backdrop(false)
	if main._seats != null:
		main._seats.visible = true
		for view: Node in main._seats.find_children("*", "SubViewport", true, false):
			(view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	main._menu.close()
	main._capture_mouse(true)

## Cancel, Esc, the pad's B or F10 on the connecting card: the session closes and
## the Join card comes back with the code still typed.
func cancel_connecting() -> void:
	if not connecting:
		return
	var code: String = main._join_code
	_return_to_menu("")
	main._menu.show_join_problem("", code)

## A guest that built its world at a different team size from the host's
## cannot play: the rules (round length, jail time) come from the mode file for
## that size. It is told the host's size with its seat; this closes the session
## and joins again at that size, under the same identity, so the host gives it
## back the seat it was just handed. The same for the host's map (PT26-1), also
## when the host changes it in the open lobby.
func _rejoin_at(team_size: int, map_index: int) -> void:
	_tear_down()
	main._team_size = team_size
	main._map = map_index
	main._start(MatchLevel.SafeVariant.B)

## The Single player card's Map picker (PT26-1): remembered, and the houses behind
## the menu become that map's.
func _on_menu_map(index: int) -> void:
	PlayerSettings.current().set_map(index)
	if main.link == null:
		_show_menu_backdrop(true)

## The host's Map picker in the lobby (PT26-1).
func _on_lobby_map(index: int) -> void:
	if main.link != null and index != main.link.map_index() and main._switch_map(index):
		PlayerSettings.current().set_map(index)

## Closes the session and drops everything drawn for it.
func _tear_down() -> void:
	connecting = false
	main._lobby_wait = false
	main._practice = false
	if main._lobby != null:
		main._lobby.close()
	if main.link != null:
		main.link.close()
	main.link = null
	# PT15-2: no match, so names and figures follow this machine's own Kid Swap again.
	TeamTell.match_kid_swap = -1
	main.world = null
	main.players.clear()
	for view: MeshInstance3D in main._actor_views.values():
		view.queue_free()
	main._actor_views.clear()
	main.drawing._clear_animators()
	main._view_heights.clear()
	main._facings.clear()
	main._body_opacity.clear()
	main._banner.text = ""
	# PT6-14: the hint line is match text; never left over the title screen.
	main._hud_hint.text = ""
	main._set_paused(false)
	main._results.hide_panel()
	# Nothing updates these without a match, so they would sit over the menu.
	main._status.visible = false
	main._match_hud.visible = false
	main._headline.visible = false
	main._lineup.hide(null)
	main._warmup.cancel()
	main._lineup_seconds = 0.0
	main.ending._stop_end_sequence()
	main._end_done = false
	main._end_saw_play = false
	main._tell_team = &""
	main._tell_overlay.bodies = []
	main._tell_overlay.in_match = false
	main._tell_overlay.set_level(null)
	main._rematch_asked = false
	main._start_asked = false

## Behind the main menu (PT2-6): the two houses, drawn only (no world, no bots),
## seen from a camera circling the lot once every MENU_ORBIT_SECONDS. Built the
## first time the menu opens; after a match the match's own geometry is reused.
const MENU_ORBIT_SECONDS: float = 90.0
const MENU_ORBIT_RADIUS: float = 6200.0
const MENU_ORBIT_HEIGHT: float = 2900.0
const MENU_ORBIT_LOOK_HEIGHT: float = 200.0
var _menu_camera: Camera3D = null
var _menu_orbit: float = 0.35

## PT6-14: the families on the lawns, clouds and a car behind the title screen;
## while it stands, it places the menu camera.
var _menu_backdrop: MenuBackdrop = null

func _show_menu_backdrop(on: bool) -> void:
	_set_menu_haze(on)
	if not on:
		MenuBackdrop.draw_outdoors_whole(main._geometry, main.level, false)
		if _menu_camera != null:
			_menu_camera.queue_free()
			_menu_camera = null
		if _menu_backdrop != null:
			_menu_backdrop.queue_free()
			_menu_backdrop = null
		return
	# PT26-1: another map picked since that world was built. Never while a session
	# runs (a guest's connecting card): the link plays on `main.level`.
	if main.link == null and main.level != null and main.level.map_index != main._chosen_map():
		main.level = null
		if _menu_backdrop != null:
			_menu_backdrop.queue_free()
			_menu_backdrop = null
	if main.level == null:
		main.level = MatchLevel.new(MatchLevel.SafeVariant.B, MatchLevel.map_path(main._chosen_map()),
			main._team_size)
		if not main.level.is_loaded():
			main.level = null
			return
		main._build_geometry()
	# PT22-4: the same world as a match, seen from further off (MenuBackdrop).
	print("menu: %d outdoor parts drawn at any distance"
		% MenuBackdrop.draw_outdoors_whole(main._geometry, main.level, true))
	# The last match's seat views would cover the root viewport, and keep rendering.
	if main._seats != null:
		main._seats.visible = false
		for view: Node in main._seats.find_children("*", "SubViewport", true, false):
			(view as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _menu_camera == null:
		_menu_camera = Camera3D.new()
		_menu_camera.near = ChaseCamera.NEAR_PLANE
		_menu_camera.far = ChaseCamera.FAR_PLANE
		_menu_camera.fov = 50.0
		main.add_child(_menu_camera)
	_menu_camera.current = true
	if _menu_backdrop == null:
		_menu_backdrop = MenuBackdrop.new()
		main.add_child(_menu_backdrop)
		_menu_backdrop.build(main.level, main.drawing._figure_instance)
	_set_menu_haze(true)
	_orbit_menu_camera(0.0)

## PT4-7 / PT8-2: crisp houses and the warm low sun behind the menu, the
## theme's neutral daylight and haze everywhere else (WorldBackdrop.apply_mood).
func _set_menu_haze(on: bool) -> void:
	for node: Node in main.get_children():
		if node is WorldEnvironment:
			WorldBackdrop.apply_mood(node as WorldEnvironment, ChaseCamera.FAR_PLANE, ArtTheme.current(),
				WorldBackdrop.Mood.MENU if on else WorldBackdrop.Mood.MATCH)

func _orbit_menu_camera(delta: float) -> void:
	if _menu_camera == null or main.level == null:
		return
	if _menu_backdrop != null:
		_menu_backdrop.aim(_menu_camera, delta)
		return
	_menu_orbit =fmod(_menu_orbit + delta * TAU / MENU_ORBIT_SECONDS, TAU)
	var middle: Vector3 = main.level.collision.bounds.get_center()
	middle.y = MENU_ORBIT_LOOK_HEIGHT
	_menu_camera.global_position = middle + Vector3(
		sin(_menu_orbit) * MENU_ORBIT_RADIUS, MENU_ORBIT_HEIGHT, -cos(_menu_orbit) * MENU_ORBIT_RADIUS)
	_menu_camera.look_at(middle, Vector3.UP)

func _lobby_start(bots: bool) -> void:
	if main.link == null or not main._lobby_wait:
		return
	main._bots_enabled = bots
	main.link.lobby.bots_enabled = bots
	# PT16-2: with bots off every family needs someone; refused = nothing starts
	# and the lobby says why (its note shows it from the lobby state).
	if main.link.start_refusal() != &"":
		main.link.publish_lobby()
		return
	main._lobby_wait = false
	main._lobby.close()
	main._capture_mouse(not main._split_screen)
	main._begin_match()

## Steam starts the game with `+connect_lobby <id>` from an invite (not after `--`).
func _invite_lobby() -> String:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	return SteamTransport.lobby_from_args(args)
