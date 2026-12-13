class_name MatchHudDriver
extends RefCounted
## The match HUD for GameMain (moved out of it in PA-4, unchanged): builds the
## text layer (debug lines, banner, headline, MatchHud, first-run guide, event
## feedback) and the team-tell layer, refreshes them every frame, and applies the
## window's UI scale.

## The game scene; the state shared with the rest of the match lives there.
var main: GameMain = null

func _init(game: GameMain) -> void:
	main = game

## The round headline's top edge (PT6-2): this share of the screen's height, but
## never higher than HEADLINE_GAP pixels under the cash bar's block.
const HEADLINE_TOP_SHARE: float = 0.06
const HEADLINE_GAP: float = 8.0
var _hud: Label = null

## PT13-6: the 2D layer's scale for this window (PlayerSettings.ui_scale / ui_fit),
## again on every resize or fullscreen switch; the 3D render scale follows the fit.
func _apply_ui_scale() -> void:
	var window: Window = main.get_window()
	var screen: float = PlayerSettings.ui_scale(OS.get_cmdline_user_args(), DisplayServer.screen_get_scale())
	var fit: float = PlayerSettings.ui_fit(Vector2(window.size), screen)
	window.content_scale_factor = screen * fit
	if not is_equal_approx(PlayerSettings.render_fit, fit):
		PlayerSettings.render_fit = fit
		PlayerSettings.current().apply_render_scale()

func _build_hud() -> void:
	main._text_layer = CanvasLayer.new()
	main.add_child(main._text_layer)
	main._debug_hud_visible = OS.get_cmdline_user_args().has("--debug-hud")
	# Every text here is in the shared UI theme (PT2-6): cream on a charcoal outline.
	var ui: Theme = UiTheme.current()
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.theme = ui
	_hud.theme_type_variation = UiTheme.HUD
	_hud.add_theme_font_size_override("font_size", 15)
	main._text_layer.add_child(_hud)
	main._hud_hint = Label.new()
	main._hud_hint.position = Vector2(16, 12)
	main._hud_hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	main._hud_hint.theme = ui
	main._hud_hint.theme_type_variation = UiTheme.HUD
	main._hud_hint.add_theme_font_size_override("font_size", 13)
	main._text_layer.add_child(main._hud_hint)
	main._banner = Label.new()
	main._banner.position = Vector2(16, 300)
	main._banner.theme = ui
	main._banner.theme_type_variation = UiTheme.HUD
	main._text_layer.add_child(main._banner)
	main._status = Label.new()
	main._status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	main._status.offset_top = 36.0
	main._status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main._status.theme = ui
	main._status.theme_type_variation = UiTheme.HUD
	main._text_layer.add_child(main._status)
	main._status.visible = false  # the line stays for the debug HUD only
	main._match_hud = MatchHud.new()
	main._text_layer.add_child(main._match_hud)
	main._text_layer.add_child(main._guide)
	main._text_layer.add_child(main.feedback)
	main._headline = Label.new()
	main._headline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	main._headline.offset_top = MatchHud.top_block_bottom() + HEADLINE_GAP
	main._headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main._headline.theme = ui
	main._headline.theme_type_variation = UiTheme.HUD_BIG
	UiTheme.word_art(main._headline)  # PT7-6: raid countdown and win headlines
	main._text_layer.add_child(main._headline)
	main._lineup.attach(main._text_layer)
	main._tell_layer = CanvasLayer.new()
	main.add_child(main._tell_layer)
	main._tell_overlay = TeamTellOverlay.new()
	main._tell_overlay.tell = TeamTell.current()
	main._tell_overlay.colours = ArtTheme.current().family_colours
	main._tell_layer.add_child(main._tell_overlay)

## PT15-3: the match HUD (cash bar, family strips, clock, chips, stance mark,
## headline, event lines, guide, team-tell overlay, reach pip) is off from the
## first MATCH_END frame, through the end sequence (and the front page PT15-15
## adds inside it) and the receipt, and back once the rematch leaves MATCH_END.
## `sequence` is the end sequence running (also a debug `--end-after` one while
## the raid still plays), `results_visible` the receipt being up. Solo, host and
## guest all pass the confirmed world's phase, so every machine agrees.
static func hud_hidden_after_match(phase: SimWorld.MatchPhase, sequence: bool, results_visible: bool) -> bool:
	return sequence or results_visible or phase == SimWorld.MatchPhase.MATCH_END

