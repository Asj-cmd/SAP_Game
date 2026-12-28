class_name CapturePosing
extends RefCounted
## Debug frame captures for GameMain (moved out of it in PA-4, unchanged): reads the
## `--capture*` arguments, stages and poses screens, shoots the chase and follow
## views, presses keys later. Never runs in a normal game.

## The game scene; the state shared with the rest of the match lives there.
var main: GameMain = null

func _init(game: GameMain) -> void:
	main = game

## `--capture-lineup=0.8,2.5,5` (PT6-9, debug): frames of the round-start lineup
## at those seconds into raid 1's countdown, saved as `<--lineup-path>` with _1,
## _2... before the extension; quits after the last. Not a FrameCapture: that one
## hides the lineup on purpose.
var _lineup_shots: Array[float] = []
var _lineup_shot_path: String = ""
var _lineup_shot_count: int = 0

func _arm_lineup_capture() -> void:
	var times: String = main._argument("--capture-lineup=", "")
	if times == "":
		return
	for part: String in times.split(","):
		_lineup_shots.append(float(part))
	_lineup_shot_path = main._argument("--lineup-path=", "user://lineup.png")

func _take_lineup_shots(elapsed: float) -> void:
	if _lineup_shots.is_empty() or elapsed < _lineup_shots[0]:
		return
	_lineup_shots.pop_front()
	_lineup_shot_count += 1
	var path: String = "%s_%d.%s" % [_lineup_shot_path.get_basename(), _lineup_shot_count,
		_lineup_shot_path.get_extension()]
	await _capture_frame(path)
	if _lineup_shots.is_empty():
		main.get_tree().quit()

## `--capture-play-start=<path>` (PT28-3, debug): the player's own view in the first
## frame after raid 1's lineup, then quits.
func _shoot_play_start() -> void:
	var path: String = main._argument("--capture-play-start=", "")
	if path == "":
		return
	await _capture_frame(path)
	main.get_tree().quit()

