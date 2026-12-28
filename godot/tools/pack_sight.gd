extends SceneTree
## PT29-3: which rooms can be seen from where, for the suburban map. Run it whenever the
## map's walls or openings change (build_levels.mjs does). It writes the level's boxes to
## <work>/boxes.txt, runs tools/rooms/sight on them, and packs art/rooms/suburban_sight.res.
##
##   godot --headless --path godot --script res://tools/pack_sight.gd -- <work folder> <sight program>

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, "res://content/levels/suburban.tres", 4)
	var bounds: AABB = level.collision.bounds
	var sight: RoomSight = RoomSight.new()
	sight.cell = Vector3(160.0, 180.0, 160.0)
	sight.origin = Vector3(bounds.position.x - 1120.0, -60.0, bounds.position.z - 1120.0)
	sight.counts = Vector3i(ceili((bounds.size.x + 2240.0) / 160.0), 8, ceili((bounds.size.z + 2240.0) / 160.0))
	var text: PackedStringArray = ["grid %f %f %f %f %d %d %d %f" % [sight.origin.x, sight.origin.y, sight.origin.z,
		sight.cell.x, sight.counts.x, sight.counts.y, sight.counts.z, sight.cell.y], "rays 48 24"]
	for box: AABB in level.collision.blockers:
		# Furniture hides nothing here: it is drawn smaller than its box.
		if not level.level.furniture.has(box):
			text.append(_line("box", box))
	for zone: ZoneDef in RoomArt.zones(level):
		sight.rooms.append(zone.id)
		var room: AABB = zone.bounds
		text.append(_line("room %d" % (sight.rooms.size() - 1), room))
		# The basement also draws the little hall behind the laundry's door and the steps
		# down from it (PT30-1): left out, they vanished when nothing else of it was in sight.
		if RoomArt.kind(zone) == "jail":
			var hall: AABB = AABB(Vector3(1060, 260, 1545), Vector3(220, 360, 620))
			if String(zone.id).ends_with("_b"):
				hall.position = Vector3(bounds.get_center().x * 2.0 - hall.end.x, hall.position.y,
					bounds.get_center().z * 2.0 - hall.end.z)
			text.append(_line("room %d" % (sight.rooms.size() - 1), hall))
	for opening: AABB in level.level.doorways:
		text.append(_line("gap", opening))
	# Without a doorway marker: the garage front, the stairs' holes, the basement door.
	for hole: AABB in [AABB(Vector3(1110, 300, 425), Vector3(480, 260, 30)), AABB(Vector3(2190, 620, 835), Vector3(220, 40, 444)),
			AABB(Vector3(1060, 620, 1781), Vector3(220, 40, 444)), AABB(Vector3(1260, 300, 1563), Vector3(20, 240, 200)),
			AABB(Vector3(1060, 260, 1781), Vector3(200, 40, 384))]:
		text.append(_line("gap", hole))
		var far: Vector3 = Vector3(bounds.get_center().x * 2.0, 0.0, bounds.get_center().z * 2.0)
		text.append(_line("gap", AABB(Vector3(far.x - hole.end.x, hole.position.y, far.z - hole.end.z), hole.size)))
	var base: String = args[0]
	var file: FileAccess = FileAccess.open(base.path_join("boxes.txt"), FileAccess.WRITE)
	file.store_string("\n".join(text) + "\n")
	file.close()
	var out: Array = []
	OS.execute(args[1], [base.path_join("boxes.txt"), base.path_join("seen.txt")], out)
	print(String(out[0]).strip_edges())
	for row: String in FileAccess.get_file_as_string(base.path_join("seen.txt")).split("\n", false):
		sight.seen.append(int(row))
	if sight.seen.size() != sight.counts.x * sight.counts.y * sight.counts.z:
		push_error("sight: %d cells" % sight.seen.size())
		quit(1)
		return
	print("sight: %s" % error_string(ResourceSaver.save(sight, "res://art/rooms/suburban_sight.res", ResourceSaver.FLAG_COMPRESS)))
	quit(0)

func _line(what: String, box: AABB) -> String:
	return "%s %f %f %f %f %f %f" % [what, box.position.x, box.position.y, box.position.z, box.end.x, box.end.y, box.end.z]
