class_name EndFlow
extends RefCounted
## The match end for GameMain (moved out of it in PA-4, unchanged): starts, runs
## and stops the end sequence (PT6-11 / PT10-11), builds its sets and casts the
## real figures into them, waits before the results, picks the receipt seed.

## The game scene; the state shared with the rest of the match lives there.
var main: GameMain = null

func _init(game: GameMain) -> void:
	main = game

## The drawn-only figures in the shots (PT6-11), each {holder, art, player, clip,
## role, shot, bundle, extras: [{node, bone, rel}], skeleton, heading, phase}.
var _end_cast: Array[Dictionary] = []

## The two sets (EndSet): [squalor, luxury], freed with the sequence.
var _end_sets: Array[EndSet] = []
## PT17-5: the shots this ending plays (EndSequence.plan), from the roster.
var _end_plan: Array[Dictionary] = []
## PT17-7: the brick backdrop behind the family photo's row (a child of the
## winners' set), shown only while the camera is on the photo.
var _photo_wall: MeshInstance3D = null
## PT18-2 (debug): the ending's clipping audit while `--clip-audit-end` is given.
var _clip_probe: EndClipProbe = null

## The match end sequence (PT6-11, EndSequence): when the confirmed world first
## shows MATCH_END with a winner, the losers sit with their belongings on the
## kerb outside their own (SOLD) house, then the winners lounge in luxury by the
## pool in their back yard (EndSet), under captions
## from end_captions.cfg; the results panel opens when it ends or is skipped.
## A drawn match, a dedicated host, the debug split and joining a match that had
## already ended go straight to the results. Drawn only: the sim is untouched.
## Where the winners' set stands: in their BACK yard (the front lawn is only 350
## deep, the street railings right behind it), from the middle of its spawn row
## (house-local (675, -150)): END_YARD_SIDE along the row toward the house's
## east end and END_YARD_BACK behind the house, i.e. house-local (1650, 2600),
## 510 off the back wall and clear of the back stair and the yard props.
const END_YARD_SIDE: float = 975.0
const END_YARD_BACK: float = 2750.0
## PT17-7: the photo backdrop (`_make_photo_wall`): how far behind the row, its
## span along the row (set x) and its height, cm.
const PHOTO_WALL_BACK: float = 95.0
## PT17-7: how far in front of the piggy bank's slot the coin falls (toward the
## camera). PT18-3: 0 (was 24, when the pig was over her head): held out in front
## of her, the coin drops straight out of the slot, clear of her.
const COIN_FRONT: float = 0.0
const PHOTO_WALL_X: Vector2 = Vector2(-300.0, 620.0)
const PHOTO_WALL_HEIGHT: float = 420.0

## PT10-11: the losers' kerb set (see `end_frame`): along the street from the
## spawn row's middle, and out from the railings onto the pavement (220 wide,
## its kerb at 206 .. 220: EndSet.SQUALOR_KERB is measured from here).
const END_KERB_SIDE: float = 1230.0
const END_KERB_OUT: float = 140.0

## Sunglasses: eye level above the head bone, and the band (height, either side
## of the midline) searched for the front of the face, as shares of the body's
## rest height; the head's width for the glasses' size. REVIEW by eye.
const END_EYE_SHARE: float = 0.055
const END_EYE_BAND: float = 0.012
const END_MIDLINE_SHARE: float = 0.025
const END_HEAD_SHARE: float = 0.085
## PT17-5: the dad's price tag's width (cm; EndSet.price_tag).
const END_TAG_WIDTH: float = 36.0
## PT18-3: the sign's knot this share of the rest height over the neck bone, and
## this far (cm) in front of the neck's skin. PT19-5: 10 (was 0.6): with both
## hands at his face his left forearm went 2.8 cm into the card (at 6 his right
## one, 2.6); it hangs over his forearms now.
const END_TAG_KNOT_SHARE: float = 0.012
const END_TAG_OUT: float = 10.0
## PT18-3: half a palm's thickness (cm, for a 180 cm body): the piggy bank's
## flanks this far in from the daughter's palms' middles.
const END_PALM_HALF: float = 1.7
## PT19-5: the new piggy model is this much (cm) wider at her palms than its
## width says (her right hand went 2.5 cm into it): fitted this much narrower.
const END_PIGGY_CLEAR: float = 2.8
## PT19-5: the dad's noodle cup stands on the lawn this far (cm) out from his
## box's side.
const END_CUP_BESIDE: float = 12.0
## PT18-3: the tears leave this far (cm, for a 180 cm body) under the middle of
## the dad's right palm (over his eyes) and END_TEAR_AHEAD in front of it.
const END_TEAR_UNDER: float = 5.0
const END_TEAR_AHEAD: float = 2.5
## PT18-4: the winners' dad's chains sit this far (cm) in front of his chest's
## skin; his watch band's middle this far (cm, for a 180 cm body) up the forearm
## from the wrist joint.
const END_CHAIN_OUT: float = 1.2
const END_WATCH_BACK: float = 3.0
## PT18-5 (PT18-4 REDO): on the lying dad (his head turned to W-A's camera, chin
## a little down) the chains sit this much (cm, for a 180 cm body) lower on his
## chest: at the standing height his chin went 6.3 cm into them (clip audit).
const END_CHAIN_LYING_DROP: float = 8.0
## PT18-4: the son's bundle sits this much (cm) higher on his left palm than the
## palm's half thickness, clear of his fingers.
const END_HELD_CLEAR: float = 3.0
## PT18-5 (PT18-4 REDO): the son's bundle lies across his palm (long side left to
## right) with its top, the note face and the tan band, tipped this many degrees
## toward W-B's camera; from the front it read as a white box (its paper edges).
const END_HELD_TILT_DEG: float = 50.0
## ...and set this much (cm) lower than the tip alone asks (the audit had it
## 3.1 cm off his palm, 0.1 over its floating limit).
const END_HELD_TILT_DROP: float = 0.6
## PT19-6: a flicked note is held this share of the hand's length (wrist to the
## middle knuckle) past the knuckle, between the fingertips.
const END_NOTE_TIP: float = 0.6