## Honours `--capture` on the command line: wait, save a PNG, exit.
##
## An unattended run that can produce a frame is the only way a claim about
## what the game LOOKS like gets checked. See FrameCapture.
func _arm_capture() -> void:
	var request: FrameCapture = FrameCapture.from_command_line(OS.get_cmdline_user_args())
	if not request.requested:
		return
	# A capture shoots what it asked for, never the round-start lineup (PT4-2).
	main._capture_requested = true
	_capture_stats = request.stats
	_capture_timing = request.timing_frames
	await main.get_tree().create_timer(request.delay).timeout
	if request.clean:
		# The menu is its own layer and stays: a clean shot of the menu is still
		# a shot of the menu. Only the in-game text goes.
		main._text_layer.visible = false
		# The team tell's marker and minimap are HUD, kept only when asked for.
		main._tell_layer.visible = request.hud
		await main.get_tree().process_frame
	if request.paths:
		main._show_paths = true
		main.drawing._draw_paths()
		await main.get_tree().process_frame
	var stage: String = main._argument("--capture-stage=", "")
	if stage != "":
		_stage_capture(stage)
		# Long enough for the drawn bodies to follow (a seized one into its pen).
		await main.get_tree().create_timer(1.0).timeout
	main._capture_map = OS.get_cmdline_user_args().has("--capture-map")
	if main._capture_map:
		await main.get_tree().process_frame
	if request.screen != "":
		await _pose_screen(request.screen)
	if OS.get_cmdline_user_args().has("--capture-no-menu") and main._menu != null:
		# PT22-4: the menu's world without its buttons, to compare with a match.
		main._menu.visible = false
		await main.get_tree().process_frame
	for i: int in request.figures.size():
		var spot: Vector4 = request.figures[i]
		# The fifth field is a model path, or a family member's id (P2-1).
		var model: PackedScene = null
		var named: String = request.figure_models[i]
		var who: FamilyMember = null
		# Or "team_b:2": that team's roster slot, drawn as a live body of it would
		# be (family member, kid swap, wristband) and shown by the team tell.
		var team: StringName = &"team_a"
		var slot: int = 0
		var as_body: bool = named.begins_with("team_") and named.contains(":")
		if as_body:
			team = StringName(named.get_slice(":", 0))
			slot = int(named.get_slice(":", 1))
		elif named.begins_with("team_") and named.contains("/"):
			# "team_b/elder_boy": that member in that family's outfit colours.
			team = StringName(named.get_slice("/", 0))
			who = ArtTheme.current().member(StringName(named.get_slice("/", 1)))
			if who == null:
				push_error("frame capture: no family member %s" % named)
		elif named.begins_with("res://"):
			if ResourceLoader.exists(named):
				model = load(named) as PackedScene
		elif named != "":
			who = ArtTheme.current().member(StringName(named))
			if who == null:
				push_error("frame capture: no family member %s" % named)
		var posed: Node3D = main.drawing._figure_instance(team, model, slot, who)
		if posed == null:
			push_error("frame capture: no figure model to stand at %s" % spot)
			break
		if as_body:
			var shown: TeamTellOverlay.Body = TeamTellOverlay.Body.new()
			shown.feet = Vector3(spot.x, spot.y, spot.z)
			shown.height = float(posed.get_meta(&"drawn_height", GameMain.ACTOR_HEIGHT))
			shown.team = team
			main._tell_extras.append(shown)
		posed.position = Vector3(spot.x, spot.y, spot.z)
		posed.rotation = Vector3(0.0, deg_to_rad(spot.w), 0.0)
		main.add_child(posed)
		posed.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_radius
			* float(posed.get_meta(&"drawn_height", GameMain.ACTOR_HEIGHT)) / GameMain.ACTOR_HEIGHT)
		main._shadow_extras.append(posed)
		var clip: String = request.figure_clips[i]
		if clip != "":
			# The holder's one child is the shaped model (_figure_instance).
			var art: Node3D = posed.get_child(0) as Node3D
			var at: int = clip.find("@")
			var clip_name: String = clip if at < 0 else clip.substr(0, at)
			var seconds: float = 0.0 if at < 0 else float(clip.substr(at + 1))
			if not FigureAnimation.pose(art, StringName(clip_name), seconds):
				push_error("frame capture: no figure clip %s" % clip_name)
			elif clip_name.begins_with("carry_"):
				main.drawing._capture_carry(posed, art)
	for i: int in request.props.size():
		var spot: Vector4 = request.props[i]
		var prop: Node3D = ArtTheme.current().prop_instance(request.prop_models[i])
		if prop == null:
			push_error("frame capture: no prop model at %s" % request.prop_models[i])
			continue
		prop.position = Vector3(spot.x, spot.y, spot.z)
		prop.rotation = Vector3(0.0, deg_to_rad(spot.w), 0.0)
		main.add_child(prop)
		if request.prop_models[i] == GameMain.CASH_MODEL:
			# A bundle stood for a shot (the cash-at-30-m views) is dressed and
			# shadowed like a loose one in play.
			ArtTheme.current().dress(prop, ArtTheme.current().cash)
			prop.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_bundle_radius)
			main._shadow_extras.append(prop)
	var board: PackedFloat64Array = main._argument("--capture-materials=", "").split_floats(",")
	if board.size() == 3:
		main.add_child(material_board(Vector3(board[0], board[1], board[2])))
		await main.get_tree().process_frame
	if not request.figures.is_empty() or not request.props.is_empty():
		await main.get_tree().process_frame
		# PT19-3: `--capture-figure-wait=s` lets what reacts to a stand-in (a door
		# swinging open) move that long before the shot.
		var figure_wait: float = float(main._argument("--capture-figure-wait=", "0"))
		if figure_wait > 0.0:
			await main.get_tree().create_timer(figure_wait).timeout
	if request.crouch:
		# Through Input, like the grab below: the same key LocalPlayerInput
		# polls, so the frame shows a real crouch rather than a posed mesh.
		var duck: InputEventKey = InputEventKey.new()
		duck.keycode = KEY_SHIFT
		duck.physical_keycode = KEY_SHIFT  # PT13-6: input reads physical keys
		duck.pressed = true
		Input.parse_input_event(duck)
		# Long enough for the eased capsule to finish shrinking.
		await main.get_tree().create_timer(0.6).timeout
	if request.grab:
		# Through Input, not around it: the same key LocalPlayerInput polls, so
		# the frame shows the real path rather than a state posed for a photo.
		# Grab is the left mouse button (it was Q once; this pressed Q long after).
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		Input.parse_input_event(press)
		await main.get_tree().process_frame
		await main.get_tree().process_frame
	if request.follow != "":
		await _capture_follow(request)
	elif request.shot_count() == 0:
		await _capture_frame(request.path)
	else:
		if not request.eyes.is_empty():
			await _capture_from(request)
		if not request.chase_feet.is_empty():
			await _capture_chase(request)
	if OS.get_cmdline_user_args().has("--geometry-dump"):
		_dump_geometry()
	if request.quit_after:
		main.get_tree().quit()

## PT24-2: `--capture-materials=x,y,z` lays the material library out as a
## sample board, its near-left corner (seen from -z) at that point: per
## material, in `MaterialLibrary.names()` order, an upright 100 x 100 tile
## facing -z with a 40-unit sphere at its right and its name on the slab in
## front, six to a row (going -x, left to right from -z), rows going away
## (+z), on a plain mid-grey slab. Every piece wears the world-triplanar
## material, so a tile shows the grain at the size a wall does. Shot from -z,
## the tiles face away from the match's sun (lit by the sky, as a wall in shade
## or a room), the spheres show both. Presentation only.
const BOARD_COLUMNS: int = 6
const BOARD_CELL: Vector2 = Vector2(170.0, 190.0)