# ---- PT15-7: jail. Presentation only; every role reads the confirmed world. ----

## "Help is coming": a free teammate within this flat distance (cm) of my jailed
## body, whose distance has fallen by more than HELP_BAND since it last moved
## that much, within the last HELP_HOLD seconds. REVIEW.
const HELP_RANGE: float = 1500.0
const HELP_BAND: float = 10.0
const HELP_HOLD: float = 0.5

## Whose body seat 0's camera follows: own, or a free teammate while jailed.
var watched: int = SimEntity.NO_ENTITY
## The teammate the "Help is coming" line names, NO_ENTITY for none.
var help_id: int = SimEntity.NO_ENTITY
var _help_track: Dictionary[int, Vector2] = {}
var _help_clock: float = 0.0

## My free teammates (same team, not captured, not me) in entity-id order.
static func free_teammates(world: SimWorld, me_id: int) -> Array[int]:
	var out: Array[int] = []
	var me: SimEntity = world.get_entity(me_id)
	if me == null:
		return out
	for entity_id: int in world.actor_ids():
		var other: SimEntity = world.get_entity(entity_id)
		if entity_id != me_id and other.team == me.team and not other.is_captured:
			out.append(entity_id)
	out.sort()
	return out

## Who to watch after a press: own body -> each free teammate in entity-id order
## -> own body. While I am free, or the one watched is no longer a free teammate,
## the cycle starts again from my own body.
static func next_watch(world: SimWorld, me_id: int, current_id: int) -> int:
	var me: SimEntity = world.get_entity(me_id)
	if me == null or not me.is_captured:
		return me_id
	var mates: Array[int] = free_teammates(world, me_id)
	if mates.is_empty():
		return me_id
	if current_id == me_id or not mates.has(current_id):
		return mates[0]
	for mate: int in mates:
		if mate > current_id:
			return mate
	return me_id

## Who seat 0 watches this frame without a press: `current` while I am jailed
## and it is a free teammate, else my own body (freed, or the watched one jailed
## or gone: back at once).
static func watch_target(world: SimWorld, me_id: int, current_id: int) -> int:
	var me: SimEntity = world.get_entity(me_id)
	if me == null or not me.is_captured or current_id == me_id:
		return me_id
	return current_id if free_teammates(world, me_id).has(current_id) else me_id

## One look at my free teammates' flat distances while I am jailed: per id,
## x = the distance it last moved HELP_BAND from, y = the clock when that move
## was a step closer (-INF: never). Empty while I am free.
static func help_track(world: SimWorld, me_id: int, track: Dictionary[int, Vector2],
		now: float) -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	var me: SimEntity = world.get_entity(me_id)
	if me == null or not me.is_captured:
		return out
	for mate: int in free_teammates(world, me_id):
		var d: float = _flat_distance(me.position, world.get_entity(mate).position)
		var entry: Vector2 = track.get(mate, Vector2(d, -INF))
		if d < entry.x - HELP_BAND:
			entry = Vector2(d, now)
		elif d > entry.x + HELP_BAND:
			entry.x = d
		out[mate] = entry
	return out

## The teammate "Help is coming" names after `help_track`: the nearest free one
## within HELP_RANGE that stepped closer within HELP_HOLD of `now`; bots count
## like anyone (by distance only: a guest has no bot task). NO_ENTITY for none.
static func help_coming(world: SimWorld, me_id: int, track: Dictionary[int, Vector2], now: float) -> int:
	var me: SimEntity = world.get_entity(me_id)
	if me == null or not me.is_captured:
		return SimEntity.NO_ENTITY
	var best: int = SimEntity.NO_ENTITY
	var best_d: float = INF
	for mate: int in track:
		var other: SimEntity = world.get_entity(mate)
		if other == null or other.is_captured or other.team != me.team:
			continue
		var d: float = _flat_distance(me.position, other.position)
		if d > HELP_RANGE or now - track[mate].y > HELP_HOLD:
			continue
		if d < best_d or (d == best_d and mate < best):
			best = mate
			best_d = d
	return best