## `--end-after=S` (PT13-1, debug): S seconds into play the end sequence starts as
## if this seat's family had won the feud (as the "end" capture does), and the
## game quits once it has finished. A whole lineup-to-ending run whose console
## log can be read, with no frame saved. Never in a normal run.
var _end_after: float = -2.0
var _end_after_clock: float = 0.0

func _end_after_tick(delta: float) -> void:
	if _end_after == -2.0:
		_end_after = float(main._argument("--end-after=", "-1"))
	if _end_after < 0.0 or main.level == null:
		return
	if main._end_forced != &"":
		if main._end_done:
			print("END_AFTER: the ending finished, quitting")
			_end_after = -1.0
			main.get_tree().quit()
		elif main._end.running:
			_end_press_tick()
		return
	if not main.link.is_ready() or main.link.outcome_world().match_phase != SimWorld.MatchPhase.PLAYING:
		return
	_end_after_clock += delta
	var own: SimEntity = main.link.outcome_world().get_entity(main._local_actor())
	if _end_after_clock >= _end_after and own != null:
		main._end_forced = own.team
		print("END_AFTER: %.1f s into play, the ending starts (%s win)" % [_end_after_clock, own.team])

## PT17-7 (debug, with `--end-after`): `--end-press=KEY@S` sends one input S seconds
## into the ending, through the real input path: `space`, `enter`, or `hold` (a
## mouse move over the page, which holds it until PAGE_LIMIT). The stuck-screen check.
var _end_pressed: bool = false

func _end_press_tick() -> void:
	var spec: PackedStringArray = main._argument("--end-press=", "").split("@")
	if _end_pressed or spec.size() != 2 or main._end.elapsed < spec[1].to_float():
		return
	_end_pressed = true
	var event: InputEvent = null
	match spec[0]:
		"space", "enter":
			var key: InputEventKey = InputEventKey.new()
			key.keycode = KEY_SPACE if spec[0] == "space" else KEY_ENTER
			key.pressed = true
			event = key
		"hold":
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.relative = Vector2(200.0, 0.0)
			event = motion
	if event != null:
		print("END_PRESS: %s at %.1f s" % [spec[0], main._end.elapsed])
		Input.parse_input_event(event)

func _update_end_sequence(delta: float) -> void:
	# PA-7: a practice has no end sequence and no results (MenuFlow._practice_tick).
	if main._practice:
		return
	var truth: SimWorld = main.link.outcome_world()
	var over: bool = main.link.is_ready() and truth.match_phase == SimWorld.MatchPhase.MATCH_END
	if not over and main._end_forced == &"":
		if main.link.is_ready():
			main._end_saw_play = true
		main._end_done = false
		_stop_end_sequence()
		return
	if main._end.running:
		# A skip (Space, `_end.finished` already set) plays nothing more.
		var skipped: bool = main._end.finished
		var before: float = main._end.elapsed
		main._end.advance(delta)
		if not skipped:
			_play_end_jingle(EndSequence.jingle_between(before, main._end.elapsed, _end_plan))
			# PT17-6: the front page's own sounds (the stamp landing).
			for cue: StringName in main._end.take_cues():
				_play_end_jingle(cue)
		_animate_end_cast()
		if main._end.finished:
			print("END_SEQUENCE done after %.1f s; results" % main._end.elapsed)
			_stop_end_sequence()
			main._end_done = true
		return
	if main._end_done:
		return
	var winner: StringName = main._end_forced if main._end_forced != &"" else truth.match_winner
	var own: SimEntity = truth.get_entity(main._local_actor())
	var wanted: bool = winner != &"" and own != null and not main._dedicated and not main._split_screen \
		and main.players.size() == 1 and not main._cameras.is_empty() and main.level != null \
		and (main._end_saw_play or main._end_forced != &"")
	if not wanted:
		main._end_done = true
		# Joining a match that had already ended stays silent, as it always did.
		if main._end_forced == &"" and main._end_saw_play:
			main.audio.match_end_jingle(winner, own.team if own != null else &"")
		return
	_start_end_sequence(winner, own.team)