static func material_board(corner: Vector3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MaterialBoard"
	var names: Array[StringName] = MaterialLibrary.names()
	var rows: int = ceili(float(names.size()) / BOARD_COLUMNS)
	var slab: MeshInstance3D = MeshInstance3D.new()
	var slab_mesh: BoxMesh = BoxMesh.new()
	slab_mesh.size = Vector3(BOARD_COLUMNS * BOARD_CELL.x + 40.0, 4.0, rows * BOARD_CELL.y + 40.0)
	var grey: StandardMaterial3D = StandardMaterial3D.new()
	grey.albedo_color = Color(0.42, 0.42, 0.42)
	grey.roughness = 1.0
	slab_mesh.material = grey
	slab.mesh = slab_mesh
	slab.position = corner + Vector3(20.0 - slab_mesh.size.x * 0.5, -2.0, slab_mesh.size.z * 0.5 - 60.0)
	root.add_child(slab)
	for i: int in names.size():
		var name: StringName = names[i]
		var material: StandardMaterial3D = MaterialLibrary.material(name, true)
		var cell: Vector3 = corner + Vector3(-(i % BOARD_COLUMNS) * BOARD_CELL.x, 0.0,
			floorf(float(i) / BOARD_COLUMNS) * BOARD_CELL.y)
		var tile: MeshInstance3D = MeshInstance3D.new()
		var tile_mesh: BoxMesh = BoxMesh.new()
		tile_mesh.size = Vector3(100.0, 100.0, 2.0)
		tile.mesh = tile_mesh
		tile.material_override = material
		tile.position = cell + Vector3(-50.0, 50.0, 0.0)
		root.add_child(tile)
		var ball: MeshInstance3D = MeshInstance3D.new()
		var ball_mesh: SphereMesh = SphereMesh.new()
		ball_mesh.radius = 20.0
		ball_mesh.height = 40.0
		ball.mesh = ball_mesh
		ball.material_override = material
		ball.position = cell + Vector3(-130.0, 20.0, -20.0)
		root.add_child(ball)
		var label: Label3D = Label3D.new()
		label.text = String(name)
		label.font_size = 140
		label.pixel_size = 0.1
		label.outline_size = 24
		label.modulate = Color.WHITE
		# Flat on the slab, read from -z: face up, then turned to face the camera.
		label.rotation = Vector3(-PI * 0.5, PI, 0.0)
		label.position = cell + Vector3(-50.0, 0.5, -25.0)
		label.shaded = false
		root.add_child(label)
	return root

## PT22-4: `--geometry-dump` prints every drawn part under GameMain's geometry by
## name (trailing digits dropped) with its count, then the ones the current
## camera's distance hides (visibility range). Run it on the menu and in a match
## and diff the two lists.
func _dump_geometry() -> void:
	if main._geometry == null:
		print("geometry: none built")
		return
	var camera: Camera3D = main.get_viewport().get_camera_3d()
	var counts: Dictionary[String, int] = {}
	var hidden: Dictionary[String, int] = {}
	for node: Node in main._geometry.find_children("*", "GeometryInstance3D", true, false):
		var shown: GeometryInstance3D = node as GeometryInstance3D
		var key: String = "%s/%s" % [shown.get_parent().name.rstrip("0123456789_"),
			String(shown.name).rstrip("0123456789_")]
		counts[key] = counts.get(key, 0) + 1
		if camera != null and shown.is_visible_in_tree():
			var far: float = camera.global_position.distance_to(shown.global_transform * shown.get_aabb().get_center())
			if (shown.visibility_range_end > 0.0 and far > shown.visibility_range_end) \
					or far < shown.visibility_range_begin:
				hidden[key] = hidden.get(key, 0) + 1
	var keys: Array[String] = counts.keys()
	keys.sort()
	for key: String in keys:
		print("geometry: %s x%d" % [key, counts[key]])
	var gone: Array[String] = hidden.keys()
	gone.sort()
	for key: String in gone:
		print("geometry hidden by distance: %s x%d" % [key, hidden[key]])
	_dump_drawn(camera if camera != null else main._cameras[0].camera)
	print("geometry: %d kinds, %d parts" % [keys.size(), main._geometry.find_children("*",
		"GeometryInstance3D", true, false).size()])

## PT30-2: what the camera's view draws, heaviest first: triangles, surfaces (draw
## calls) and nodes by name, over the whole scene (bodies too), shadows not counted.
## Full detail: a part drawn from its coarser levels far off counts more here than it costs.
func _dump_drawn(camera: Camera3D) -> void:
	if camera == null:
		return
	var planes: Array[Plane] = camera.get_frustum()
	var cost: Dictionary[String, Vector3i] = {}
	for node: Node in main.get_tree().root.find_children("*", "VisualInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		var many: MultiMeshInstance3D = node as MultiMeshInstance3D
		var mesh: Mesh = view.mesh if view != null else many.multimesh.mesh if many != null and many.multimesh != null else null
		if mesh == null or not (node as Node3D).is_visible_in_tree():
			continue
		var shown: GeometryInstance3D = node as GeometryInstance3D
		var box: AABB = shown.global_transform * shown.get_aabb()
		var far: float = camera.global_position.distance_to(box.get_center())
		if shown.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
				or shown.visibility_range_end > 0.0 and far > shown.visibility_range_end or far < shown.visibility_range_begin:
			continue
		var out: bool = false
		for plane: Plane in planes:
			out = out or plane.is_point_over(box.get_support(-plane.normal))
		if out:
			continue
		var triangles: int = 0
		for surface: int in mesh.get_surface_count():
			var each: ArrayMesh = mesh as ArrayMesh
			var corners: int = 0 if each == null else maxi(each.surface_get_array_index_len(surface), 0)
			triangles += (corners if corners > 0 or each == null else each.surface_get_array_len(surface)) / 3
		if many != null:
			triangles *= many.multimesh.instance_count
		var key: String = "%s/%s" % [String(shown.get_parent().name).rstrip("0123456789_"), String(shown.name).rstrip("0123456789_")]
		cost[key] = cost.get(key, Vector3i.ZERO) + Vector3i(triangles, mesh.get_surface_count(), 1)
	var keys: Array[String] = cost.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return cost[a].x > cost[b].x)
	for key: String in keys:
		print("geometry drawn: %7d triangles %4d calls  %s x%d" % [cost[key].x, cost[key].y, key, cost[key].z])

## `--capture-stage=jail:team_a:1,carry:team_b:0` (PT6-8). Debug, solo capture
## runs only, never in play: seizes that roster slot into its jail through
## CaptureSystem's own seize (any opponent as the captor), or hands it a loose
## bundle of the other family the way a pick-up does, so a frame can show the
## family strip and the edge arrows for those states. What follows (release,
## running home) is the ordinary match.
func _stage_capture(spec: String) -> void:
	if main.link == null or main.link.role != MatchLink.Role.LOCAL:
		push_error("frame capture: --capture-stage works in a solo match only")
		return
	var truth: SimWorld = main.link.outcome_world()
	var capture: CaptureSystem = null
	for system: SimSystem in truth.systems:
		if system is CaptureSystem:
			capture = system as CaptureSystem
	for part: String in spec.split(","):
		var bits: PackedStringArray = part.split(":")
		if bits.size() != 3:
			push_error("frame capture: --capture-stage wants jail|carry:team:slot, got %s" % part)
			continue
		var target: SimEntity = null
		var other: SimEntity = null
		for entity_id: int in truth.actor_ids():
			var each: SimEntity = truth.get_entity(entity_id)
			if each.team == StringName(bits[1]) and each.slot == int(bits[2]):
				target = each
			elif each.team != StringName(bits[1]) and other == null:
				other = each
		if target == null or other == null or target.is_captured:
			push_error("frame capture: no free body %s:%s to stage" % [bits[1], bits[2]])
			continue
		if bits[0] == "jail" and capture != null:
			capture._seize(truth, other, target)
		elif bits[0] == "carry" and not target.is_carrying():
			for entity_id: int in truth.sorted_entity_ids():
				var bundle: SimEntity = truth.get_entity(entity_id)
				if bundle.is_carriable() and not bundle.is_held() and bundle.team == other.team:
					target.carrying_id = bundle.id
					bundle.carried_by = target.id
					bundle.in_flight = false
					bundle.position = target.position
					break

func _pose_screen(screen: String) -> void:
	match screen:
		"settings":
			main._menu.show_settings()
		"setup":
			main._menu.show_setup()
		"multi":
			main._menu.show_multi()
		"join":
			main._menu.show_join()
		"join_unreachable":
			# PT16-5: the Join card after a failed join, for layout_check.
			main._menu.show_join_problem(MainMenu.join_problem(MatchLink.UNREACHABLE), "05ZG-0001-W5FG")
		"howto":
			main._menu.show_howto()
		"credits":
			main._menu.show_credits()
		"pause":
			main._set_paused(true)
		"lobby":
			if main.level != null:
				main._lobby.open("05ZG-0001-W5FG", main._team_size)
		"results":
			if main.world != null and main.level != null:
				main._screen_hold = true
				# PT12-3: a mid-match world has no ended raid, so the capture prints
				# four sample raid lines (raid 2 drawn and replayed); `--capture-results-at=<s>` holds the
				# printing timeline that far in, otherwise the finished screen.
				var a: StringName = main.level.teams[0].id
				var b: StringName = main.level.teams[1].id if main.level.teams.size() > 1 else a
				# PT20-3: `--capture-raids=N` (2 by default, as in the user's layout; 3 adds
				# one lost raid; 4 the old set with a drawn raid replayed),
				# `--capture-family-name=<typed>` names the first family (cut to the
				# lobby's length, as typing it would be), `--capture-served-by=<name>`.
				var tps: int = SimWorld.TICKS_PER_SECOND
				var raid_sets: Dictionary = {
					2: [{&"raid": 1, &"winner": a, &"margin": 7, &"banked": {a: 7, b: 0}, &"ticks": 69 * tps},
						{&"raid": 2, &"winner": a, &"margin": 7, &"banked": {a: 7, b: 0}, &"ticks": 58 * tps}],
					3: [{&"raid": 1, &"winner": a, &"margin": 2, &"banked": {a: 5, b: 3}, &"ticks": 152 * tps},
						{&"raid": 2, &"winner": b, &"margin": 1, &"banked": {a: 3, b: 4}, &"ticks": 171 * tps},
						{&"raid": 3, &"winner": a, &"margin": 4, &"banked": {a: 6, b: 2}, &"ticks": 98 * tps}],
					# PT19-8: each with its playing time (a draw runs the full 3:00).
					4: [{&"raid": 1, &"winner": a, &"margin": 2, &"banked": {a: 5, b: 3}, &"ticks": 152 * tps},
						{&"raid": 2, &"winner": &"", &"margin": 0, &"banked": {a: 4, b: 4}, &"ticks": 180 * tps},
						{&"raid": 2, &"winner": b, &"margin": 1, &"banked": {a: 3, b: 4}, &"ticks": 171 * tps},
						{&"raid": 3, &"winner": a, &"margin": 4, &"banked": {a: 6, b: 2}, &"ticks": 98 * tps}],
				}
				var raid_count: int = clampi(int(main._argument("--capture-raids=", "2")), 2, 4)
				var picked: Array[Dictionary] = []
				picked.assign(raid_sets[raid_count])
				main._results.capture_raids = picked
				var typed_family: String = main._argument("--capture-family-name=", "")
				if typed_family != "":
					FamilyNames.set_typed(a, typed_family)
				# PT15-4: sample counts per seat (both families' in seat order) so the
				# table, the MVP and the record line are full.
				var sample := func(busts: int, caught: int, rescues: int, stashed: int, jail_s: int,
						dropped: int, getaway_s: float) -> Dictionary:
					return {&"busts": busts, &"caught": caught, &"rescues": rescues, &"stashed": stashed,
						&"jail_ticks": jail_s * SimWorld.TICKS_PER_SECOND, &"dropped_busted": dropped,
						&"best_getaway_ticks": roundi(getaway_s * SimWorld.TICKS_PER_SECOND)}
				var per_team: int = maxi(1, main.world.actor_ids().size() / maxi(1, main.level.teams.size()))
				var family_a: Array[Dictionary] = [sample.call(2, 1, 1, 3, 41, 0, 0.0),
					sample.call(1, 2, 0, 4, 75, 2, 9.4), sample.call(0, 1, 2, 1, 20, 0, 0.0),
					sample.call(1, 0, 0, 1, 0, 0, 0.0)]
				var family_b: Array[Dictionary] = [sample.call(3, 1, 0, 2, 30, 0, 12.0),
					sample.call(1, 2, 1, 3, 95, 3, 0.0), sample.call(0, 1, 0, 1, 18, 0, 0.0),
					sample.call(0, 0, 1, 0, 0, 0, 0.0)]
				var seats: Array[Dictionary] = []
				seats.append_array(family_a.slice(0, per_team))
				seats.append_array(family_b.slice(0, per_team))
				main._results.capture_stats = seats
				# PT17-7: `--capture-end-view=lose` makes the other family the winner.
				var won: StringName = b if main._argument("--capture-end-view=", "win") == "lose" else a
				main._results.show_for(main.world, main.level, true, won, main._rosters(), main._tally, main.ending._receipt_seed())
				var at: float = float(main._argument("--capture-results-at=", "-1"))
				if at >= 0.0:
					main._results.freeze_at(at)
				else:
					main._results.skip()
		"end":
			# The end sequence (PT2-7) over a mid-match world, from this seat's
			# view: `--capture-end-view=win` (default) makes its family the winner,
			# `lose` the other one; the shot is `--capture-end-at=` s in (1.0).
			var own: SimEntity = main.world.get_entity(main._local_actor()) if main.world != null else null
			if own != null and main.level != null:
				var losing: bool = main._argument("--capture-end-view=", "win") == "lose"
				for team: TeamDef in main.level.teams:
					if (team.id == own.team) != losing:
						main._end_forced = team.id
				main._screen_hold = true
				# PT14-3: `--capture-end-eye=x,y,z --capture-end-look=x,y,z` (set frame).
				var eye: PackedFloat64Array = main._argument("--capture-end-eye=", "").split_floats(",")
				var look: PackedFloat64Array = main._argument("--capture-end-look=", "").split_floats(",")
				if eye.size() == 3 and look.size() == 3:
					EndSequence.capture_eye = Vector3(eye[0], eye[1], eye[2])
					EndSequence.capture_look = Vector3(look[0], look[1], look[2])
				# PT17-1: `--capture-go-fullscreen` switches the window to fullscreen now,
				# after the match's screens were built at the window's first size (as a
				# player's saved Fullscreen or the Settings switch does).
				if OS.get_cmdline_user_args().has("--capture-go-fullscreen"):
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				await main.get_tree().create_timer(float(main._argument("--capture-end-at=", "1.0"))).timeout
				return
	await main.get_tree().create_timer(0.5).timeout

## One shot per viewpoint, through the ordinary render path.
##
## The camera is added to the SAME SubViewport the chase camera lives in and
## made current, rather than rendering a private view: the whole point of a
## capture is what a player would see, and the failures worth catching live
## between a correct scene and the window (FrameCapture). A separate viewport
## would render past all of them.
func _capture_from(request: FrameCapture) -> void:
	var host: Viewport = main._active_camera().get_viewport() if main._active_camera() != null else null
	if host == null and request.screen == "menu":
		# PT22-4: on the menu (no seats) the camera goes in the root viewport.
		host = main.get_viewport()
	if host == null:
		push_error("frame capture: no viewport to place a camera in")
		return
	var eye: Camera3D = Camera3D.new()
	eye.near = ChaseCamera.NEAR_PLANE
	eye.far = ChaseCamera.FAR_PLANE
	# PT22-4: `--capture-fov=deg` matches another camera (the menu's is 40).
	eye.fov = float(main._argument("--capture-fov=", str(eye.fov)))
	host.add_child(eye)
	main._capture_camera = eye
	eye.current = true

	for i: int in request.eyes.size():
		eye.global_position = request.eyes[i]
		var target: Vector3 = request.looks[i]
		var direction: Vector3 = target - eye.global_position
		if direction.length_squared() < 1.0:
			direction = Vector3(0.0, 0.0, -1.0)
		# look_at cannot resolve a straight-down gaze against a straight-up
		# reference, which is exactly what an overhead shot of a floor asks for.
		var up: Vector3 = Vector3.UP
		if absf(direction.normalized().dot(Vector3.UP)) > 0.999:
			up = Vector3.FORWARD
		eye.look_at(eye.global_position + direction, up)
		await main.get_tree().process_frame
		await _capture_frame(request.path_for(i))

	main._capture_camera = null
	eye.queue_free()

## One shot per chase pose: a stand-in body at the feet position, the seat's own
## chase rig behind it, photographed through the ordinary seat camera.
##
## The stand-in is drawn, never simulated - the match goes on around it - and
## the rig stops following the seat's real body while the poses are taken.
func _capture_chase(request: FrameCapture) -> void:
	if main._cameras.is_empty():
		push_error("frame capture: no chase camera to pose")
		return
	var chase: ChaseCamera = main._cameras[0]
	var stand_in: Node3D = _stand_in(request.chase_member)
	main.add_child(stand_in)
	main._shadow_extras.append(stand_in)
	main._posing_chase = true
	for i: int in request.chase_feet.size():
		var feet: Vector3 = request.chase_feet[i]
		var yaw: float = FrameCapture.yaw_toward(feet, request.chase_facing[i])
		stand_in.position = feet
		# The body faces where the camera looks, as it does in play.
		stand_in.rotation = Vector3(0.0, yaw + PI, 0.0)
		# The minimap shows the stand-in as this seat's body (PT5-2 frames).
		main._posing_feet = feet
		main._posing_yaw = yaw + PI
		chase.reset()
		chase.follow(feet, 0.0)
		chase.pose(yaw, request.chase_pitch[i])
		# The spring arm settles in the physics step, and anything that reacts
		# to where the camera ended up reacts in the frame after that.
		for settle: int in 3:
			await main.get_tree().physics_frame
		# The same fade play applies to the seat's own body.
		MatchRender._set_opacity(stand_in, chase.body_opacity())
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		await _capture_frame(request.path_for(request.eyes.size() + i))
		print("  chase arm %.0f, body opacity %.2f" % [
			chase.world_position().distance_to(feet + Vector3(0.0, ChaseCamera.PIVOT_HEIGHT, 0.0)),
			chase.body_opacity()])
	main._posing_chase = false
	stand_in.queue_free()

## Watches one live body (FrameCapture.follow, P2-3): a free camera beside it,
## re-placed every shot, `follow_count` shots `follow_every` seconds apart,
## shrunk into one contact sheet, four across. Prints what each cell shows (the
## clip its FigureAnimator was playing, and the state it was drawn from), so the
## sheet can be checked against the driver. The match plays on untouched.
func _capture_follow(request: FrameCapture) -> void:
	var parts: PackedStringArray = request.follow.split(":")
	var team: StringName = StringName(parts[0])
	var slot: int = int(parts[1]) if parts.size() > 1 else 0
	var target: int = SimEntity.NO_ENTITY
	if team == &"on":
		# on:<one-shot>: wait for the next throw / grab / seize / free and follow
		# whoever does it (bot matches drift between windowed runs, so a fixed
		# time catches a different moment each run).
		var what: StringName = StringName(parts[1]) if parts.size() > 1 else &"throw"
		# on:<one-shot>:me waits for YOUR body to fire it (with --pilot=carry).
		var only_mine: bool = parts.size() > 2 and parts[2] == "me"
		main._anim_fired.clear()
		var waited: float = 0.0
		while waited < 300.0:
			if main._anim_fired.has(what) and (not only_mine or main._anim_fired[what] == main._local_actor()):
				break
			await main.get_tree().process_frame
			waited += main.get_process_delta_time()
		target = main._anim_fired.get(what, SimEntity.NO_ENTITY)
		if only_mine and target != main._local_actor():
			target = SimEntity.NO_ENTITY
	elif request.follow == "me":
		# PT16-3: this machine's own body, whichever seat it was given (a guest).
		target = main._local_actor()
	for entity_id: int in main.world.sorted_entity_ids():
		var entity: SimEntity = main.world.entities[entity_id]
		if entity.is_actor() and entity.team == team and entity.slot == slot:
			target = entity_id
	var host: Viewport = main._active_camera().get_viewport() if main._active_camera() != null else null
	if target == SimEntity.NO_ENTITY or host == null:
		push_error("frame capture: nobody at %s to follow" % request.follow)
		return
	var eye: Camera3D = Camera3D.new()
	eye.near = ChaseCamera.NEAR_PLANE
	eye.far = ChaseCamera.FAR_PLANE
	eye.fov = 50.0
	host.add_child(eye)
	main._capture_camera = eye
	eye.current = true
	var cells: Array[Image] = []
	const CELL: Vector2i = Vector2i(480, 270)
	# View "bundle" (P4-5): the camera watches the bundle the body carries, and
	# keeps watching it once let go, from a side fixed at the first shot.
	var bundle_id: int = SimEntity.NO_ENTITY
	var bundle_side: Vector3 = Vector3.ZERO
	for i: int in request.presses.size():
		if request.presses[i] == "LMB" or request.presses[i] == "RMB":
			_click_later(MOUSE_BUTTON_LEFT if request.presses[i] == "LMB" else MOUSE_BUTTON_RIGHT,
				request.press_at[i])
			continue
		_press_later(OS.find_keycode_from_string(request.presses[i]),
			request.press_at[i], request.press_hold[i])
	for shot: int in request.follow_count:
		if shot > 0:
			await main.get_tree().create_timer(request.follow_every).timeout
		var view: MeshInstance3D = main._actor_views.get(target, null)
		if view == null:
			break
		var facing: float = main._facings.get(target, 0.0)
		var ahead: Vector3 = Vector3(sin(facing), 0.0, cos(facing))
		var left: Vector3 = Vector3(ahead.z, 0.0, -ahead.x)
		var away: Vector3 = left
		var rise: float = 40.0
		match request.follow_view:
			"front":
				away = ahead
			"back":
				away = -ahead
				rise = 160.0
			"above":
				# Down into an open-topped space (the jail pen): 60 degrees up,
				# from the body's left, `distance` from its middle.
				away = left * 0.5
				rise = request.follow_distance * 0.87
		var middle: Vector3 = view.position
		if request.follow_view.begins_with("bundle"):
			var carrier: SimEntity = main.link.outcome_world().get_entity(target)
			if carrier != null and carrier.is_carrying():
				bundle_id = carrier.carrying_id
			elif bundle_id == SimEntity.NO_ENTITY and carrier != null:
				# Followed from a throw (on:throw): the bundle already flying
				# nearest the thrower.
				var nearest: float = INF
				for cash_id: int in main.link.outcome_world().sorted_entity_ids():
					var cash: SimEntity = main.link.outcome_world().entities[cash_id]
					if cash.is_carriable() and cash.in_flight \
							and cash.position.distance_to(carrier.position) < nearest:
						nearest = cash.position.distance_to(carrier.position)
						bundle_id = cash_id
			if bundle_side == Vector3.ZERO:
				# "bundle_r": from the body's right instead.
				bundle_side = -left if request.follow_view == "bundle_r" else left
			away = bundle_side
			rise = 60.0
			if main._actor_views.has(bundle_id):
				middle = main._actor_views[bundle_id].position
		eye.global_position = middle + away * request.follow_distance + Vector3(0.0, rise, 0.0)
		eye.look_at(middle, Vector3.UP)
		await main.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = main.get_viewport().get_texture().get_image()
		image.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		cells.append(image)
		var truth: SimEntity = main.link.outcome_world().get_entity(target)
		var animator: FigureAnimator = main._animators.get(target, null)
		print("  cell %d  t=%.1f  clip=%s%s%s%s  motion=%d grounded=%s stance=%d speed=%.0f vy=%.0f carrying=%s captured=%s" % [
			shot + 1, main.world.tick * SimWorld.SECONDS_PER_TICK,
			animator.clip if animator != null else &"(none)",
			" +arms" if animator != null and bool(animator.tree.get(&"parameters/action/active")) else "",
			" dip=%.1f" % animator.settle_dip() if animator != null and animator.settle_dip() > 0.0 else "",
			" hop=%.0f" % animator.hop_lift() if animator != null and animator.hop_lift() > 0.0 else "",
			truth.motion_state, truth.is_grounded, truth.stance,
			Vector2(truth.velocity.x, truth.velocity.z).length(), truth.velocity.y,
			truth.is_carrying(), truth.is_captured])
		if bundle_id != SimEntity.NO_ENTITY:
			var cash: SimEntity = main.link.outcome_world().get_entity(bundle_id)
			var drawn_base: Vector3 = main._bundle_base.get(bundle_id, Vector3.INF)
			if cash != null:
				print("        bundle %d sim=(%.1f,%.1f,%.1f) in_flight=%s held=%s drawn_base=%s" % [
					bundle_id, cash.position.x, cash.position.y, cash.position.z, cash.in_flight,
					cash.is_held(), "-" if drawn_base == Vector3.INF else "(%.1f,%.1f,%.1f)" % [
						drawn_base.x, drawn_base.y, drawn_base.z]])
	main._capture_camera = null
	eye.queue_free()
	if target == main._local_actor():
		# Your own body: one more frame, through the seat's own chase camera
		# (what the player sees at the end of the sheet), as <path>_chase.png.
		await main.get_tree().process_frame
		await _capture_frame("%s_chase.png" % request.path.get_basename())
	if cells.is_empty():
		return
	var across: int = 4
	var down: int = ceili(float(cells.size()) / across)
	var sheet: Image = Image.create(CELL.x * across, CELL.y * down, false, cells[0].get_format())
	for i: int in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL),
			Vector2i((i % across) * CELL.x, (i / across) * CELL.y))
	var to_path: String = "%s_sheet.png" % request.path.get_basename()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to_path.get_base_dir()))
	if sheet.save_png(to_path) == OK:
		print("frame capture: %s" % ProjectSettings.globalize_path(to_path))