static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Every frame before the cameras: a press while jailed moves the watch on, a
## release snaps back; the help line's look. True when the watched body changed
## (the camera snaps instead of sliding across the house).
func follow_jail(delta: float, pressed: bool) -> bool:
	var me_id: int = main._local_actor()
	if main.link == null or not main.link.is_ready():
		watched = me_id
		help_id = SimEntity.NO_ENTITY
		_help_track.clear()
		return false
	var truth: SimWorld = main.link.outcome_world()
	var before: int = watched
	watched = watch_target(truth, me_id, watched)
	if pressed:
		watched = next_watch(truth, me_id, watched)
	_help_clock += delta
	_help_track = help_track(truth, me_id, _help_track, _help_clock)
	help_id = help_coming(truth, me_id, _help_track, _help_clock)
	return watched != before

## The lines under JAILED (PT15-7): "Watching <who>  ·  [LMB] next" while the
## camera is on a teammate, else "[LMB] watch a teammate" when one is free; then
## "Help is coming: <who>". Names as the lobby / results have them.
func jail_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var me_id: int = main._local_actor()
	var truth: SimWorld = main.link.outcome_world()
	var me: SimEntity = truth.get_entity(me_id)
	if me == null or not me.is_captured:
		return lines
	var button: String = PlayerSettings.pad_label(&"throw") if LocalPlayerInput.pad_in_use() \
		else PlayerSettings.current().label_for(&"grab")
	var next: String = Words.fill(&"jail_watch_next", "[%s] next", [button])
	if watched != me_id and watched != SimEntity.NO_ENTITY:
		lines.append("%s  ·  %s" % [Words.fill(&"jail_watching", "Watching %s", [_member_text(truth, watched)]), next])
	elif not free_teammates(truth, me_id).is_empty():
		lines.append(Words.fill(&"jail_watch_start", "[%s] watch a teammate", [button]))
	if help_id != SimEntity.NO_ENTITY:
		lines.append(Words.fill(&"jail_help_coming", "Help is coming: %s", [_member_text(truth, help_id)]))
	return lines

## "<Role> - <name>" for a body, from the lobby roster (PT15-2's role words).
func _member_text(world: SimWorld, entity_id: int) -> String:
	var entity: SimEntity = world.get_entity(entity_id)
	if entity == null:
		return ""
	var roster: Array[String] = main._roster_of(entity.team)
	if entity.slot >= 0 and entity.slot < roster.size():
		return roster[entity.slot]
	var words: Array[String] = FamilyLineup.slot_words(entity.team, entity.slot + 1)
	return words[entity.slot] if entity.slot < words.size() else ""