func _start_end_sequence(winner: StringName, own_team: StringName) -> void:
	_stop_end_sequence()
	var size: int = main.level.mode.team_size
	var won: TeamDef = null
	var lost: TeamDef = null
	for team: TeamDef in main.level.teams:
		if team.id == winner:
			won = team
		else:
			lost = team
	if won == null or lost == null:
		main._end_done = true
		return
	var bundle: Mesh = _end_bundle_mesh()
	# Shot 0 the losers' squalor, shot 1 the winners' luxury.
	var shots: Array[Dictionary] = []
	var families: Array[TeamDef] = [lost, won]
	# PT17-5: the slots each family has (the roster: PT16-2, only members who
	# played; bots off, empty seats had no body), which decide the shots.
	var present: Array = [[] as Array[int], [] as Array[int]]
	for shot: int in families.size():
		for slot: int in mini(size, 4):
			if _has_body(families[shot].id, slot):
				(present[shot] as Array[int]).append(slot)
	_end_plan = EndSequence.plan(present[0], present[1])
	if EndClipProbe.wanted():
		_clip_probe = EndClipProbe.new()
	var stage: Dictionary = EndStage.of(main.level)
	if not stage.is_empty():
		_end_plan = EndStage.dress(stage, _end_plan)
		_build_stage(stage, families, bundle, mini(size, 4), shots)
	for shot: int in families.size():
		if not stage.is_empty():
			break
		var team: TeamDef = families[shot]
		var kind: EndSet.Kind = EndSet.Kind.SQUALOR if shot == 0 else EndSet.Kind.LUXURY
		var frame: Dictionary = end_frame(main.level, team, kind)
		# PT19-6: the son's notes are drawn from the match seed (the same on a guest).
		var made: EndSet = EndSet.build(kind, frame["centre"], frame["out"], bundle, null,
			UiTheme.display_font(), Words.say(&"end_sold", "SOLD"), mini(size, 4), _receipt_seed())
		main.add_child(made)
		_end_sets.append(made)
		if kind == EndSet.Kind.LUXURY:
			_photo_wall = _make_photo_wall()
			made.add_child(_photo_wall)
		shots.append({"centre": frame["centre"], "out": frame["out"],
			"side": (frame["out"] as Vector3).cross(Vector3.UP)})
		for slot: int in present[shot]:
			_cast_end_figure(team.id, slot, made.spots[slot], made, shot, bundle)
			if shot == 1:
				# The same member again, standing in the family photo's row.
				_cast_end_figure(team.id, slot, made.photo_spots[slot], made, shot, bundle)
	for view: MeshInstance3D in main._actor_views.values():
		view.visible = false

	# The captions, by the feud's bundle margin (PT12-1: the receipt's TOTALs; the
	# raid margin if the tally saw no raid), drawn from the host's lineup seed.
	var truth: SimWorld = main.link.outcome_world()
	var raid_margin: int = maxi(truth.round_wins_for(winner) - truth.round_wins_for(lost.id), 0)
	var close: Dictionary = EndSequence.feud_margin(EndSequence.captions(), main._tally.raids(), winner,
		lost.id, raid_margin)
	var margin: int = int(close[&"margin"])
	var picked: Dictionary = EndSequence.pick_captions(EndSequence.captions(), margin,
		main.link.lineup_seed(), FamilyNames.name_of(winner), FamilyNames.name_of(lost.id),
		int(close[&"close_at_most"]))
	# PT5-1 / PT15-15 / PT17-7: the winners by name, under the front page's photo:
	# "Dad (Sam)", or the bare role for a bot or an unnamed player.
	var named: Array[String] = []
	var roster: Array[String] = main._paper_roster_of(winner)
	for slot: int in roster.size():
		if _has_body(winner, slot):
			named.append(roster[slot])
	main._end.begin(main._cameras[0].rig.get_parent(), shots, winner == own_team, picked[&"win"],
		picked[&"loss"], FrontPage.pictured_line(FamilyNames.name_of(winner), named), _end_plan)
	_animate_end_cast()
	var names: Array[String] = []
	for row: Dictionary in _end_plan:
		names.append("%s@%.0f" % [row["name"], float(row["from"])])
	print("END_SEQUENCE start: %s, margin %d, %d figures, shots %s, page at %.0f s, captions %s / %s" % [
		winner, margin, _end_cast.size(), ", ".join(names), EndSequence.page_at(_end_plan),
		picked[&"win_group"], picked[&"loss_group"]])
	if main._pause.is_open():
		main._set_paused(false)
	# PT13-2: the jingles follow the scene (`EndSequence.jingle_between`), so every
	# viewer hears the losers' jingle now and the winners' one at the cut.
	_play_end_jingle(EndSequence.jingle_between(-1.0, main._end.elapsed, _end_plan))

## PT30-3: a map with its own places (EndStage): one set per place, each with the
## members whose shots are played there; only the one on screen is drawn.
func _build_stage(stage: Dictionary, families: Array[TeamDef], bundle: Mesh, slots: int,
		frames: Array[Dictionary]) -> void:
	for row: Dictionary in _end_plan:
		var shot: int = int(row["set"])
		var team: TeamDef = families[shot]
		if int(row["frame"]) == _end_sets.size():
			var place: Dictionary = EndStage.place(stage, main.level, row["place"], main.level.teams.find(team) == 1)
			var built: EndSet = EndSet.build(place["kind"], place["centre"], place["out"], bundle, null,
				UiTheme.display_font(), Words.say(&"end_sold", "SOLD"), slots, _receipt_seed(), place)
			main.add_child(built)
			_end_sets.append(built)
			if shot == 1 and main.level.teams.find(team) == 0:
				EndStage.fill(built, row)
			frames.append({"centre": place["centre"], "out": place["out"],
				"side": (place["out"] as Vector3).cross(Vector3.UP)})
		var made: EndSet = _end_sets[int(row["frame"])]
		for slot: int in row["present"]:
			_cast_end_figure(team.id, slot, (made.photo_spots if row["name"] == &"PHOTO" else made.spots)[slot],
				made, shot, bundle)
			_end_cast[_end_cast.size() - 1]["frame"] = int(row["frame"])

## PT16-2: does member `slot` of `team_id` have a body in the confirmed world?
func _has_body(team_id: StringName, slot: int) -> bool:
	var truth: SimWorld = main.link.outcome_world()
	for actor_id: int in truth.actor_ids():
		var actor: SimEntity = truth.get_entity(actor_id)
		if actor.team == team_id and actor.slot == slot:
			return true
	return false

func _play_end_jingle(event: StringName) -> void:
	if event != &"":
		print("END_SEQUENCE sound %s at %.2f s" % [event, main._end.elapsed])
		main.audio.play_flat(event)

## The receipt's seed (PT14-6): the match seed (the host's, which a guest has from
## the lobby state), or the lineup's title seed while there is none.
func _receipt_seed() -> int:
	if main.link == null:
		return 0
	var played: int = main.link.shown_seed()
	return played if played != 0 else main.link.lineup_seed()