## Presses `key` after `at` seconds and lets go `hold` seconds later (at least a
## frame), through Input like the other injected captures. Not awaited: a follow
## keeps shooting while it runs.
func _press_later(key: Key, at: float, hold: float) -> void:
	if key == KEY_NONE:
		push_error("frame capture: unknown key for --capture-press")
		return
	if at > 0.0:
		await main.get_tree().create_timer(at).timeout
	var down: InputEventKey = InputEventKey.new()
	down.keycode = key
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	if hold > 0.0:
		await main.get_tree().create_timer(hold).timeout
	else:
		await main.get_tree().process_frame
		await main.get_tree().process_frame
	var up: InputEventKey = down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)

## Clicks `button` after `at` seconds (`--capture-press=RMB@1.5`: throw, LMB:
## grab / drop), held three frames like the pilot's click.
func _click_later(button: MouseButton, at: float) -> void:
	if at > 0.0:
		await main.get_tree().create_timer(at).timeout
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		for frame: int in 3:
			await main.get_tree().process_frame

## A team_a body for chase shots: the model when it has been built, else the
## capsule the game falls back to. Origin at the feet either way. `member_id`
## (capture only, PT9-5) draws it as that theme member instead of slot 0's.
func _stand_in(member_id: String = "") -> Node3D:
	var root: Node3D = Node3D.new()
	var who: FamilyMember = ArtTheme.current().member(StringName(member_id)) if member_id != "" else null
	var art: Node3D = main.drawing._figure_instance(&"team_a", null, 0, who)
	if art != null:
		root.add_child(art)
		return root
	var look: StandardMaterial3D = ArtTheme.current().figure_material(&"team_a")
	var body: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = main.level.tuning.actor_radius
	capsule.height = GameMain.ACTOR_HEIGHT
	body.mesh = capsule
	body.position = Vector3(0.0, GameMain.ACTOR_HEIGHT * 0.5, 0.0)
	body.material_override = look
	root.add_child(body)
	return root