## Every tuned number here is READ from content (WORLD_AUTHORING.md §9).
## Nothing states how long shelter lasts, or that a grab ends it.
func _update_hud() -> void:
	var truth: SimWorld = main.link.outcome_world()
	# The debug HUD carries the same numbers, on the same rows of screen.
	# The end sequence (PT2-7) has the screen to itself: no HUD, no headline.
	var sequence: bool = main._end.running
	# PT8-4: nothing of the match behind the title, a menu card or the lobby.
	var behind: bool = main.menus._menu_or_lobby_open()
	# PT15-3: nor after the match. A practice has no ending: its PRACTICE DONE
	# headline shows over the frozen raid (PA-7).
	var after: bool = main.link.is_ready() and not main._practice \
		and hud_hidden_after_match(truth.match_phase, sequence, main._results.visible)
	main._status.visible = main.link.is_ready() and main._debug_hud_visible and not sequence and not behind
	main._match_hud.visible = main.link.is_ready() and not main._debug_hud_visible and not after and not behind
	main._headline.visible = main.link.is_ready() and not sequence and not after and not behind
	# The banner carries only error lines (network, content) and the F5-F8 team
	# tell note; an error must still be read over the receipt (PT8-5).
	main._banner.visible = not behind
	# PT6-2: in the top band, just under the cash bar's block, not a fixed 180 px
	# down (that put a two-line round result over the lineup's heads on a 720p
	# window). 6 % of the screen's height on a tall screen, never over the bar.
	main._headline.offset_top = maxf(main.get_viewport().get_visible_rect().size.y * HEADLINE_TOP_SHARE,
		MatchHud.top_block_bottom() + HEADLINE_GAP)
	var ended: bool = main.link.is_ready() and truth.match_phase == SimWorld.MatchPhase.MATCH_END and not main._split_screen
	if sequence:
		ended = false
		if main._pause.is_open():
			main._set_paused(false)
	elif ended and not main._end_done:
		ended = false
	if ended:
		main._results.show_for(truth, main.level, main.link.role != MatchLink.Role.GUEST, &"", main._rosters(), main._tally,
			main.ending._receipt_seed())
		if main._pause.is_open():
			main._set_paused(false)
		main._headline.visible = false  # the panel says it; the text stays for the pilot
		main._capture_mouse(false)
	elif main._results.visible and not main._screen_hold:
		main._results.hide_panel()
		if not main._pause.is_open():
			main._capture_mouse(not main._split_screen)
	# PT15-3 (replaces PT6-11 REDO's compact bar over the receipt): no event lines
	# after the match; PT7-1 (c): nor over the lineup, whose labels sit at the bottom left too.
	main.feedback.show_lines(not after and not main._results.visible and not main._lineup.active and not behind)
	if main.link.is_ready():
		var mine: SimEntity = truth.get_entity(main._local_actor())
		main._status.text = MatchStatus.line(truth, main.level, mine)
		if main._match_hud.visible:
			# PT15-5: the connection dot, multiplayer only; the ms while Tab is held.
			main._match_hud.ping_ms = main.link.shown_ping_ms() if MatchLink.ping_shows(main.link.role) \
				else MatchHud.PING_HIDDEN
			main._match_hud.ping_detail = main._tell_overlay.big
			main._match_hud.jail_lines = jail_lines()
			main._match_hud.refresh(truth, main.level, mine, main.players[0] if not main.players.is_empty() else null,
				main.link.predicted_world().get_entity(main._local_actor()))
		main._guide.visible = not main._debug_hud_visible and not behind and not sequence and not after
		if main._guide.visible:
			main._guide.refresh(truth, mine, main.get_process_delta_time())
		main._headline.text = MatchStatus.headline(truth, main.level, main.link.role != MatchLink.Role.GUEST)
		# PA-7: a practice's raid ends in one line, then the title screen.
		if main.menus.practice_over():
			main._headline.text = Words.say(&"practice_done", "PRACTICE DONE")
	# The minimap is match HUD: not under the lobby, the results or a match that ended.
	main._tell_overlay.in_match = main.link.is_ready() and not after and not main._results.visible \
		and not behind and not sequence and truth.match_phase != SimWorld.MatchPhase.MATCH_END
	_hud.visible = main._debug_hud_visible and not behind
	main._hud_hint.visible = not main._debug_hud_visible and not behind
	if not main._debug_hud_visible:
		# PT8-5: no debug text unless F1 is on, in every build; only a guest still
		# connecting sees its line (MatchStatus.hint_text).
		main._hud_hint.text = MatchStatus.hint_text(false, main.link.role, main.link.is_ready(), _network_line())
		return
	var zone: ZoneDef = main.level.sheltered_zone()
	var lines: PackedStringArray = PackedStringArray()

	lines.append(_network_line())
	lines.append("SAFE ROOM: %s     [1]/[2] restart with the other configuration" % _describe_shelter(zone))
	# PT14-1: the match seed, so a match can be replayed with --seed=N.
	lines.append("%s   round %d   %s   seed %d" % [
		_phase_name(main.world.match_phase),
		main.world.round_number,
		"%.1fs" % SimWorld.ticks_to_seconds(main.world.phase_ticks_remaining),
		main.link.shown_seed(),
	])
	for team: TeamDef in main.level.teams:
		lines.append("%s  cash %d  rounds %d" % [
			FamilyNames.name_of(team.id), main.world.score_for(team.id), main.world.round_wins_for(team.id),
		])
		# PT5-1: who plays whom, as the lobby has it.
		lines.append("    " + ", ".join(PackedStringArray(main._roster_of(team.id))))

	lines.append("")
	for seat: int in main.players.size():
		var actor: SimEntity = main.world.get_entity(main.players[seat].actor_id)
		if actor == null:
			continue
		lines.append("P%d %s  %s%s%s" % [
			seat + 1,
			main.players[seat].device_name(),
			"HELD %.1fs" % SimWorld.ticks_to_seconds(actor.capture_ticks_remaining) if actor.is_captured else "free",
			"  carrying" if actor.is_carrying() else "",
			"  sheltered%s" % _shelter_remaining(actor) if actor.is_protected() else "",
		])

	# What each bot thinks it is doing. Behaviour that cannot be read off the
	# screen gets debugged by staring at capsules and guessing.
	if main.link.crew != null:
		for actor_id: int in main.link.crew.actor_ids():
			var bot: SimEntity = main.world.get_entity(actor_id)
			var task: BotTask = main.link.crew.director_for(actor_id).current_task()
			if bot == null:
				continue
			lines.append("BOT %s  %s  %s%s" % [
				FamilyNames.name_of(bot.team),
				BotCrew.Seat.keys()[main.link.crew.seat_of(actor_id)],
				BotTask.Kind.keys()[task.kind],
				"  carrying" if bot.is_carrying() else "",
			])

	# Where the camera IS, not where it should be. A blank window has several
	# causes that look identical from the outside - no camera in the viewport, a
	# rig stranded at the origin, a near plane swallowing the level - and this
	# line separates the ones about position from the ones that are not.
	lines.append("")
	for seat: int in main._cameras.size():
		lines.append("cam%d %s  near %.0f far %.0f" % [
			seat + 1,
			main._cameras[seat].world_position().round(),
			main._cameras[seat].camera.near,
			main._cameras[seat].camera.far,
		])

	lines.append("")
	lines.append("move WASD / left stick    look mouse / right stick")
	lines.append("jump SPACE or A    crouch SHIFT or LS (hold)")
	lines.append("seize / free ally E or B    grab-drop LMB / X    throw RMB / RB")
	lines.append("[F1] hide this    [F4] bot paths %s" % ("on" if main._show_paths else "off"))
	lines.append("team tell: %s    [F5] marker  [F6] minimap  [F7] wristband  [F8] kid swap"
		% TeamTell.current().describe())
	lines.append("[F10] leave to menu    [F2] split-screen debug    [F3] bots %s    [F12] save a frame    [Esc] release mouse"
		% ("on" if main._bots_enabled else "off"))
	if main._split_screen and Input.get_connected_joypads().size() < 2:
		lines.append("!! split-screen wants two pads - both seats are on one")
	_hud.text = "\n".join(lines)