## Where a family's end set goes: {centre (feet), out (toward the camera)}, from
## the level's own end point for the family (LevelDef.end_points, PT28-2), else from
## all four spawn markers so the set sits the same at any team size.
## LUXURY: in the back yard, `out` from the house's back wall into it.
## SQUALOR (PT10-11): on the pavement outside the family's own front railings,
## END_KERB_SIDE along the street from the spawn row's middle (clear of the
## parked near-kerb car and the gate path, between the street's mailbox and
## hydrant), END_KERB_OUT out from the railings' line, at the pavement's top;
## `out` from the lot to the road.
static func end_frame(level: MatchLevel, team: TeamDef, kind: EndSet.Kind = EndSet.Kind.LUXURY) -> Dictionary:
	var feet: Array[Vector3] = []
	for slot: int in 4:
		feet.append(team.spawn_point_for_slot(slot) - Vector3(0.0, level.tuning.actor_radius, 0.0))
	var indoors: Vector3 = Vector3.ZERO
	for point: Vector3 in team.cash_points:
		indoors += point
	if not team.cash_points.is_empty():
		indoors /= float(team.cash_points.size())
	var framed: Array[Vector3] = FamilyLineup.frame(feet, indoors, 0.0)
	if level.level.end_points.has(team.id):
		framed = [level.level.end_points[team.id], level.level.end_fronts[team.id]]
	var front: Vector3 = framed[1]
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	if kind == EndSet.Kind.SQUALOR:
		# How far the spawn row's middle is from the lot's edge in front of it.
		var bounds: AABB = level.collision.bounds
		var row: Vector3 = framed[0]
		var to_edge: float = 0.0
		if absf(front.z) >= absf(front.x):
			to_edge = row.z - bounds.position.z if front.z < 0.0 else bounds.end.z - row.z
		else:
			to_edge = row.x - bounds.position.x if front.x < 0.0 else bounds.end.x - row.x
		return {"centre": row + side * END_KERB_SIDE + front * (to_edge + END_KERB_OUT)
			+ Vector3.UP * ExteriorBuilder.PAVEMENT_RISE, "out": front}
	return {"centre": framed[0] + side * END_YARD_SIDE - front * END_YARD_BACK, "out": -front}

## PT17-7 (REVIEW): the family photo's backdrop, in the winners' set frame: a
## flat brick wall PHOTO_WALL_BACK behind the row's feet, wide and tall enough to
## fill the photo edge to edge (the house's own back wall ended inside the old
## frame, and its outside stair showed at the left), in the house's brick (UVs in
## cm, as the theme's brick expects). Casts no shadow. Hidden until the photo.
func _make_photo_wall() -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z: float = EndSet.PHOTO_SPOTS[0].y - PHOTO_WALL_BACK
	var corners: Array[Vector3] = [Vector3(PHOTO_WALL_X.x, -5.0, z), Vector3(PHOTO_WALL_X.y, -5.0, z),
		Vector3(PHOTO_WALL_X.y, PHOTO_WALL_HEIGHT, z), Vector3(PHOTO_WALL_X.x, PHOTO_WALL_HEIGHT, z)]
	# Clockwise seen from the camera (+z), Godot's front face.
	for i: int in [0, 2, 1, 0, 3, 2]:
		tool.set_normal(Vector3.BACK)
		tool.set_uv(Vector2(corners[i].x, -corners[i].y))
		tool.add_vertex(corners[i])
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.name = "PhotoWall"
	wall.mesh = tool.commit()
	wall.material_override = ArtTheme.current().wall_outside
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.visible = false
	return wall

## The cash bundle as one mesh (its parts' transforms and dressed materials baked
## in) for the end sets' piles and rain; null without the model.
func _end_bundle_mesh() -> Mesh:
	if main.drawing._cash_model() == null:
		return null
	var prop: Node3D = main.drawing._cash_model().instantiate() as Node3D
	ArtTheme.current().dress(prop, ArtTheme.current().cash)
	var baked: ArrayMesh = ArrayMesh.new()
	for found: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = found as MeshInstance3D
		if part.mesh == null:
			continue
		var at: Transform3D = Transform3D.IDENTITY
		var walk: Node = part
		while walk != null and walk != prop:
			if walk is Node3D:
				at = (walk as Node3D).transform * at
			walk = walk.get_parent()
		for surface: int in part.mesh.get_surface_count():
			var tool: SurfaceTool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.append_from(part.mesh, surface, at)
			tool.commit(baked)
			baked.surface_set_material(baked.get_surface_count() - 1, part.get_active_material(surface))
	prop.free()
	return baked if baked.get_surface_count() > 0 else null