func _capture_frame(to_path: String) -> void:
	# The texture only holds a finished frame after the draw, not after the
	# _process that queued it.
	await RenderingServer.frame_post_draw
	var written: String = FrameCapture.save(main.get_viewport(), to_path)
	if written == "":
		return
	print("frame capture: %s" % written)
	# PT22-4: on the menu no seat camera exists; the menu camera is the current one.
	var camera: Camera3D = main._active_camera()
	if camera == null:
		camera = main.get_viewport().get_camera_3d()
	print("  %s" % FrameCapture.describe(camera, main._actor_views.size()))
	if _capture_stats:
		# Read now: the counters describe the frame just saved, and the timing
		# below draws more frames over them.
		var seat: Viewport = main._active_camera().get_viewport() if main._active_camera() != null else null
		var stats: Dictionary = RenderStats.counters(seat)
		if _capture_timing > 0:
			stats.merge(await RenderStats.time_frames(main.get_tree(), seat, _capture_timing))
		print(RenderStats.line(to_path.get_file().get_basename(), stats))
		if OS.get_cmdline_user_args().has("--capture-breakdown"):
			print(RenderStats.breakdown(main, main._active_camera()))

## `--capture-stats` / `--capture-timing=N` (FrameCapture): print what the
## renderer did for each command-line shot. Off for F12 and the pilot.
var _capture_stats: bool = false
var _capture_timing: int = 0