## Which end of the match this window is, and what a second machine needs.
##
## The code is on screen because that is where somebody reads it from. Anything
## that makes a player go and find it is friction the invite path exists to
## remove, and the fallback should not be worse than it has to be.
func _network_line() -> String:
	match main.link.role:
		MatchLink.Role.HOST:
			return "HOSTING   code %s   %d connected   tick %d   late inputs %d   repeats %d" % [
				main.link.session_code(), main.link.transport.peers().size(), main.world.tick,
				main.link.net_stats.late_inputs, main.link.net_stats.duplicate_inputs,
			]
		MatchLink.Role.GUEST:
			if not main.link.is_ready():
				return "CONNECTING to the host...   [F10] cancel"
			var waiting: String = "  REACHING..." if not main.link.awaiting().is_empty() else ""
			return "JOINED   confirmed %d   predicting %+d   remote -%d ticks%s\n  net %s" % [
				main.link.outcome_world().tick,
				main.link.predicted_world().tick - main.link.outcome_world().tick,
				main.level.tuning.interpolation_delay_ticks,
				waiting,
				main.link.net_stats.describe(),
			]
	return "LOCAL   one machine, no network"

func _describe_shelter(zone: ZoneDef) -> String:
	if zone == null or not zone.grants_safety():
		return "none"
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%.1fs" % zone.safe_duration_seconds if zone.safety_is_timed() else "no timer")
	if zone.safe_ends_on_pickup:
		parts.append("ends on pickup")
	return " + ".join(parts)

func _shelter_remaining(actor: SimEntity) -> String:
	if actor.safe_ticks_remaining == SimEntity.SAFE_UNLIMITED:
		return ""
	return " %.1fs" % SimWorld.ticks_to_seconds(actor.safe_ticks_remaining)

func _phase_name(phase: SimWorld.MatchPhase) -> String:
	return SimWorld.MatchPhase.keys()[phase]