## One drawn-only figure for the end sequence at `spot` of `made` (EndSet: where,
## which way, what role), playing its role's clip; a seat fitted under it if it
## sits, sunglasses on every winner (shot 1), and what its role holds (PT17-5:
## the dad's noodle cup and his price tag, the piggy bank and its coin, the fan
## of notes, the bundle the son makes it rain from, the toasting stick). A moving role is placed at its
## pose for the scene's start. A PHOTO_ROLES figure stands in the family photo.
func _cast_end_figure(team: StringName, slot: int, spot: Dictionary, made: EndSet, shot: int,
		bundle: Mesh = null) -> void:
	var holder: Node3D = main.drawing._figure_instance(team, null, slot)
	if holder == null:
		return
	var face: Vector3 = spot["face"]
	var heading: float = atan2(face.x, face.z)
	holder.position = spot["at"]
	holder.rotation = Vector3(0.0, heading, 0.0)
	main.add_child(holder)
	var height: float = float(holder.get_meta(&"drawn_height", GameMain.ACTOR_HEIGHT))
	holder.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_radius * height / GameMain.ACTOR_HEIGHT)
	main._shadow_extras.append(holder)
	var art: Node3D = holder.get_child(0) as Node3D
	var role: StringName = spot["role"]
	var start: Dictionary = EndSet.clip_at(role, EndSet.role_time(role, 0.0), height)
	var clip: StringName = start["clip"]
	if EndSet.moves(role):
		holder.global_transform = made.global_transform * EndSet.pose_at(role, EndSet.role_time(role, 0.0), height)
		heading = holder.rotation.y
	var player: AnimationPlayer = FigureAnimation.attach(art)
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play(clip if player.has_animation(clip) else &"idle")
		player.seek(0.0, true)
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = found[0] as Skeleton3D if not found.is_empty() else null
	var cast: Dictionary = {"holder": holder, "art": art, "player": player, "role": role,
		"shot": shot, "heading": heading, "skeleton": skeleton, "set": made, "height": height,
		"bundle": null, "extras": [] as Array[Dictionary], "photo": EndSet.is_photo(role),
		"from": _end_shot_start(shot, slot), "slot": slot}
	_end_cast.append(cast)
	if role == &"money_angel":
		# He ends lying on the pile: a shadow on the lawn would float off him.
		main._shadow_extras.erase(holder)
	# The role's prop around it (seat box, PT19-6 the cash throne), fitted to where
	# this body's hips and knees are when it sits; no contact shadow once it is raised.
	# PT11-4: a sitting role is measured in the `sit` clip, then plays its own.
	var sit: Dictionary = {}
	if EndSet.sits(role) and player != null and skeleton != null and player.has_animation(&"sit"):
		sit = _end_sit_measure(holder, player, skeleton)
		player.play(clip if player.has_animation(clip) else &"sit")
		player.seek(0.0, true)
	var stand: Transform3D = holder.global_transform
	var placed: Transform3D = made.dress_role(role, stand, height, sit)
	if placed != holder.global_transform:
		holder.global_transform = placed
		main._shadow_extras.erase(holder)
	if skeleton == null:
		return
	if shot == 1:
		# PT18-4: the winners' dad (slot 0) in his bling: big shades, chains, watch.
		_end_attach_glasses(cast, slot == 0)
		if slot == 0:
			_end_attach_bling(cast)
	var palm: Callable = func(side: String) -> Vector3:
		# The middle of a palm (between the wrist and the knuckles), world.
		var wrist: int = skeleton.find_bone("hand_" + side)
		var knuckle: int = skeleton.find_bone("middle_01_" + side)
		if wrist < 0 or knuckle < 0:
			return Vector3.INF
		return skeleton.global_transform * ((skeleton.get_bone_global_pose(wrist).origin
			+ skeleton.get_bone_global_pose(knuckle).origin) * 0.5)
	var to_world: Transform3D = made.global_transform
	match role:
		&"noodle_sob":
			# PT19-5: both his hands are at his face now, so the noodle cup stands
			# on the lawn beside his box, at his left (it rode his left palm in
			# his lap before).
			var box: Dictionary = EndSet.role_prop(role, height, sit)
			if not box.is_empty():
				var facing: Basis = stand.basis.orthonormalized()
				var cup: Node3D = EndSet.noodle_cup()
				main.add_child(cup)
				cup.global_transform = Transform3D(facing, stand.origin + facing.z * float(box["ahead"])
					+ facing.x * ((box["size"] as Vector3).x * 0.5 + END_CUP_BESIDE))
				(cast["extras"] as Array[Dictionary]).append({"node": cup, "bone": -1, "fixed": true})
			# PT18-3: the mom's sign "DAD - OFFERS" hung on a string round his
			# neck, the knot at the front of his neck, the card hanging plumb
			# below his collarbones (it rode his belly and went through his thighs).
			_end_attach_front(cast, &"neck_01", END_TAG_KNOT_SHARE, EndSet.neck_tag(Words.say(&"end_tag_dad",
				"DAD - OFFERS"), END_TAG_WIDTH, UiTheme.display_font()), END_TAG_OUT, true)
			(cast["extras"] as Array[Dictionary]).back()["hang"] = true
			# PT18-3: tears from under his right hand (the clip holds it over his
			# eyes), a pure function of the scene's time (EndSet.tear_at).
			var eyes: Vector3 = palm.call("r")
			if eyes != Vector3.INF:
				var facing: Basis = stand.basis.orthonormalized()
				var from: Vector3 = eyes + Vector3.DOWN * END_TEAR_UNDER * height / GameMain.ACTOR_HEIGHT \
					+ facing.z * END_TEAR_AHEAD
				for i: int in EndSet.TEAR_COUNT:
					var drop: Node3D = EndSet.tear()
					drop.visible = false
					main.add_child(drop)
					(cast["extras"] as Array[Dictionary]).append({"node": drop, "bone": -1, "tear_from": from,
						"tear_index": i, "across": facing.x})
		&"piggy_shake":
			# The piggy bank between her palms, upside down, its snout to her
			# side; the coins leave its slot from COIN_AT into her shot.
			var left: Vector3 = palm.call("l")
			var right: Vector3 = palm.call("r")
			if left != Vector3.INF and right != Vector3.INF:
				# PT18-3: the palms on its flanks (it was held by snout and rump,
				# 26 cm long between palms 15 apart: both hands through it), its
				# snout to the front, its middle between the palms and sized so its
				# flanks meet them (`EndSet.piggy_fit_length`).
				var side: Vector3 = (right - left).normalized()
				var down: Vector3 = Vector3.DOWN
				var across: Vector3 = side
				var snout: Vector3 = side.cross(down)
				if snout.dot(stand.basis.z) < 0.0:
					across = -side
					snout = -snout
				var held: Basis = Basis(across, down, snout)
				var middle: Vector3 = (left + right) * 0.5
				var grip: float = left.distance_to(right) * 0.5 - (END_PALM_HALF + END_PIGGY_CLEAR) * height / GameMain.ACTOR_HEIGHT
				var length: float = EndSet.piggy_fit_length(grip)
				# PT19-5: its middle (half its height over its feet) between the palms.
				_end_attach_at(cast, EndSet.piggy_bank(length), &"hand_r", Transform3D(held,
					middle + Vector3.UP * EndSet.piggy_slot(length).y * 0.5))
				var pig: Dictionary = (cast["extras"] as Array[Dictionary]).back()
				# PT17-7: the coins fall COIN_FRONT in front of her, not through her.
				# PT19-5: COIN_COUNT of them, COIN_EVERY apart, each from where the
				# slot is as it leaves (the clip at that moment), drifting toward
				# the camera (the set's +Z).
				var facing: Basis = (cast["set"] as EndSet).global_transform.basis.orthonormalized()
				for i: int in EndSet.COIN_COUNT:
					var drop: float = float(cast["from"]) + EndSet.COIN_AT + i * EndSet.COIN_EVERY
					if player != null:
						player.seek(fmod(drop, maxf(player.current_animation_length, 0.001)), true)
					var from: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(int(pig["bone"]))
						* (pig["rel"] as Transform3D)) * EndSet.piggy_slot(length) + facing.z * COIN_FRONT
					var coin: Node3D = EndSet.coin()
					main.add_child(coin)
					coin.visible = false
					(cast["extras"] as Array[Dictionary]).append({"node": coin, "bone": -1, "coin_from": from,
						"coin_at": drop, "coin_index": i, "ground": stand.origin.y,
						"across": Vector3(facing.x.x, 0.0, facing.x.z).normalized(),
						"toward": Vector3(facing.z.x, 0.0, facing.z.z).normalized(),
						"lands": EndSet.coin_bounces(from.y - stand.origin.y - EndSet.COIN_THICK * 0.5)[0],
						"clinked": false})
				if player != null:
					player.seek(0.0, true)
		&"fan_dance", &"photo_fan", &"photo_present", &"throne":
			# A fan of notes in the right hand, its face to the front (PT19-6: the
			# daughter on her throne fans herself with it too).
			var at: Vector3 = palm.call("r")
			if at != Vector3.INF:
				_end_attach_at(cast, EndSet.note_fan(ArtTheme.current().cash), &"hand_r",
					Transform3D(Basis(Vector3.UP, heading), at + Vector3.DOWN * 2.0))
		&"make_rain":
			# PT18-4: the bundle he peels the notes off, lying on his left palm
			# (the clip holds it palm up in front of his chest), riding the hand;
			# the notes themselves are the set's flyers (EndSet.flyers).
			var at: Vector3 = palm.call("l")
			var held: Node3D = EndSet.held_bundle(bundle)
			if at != Vector3.INF and held != null:
				# (Lifted END_HELD_CLEAR more: the audit had the hand 2.3 cm into it.)
				# PT18-5: tipped toward the camera about its long side (its bottom
				# middle over the palm), lifted so its front bottom edge stays as
				# high as the untipped bottom, clear of his fingers.
				var tilt: float = deg_to_rad(END_HELD_TILT_DEG)
				var depth: float = bundle.get_aabb().size.z * 0.5 if bundle != null else 0.0
				# (Turned half round first, so the print reads upright from the
				# front: tipped the other way it was upside down, "OOL".)
				_end_attach_at(cast, held, &"hand_l", Transform3D(Basis(Vector3.UP, heading + PI)
					* Basis(Vector3.RIGHT, -tilt), at + Vector3.UP * (END_PALM_HALF * height / GameMain.ACTOR_HEIGHT
					+ END_HELD_CLEAR + depth * sin(tilt) - END_HELD_TILT_DROP)))
			# PT19-6: each note is picked off the bundle where his right fingers are
			# in the clip's hold pose and leaves them where the flick ends (the
			# clip at RAIN_FIRST), measured on this body (set frame).
			var fingers: Callable = func() -> Vector3:
				var wrist: int = skeleton.find_bone("hand_r")
				var knuckle: int = skeleton.find_bone("middle_01_r")
				if wrist < 0 or knuckle < 0:
					return Vector3.INF
				var w: Vector3 = skeleton.get_bone_global_pose(wrist).origin
				var k: Vector3 = skeleton.get_bone_global_pose(knuckle).origin
				return made.global_transform.affine_inverse() * (skeleton.global_transform * (k + (k - w) * END_NOTE_TIP))
			if player != null:
				var grab: Vector3 = fingers.call()
				player.seek(EndSet.RAIN_FIRST, true)
				var flick: Vector3 = fingers.call()
				player.seek(0.0, true)
				if grab != Vector3.INF and flick != Vector3.INF:
					made.set_rain_hands(flick, grab)
		&"toast_noodle":
			# The stick from the right hand to just over the bin's flames
			# (PT15-16 REDO: its noodle curl hangs above them, not in them).
			var at: Vector3 = palm.call("r")
			var fire: Vector3 = to_world * (EndSet.fire_point() + Vector3.UP * EndSet.NOODLE_OVER_FIRE)
			if at != Vector3.INF and at.distance_to(fire) > 20.0:
				var aim: Basis = Basis.looking_at(at - fire, Vector3.UP)
				_end_attach_at(cast, EndSet.noodle_stick(minf(at.distance_to(fire), 110.0), aim.inverse() * Vector3.DOWN),
					&"hand_r", Transform3D(aim, at))

## A cast figure in the `sit` clip, measured in its holder's space (PT7-5, for
## EndSet.dress_role): {hip, knee (the middles of the two thigh / calf joints),
## lift (how far the clip sinks the balls of the feet below the standing pose,
## so the figure is raised that much)}. Leaves the player on `sit` at 0.
func _end_sit_measure(holder: Node3D, player: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var to_holder: Transform3D = holder.global_transform.affine_inverse() * skeleton.global_transform
	var joint: Callable = func(left: String, right: String) -> Vector3:
		return (to_holder * skeleton.get_bone_global_pose(skeleton.find_bone(left)).origin
			+ to_holder * skeleton.get_bone_global_pose(skeleton.find_bone(right)).origin) * 0.5
	if skeleton.find_bone("thigh_l") < 0 or skeleton.find_bone("calf_l") < 0 or skeleton.find_bone("ball_l") < 0:
		return {}
	player.play(&"idle")
	player.seek(0.0, true)
	var standing: float = (joint.call("ball_l", "ball_r") as Vector3).y
	player.play(&"sit")
	player.seek(0.0, true)
	var sat: Vector3 = joint.call("ball_l", "ball_r")
	return {"hip": joint.call("thigh_l", "thigh_r"), "knee": joint.call("calf_l", "calf_r"),
		"lift": maxf(standing - sat.y, 0.0)}

## Sunglasses on a cast figure's face: the front of the face at eye level is
## found in the body's rest mesh (the nearest-the-front vertex in a band at eye
## height near the midline), and the glasses ride the head bone from there.
func _end_attach_glasses(cast: Dictionary, big: bool = false) -> void:
	var meshes: Array[Node] = (cast["art"] as Node3D).find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty() or (meshes[0] as MeshInstance3D).mesh == null:
		return
	var tall: float = (meshes[0] as MeshInstance3D).mesh.get_aabb().size.y
	_end_attach_front(cast, &"Head", END_EYE_SHARE, EndSet.sunglasses(tall * END_HEAD_SHARE, big))

## PT18-4 (REVIEW): the winners' dad's gold chains on the front of his chest
## (their ends at the base of his neck, riding the upper spine) and his gold
## watch round his left wrist (riding the forearm), as he stands at its start.
func _end_attach_bling(cast: Dictionary) -> void:
	var skeleton: Skeleton3D = cast["skeleton"]
	var height: float = cast["height"]
	var s: float = height / GameMain.ACTOR_HEIGHT
	var neck: int = skeleton.find_bone("neck_01")
	var chest: int = skeleton.find_bone("spine_03")
	var meshes: Array[Node] = (cast["art"] as Node3D).find_children("*", "MeshInstance3D", true, false)
	if neck >= 0 and chest >= 0 and not meshes.is_empty() and (meshes[0] as MeshInstance3D).mesh != null:
		var tall: float = (meshes[0] as MeshInstance3D).mesh.get_aabb().size.y
		var unit: float = maxf(skeleton.global_transform.basis.get_scale().x, 0.0001)
		var drop: float = (EndSet.BLING_CHAINS[0].y + EndSet.BLING_CHAINS[0].z) * s / unit
		if cast["role"] == &"money_angel":
			drop += END_CHAIN_LYING_DROP * s / unit
		var share: float = (skeleton.get_bone_global_rest(neck).origin.y - drop
			- skeleton.get_bone_global_rest(chest).origin.y) / maxf(tall, 0.001)
		_end_attach_front(cast, &"spine_03", share, EndSet.gold_chains(height), END_CHAIN_OUT, true)
	var lower: int = skeleton.find_bone("lowerarm_l")
	var wrist: int = skeleton.find_bone("hand_l")
	if lower < 0 or wrist < 0:
		return
	var elbow_at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(lower).origin
	var wrist_at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(wrist).origin
	var along: Vector3 = (wrist_at - elbow_at).normalized()
	var face: Vector3 = Vector3.UP - along * along.dot(Vector3.UP)
	if face.length() < 0.1:
		face = (cast["holder"] as Node3D).global_transform.basis.z
	face = (face - along * along.dot(face)).normalized()
	var band: Basis = Basis(along.cross(face), along, face)
	_end_attach_at(cast, EndSet.gold_watch(EndSet.BLING_WRIST * s), &"lowerarm_l",
		Transform3D(band, wrist_at - along * END_WATCH_BACK * s))

## `prop` (facing +Z) on the front of a cast figure's body at the height of bone
## `bone_name` + `up_share` of its rest height, `out` cm in front of the skin,
## riding that bone. The front is found as for the glasses.
func _end_attach_front(cast: Dictionary, bone_name: StringName, up_share: float, prop: Node3D,
		out: float = 0.0, world_size: bool = false) -> void:
	var skeleton: Skeleton3D = cast["skeleton"]
	var head: int = skeleton.find_bone(bone_name)
	var meshes: Array[Node] = (cast["art"] as Node3D).find_children("*", "MeshInstance3D", true, false)
	if head < 0 or meshes.is_empty() or (meshes[0] as MeshInstance3D).mesh == null:
		prop.free()
		return
	var body: MeshInstance3D = meshes[0] as MeshInstance3D
	var to_skeleton: Transform3D = skeleton.global_transform.affine_inverse() * body.global_transform
	var rest: Transform3D = skeleton.get_bone_global_rest(head)
	var tall: float = body.mesh.get_aabb().size.y
	var forward: Vector3 = skeleton.global_transform.basis.inverse() \
		* (cast["holder"] as Node3D).global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var lateral: Vector3 = Vector3.UP.cross(forward)
	var eye: float = rest.origin.y + tall * up_share
	var front: float = -INF
	for surface: int in body.mesh.get_surface_count():
		var points: PackedVector3Array = body.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in points:
			var at: Vector3 = to_skeleton * point - rest.origin
			if absf(at.y + rest.origin.y - eye) > tall * END_EYE_BAND \
					or absf(at.dot(lateral)) > tall * END_MIDLINE_SHARE:
				continue
			front = maxf(front, at.dot(forward))
	if front == -INF:
		front = tall * 0.05
	# The skeleton's own units: `out` and a world-sized prop are turned into them.
	var unit: float = maxf(skeleton.global_transform.basis.get_scale().x, 0.0001)
	var placed: Vector3 = Vector3(rest.origin.x, eye, rest.origin.z) + forward * (front + out / unit)
	var facing: Basis = Basis(lateral, Vector3.UP, forward)
	if world_size:
		facing = facing.scaled_local(Vector3.ONE / unit)
	var rel: Transform3D = rest.affine_inverse() * Transform3D(facing, placed)
	main.add_child(prop)
	(cast["extras"] as Array[Dictionary]).append({"node": prop, "bone": head, "rel": rel})

## `prop` held by bone `bone_name` of a cast figure: at `want` (world) as the
## figure stands now, then riding the bone.
func _end_attach_at(cast: Dictionary, prop: Node3D, bone_name: StringName, want: Transform3D) -> void:
	var skeleton: Skeleton3D = cast["skeleton"]
	var bone: int = skeleton.find_bone(bone_name)
	if bone < 0:
		prop.free()
		return
	var held: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	main.add_child(prop)
	prop.global_transform = want
	(cast["extras"] as Array[Dictionary]).append({"node": prop, "bone": bone,
		"rel": held.affine_inverse() * want})

## One frame of the cast and sets: the shot on screen plays its clips (by the
## scene's clock, `EndSet.clip_at`), the moving bodies go where `EndSet.pose_at`
## puts them (PT13-5), props ride their bones, the fire flickers, the car and the
## board move and the cash flies.
func _animate_end_cast() -> void:
	var t: float = main._end.elapsed
	var on_screen: int = EndSequence.set_at(t, _end_plan)
	var scene: float = EndSequence.scene_time(t, _end_plan)
	var frame: int = EndSequence.frame_at(t, _end_plan)
	if frame < _end_sets.size():
		_end_sets[frame].advance(scene)
	# PT17-5: the photo's row only in the PHOTO shot, the winners' gags only out of it.
	# PT17-7: the page holds the photo's camera, so the row and its wall stay
	# behind the page (the winners' gags showed there before).
	# PT17-7 round 1: but the row stood half out from behind the sheet's edges (the
	# dad at 2v2, the daughter at 4v4), so behind the page the winners are all gone:
	# only the wall, the lawn and the bundle stacks.
	var on_page: bool = EndSequence.shot_at(t, _end_plan) == EndSequence.PAGE
	var photo: bool = EndSequence.shot_name(EndSequence.shot_at(t, _end_plan), _end_plan) == &"PHOTO" or on_page
	if _photo_wall != null:
		_photo_wall.visible = photo
	# PT18-4: the cash pyramid stands with the row (gone behind the page, as they are).
	for made: EndSet in _end_sets:
		if made.photo_pyramid_node != null:
			made.photo_pyramid_node.visible = photo and not on_page
		# PT18-5 (PT18-4 REDO): the other shots' piles (the angel's bed pile and the
		# rest) are hidden in the photo: cut off at the frame's edges they crowded it.
		for pile: MultiMeshInstance3D in made.pile_nodes:
			pile.visible = not photo
	var staged: bool = _end_plan[0].has("frame")
	if staged:
		for i: int in _end_sets.size():
			_end_sets[i].visible = i == frame
	for cast: Dictionary in _end_cast:
		if staged:
			_end_show(cast, int(cast["frame"]) == frame and not on_page)
			if int(cast["frame"]) != frame:
				continue
		elif int(cast["shot"]) == 1:
			_end_show(cast, bool(cast["photo"]) == photo and not on_page)
		if int(cast["shot"]) != on_screen:
			continue
		var role: StringName = cast["role"]
		var local: float = EndSet.role_time(role, scene)
		var height: float = cast["height"]
		var holder: Node3D = cast["holder"]
		if EndSet.moves(role):
			holder.global_transform = (cast["set"] as EndSet).global_transform * EndSet.pose_at(role, local, height)
		var player: AnimationPlayer = cast["player"]
		if player != null:
			var now: Dictionary = EndSet.clip_at(role, local, height)
			var clip: StringName = now["clip"]
			if player.has_animation(clip) and player.current_animation != clip:
				player.play(clip)
			player.seek(fmod(float(now["at"]), maxf(player.current_animation_length, 0.001)), true)
		# PT12-2: no code sway or shake; every body moves only by its clip.
		var skeleton: Skeleton3D = cast["skeleton"]
		if skeleton == null:
			continue
		for extra: Dictionary in cast["extras"]:
			var node: Node3D = extra["node"]
			if extra.has("coin_from"):
				# Inside the pig until it drops out of the slot, then falling.
				var since: float = local - float(extra["coin_at"])
				node.visible = since >= 0.0
				node.global_transform = EndSet.coin_pose(extra["coin_from"], since, float(extra["ground"]),
					int(extra["coin_index"]), extra["across"], extra["toward"])
				# PT19-5: a clink as it first lands (once; again if the scene replays).
				var landed: bool = since >= float(extra["lands"])
				if landed and not bool(extra["clinked"]) and since < float(extra["lands"]) + 0.3:
					main.audio.play_flat(&"coin_clink")
				extra["clinked"] = landed
				continue
			if extra.has("fixed"):
				continue
			if extra.has("tear_from"):
				var drop: Dictionary = EndSet.tear_at(extra["tear_from"], local, int(extra["tear_index"]), extra["across"])
				node.visible = drop["shown"]
				if drop["shown"]:
					node.global_position = drop["at"]
				continue
			node.global_transform = skeleton.global_transform \
				* skeleton.get_bone_global_pose(int(extra["bone"])) * (extra["rel"] as Transform3D)
			if extra.get("hang", false):
				# PT18-3: hung on a string: it follows the knot but stays plumb.
				node.global_basis = holder.global_basis.orthonormalized()
	# PT18-2 (debug): the clipping audit of the ending, `--clip-audit-end`.
	if _clip_probe != null:
		_clip_probe.sample(self, t)

## PT17-5: shows or hides a cast figure with everything it holds (its contact
## shadow follows its holder's visibility).
func _end_show(cast: Dictionary, shown: bool) -> void:
	(cast["holder"] as Node3D).visible = shown
	for extra: Dictionary in cast["extras"]:
		if extra.has("coin_from"):
			continue
		(extra["node"] as Node3D).visible = shown

## PT17-5: when the gag shot of member `slot` of set `shot` (0 losers, 1
## winners) starts, in that set's scene clock (EndSequence.scene_time); 0 if it
## has none (the photo's figures).
func _end_shot_start(shot: int, slot: int) -> float:
	var first: float = -1.0
	for row: Dictionary in _end_plan:
		if int(row["set"]) != shot:
			continue
		if first < 0.0:
			first = float(row["from"])
		if row["name"] != &"PHOTO" and (row["present"] as Array).has(slot):
			return float(row["from"]) - first
	return 0.0

## Ends the sequence (if running) and frees its figures, props and sets.
func _stop_end_sequence() -> void:
	if main._end != null:
		main._end.end(main._cameras[0].camera if not main._cameras.is_empty() else null)
	for cast: Dictionary in _end_cast:
		var holder: Node3D = cast["holder"]
		main._shadow_extras.erase(holder)
		holder.queue_free()
		if cast["bundle"] != null:
			(cast["bundle"] as Node3D).queue_free()
		for extra: Dictionary in cast["extras"]:
			(extra["node"] as Node3D).queue_free()
	_end_cast.clear()
	for made: EndSet in _end_sets:
		made.queue_free()
	_end_sets.clear()
	_photo_wall = null
