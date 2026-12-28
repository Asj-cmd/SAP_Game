class_name RoomCuller
extends Node
## Draws only what some camera can see of a finished map (PT29-3, PT30-2). A camera indoors
## sees its own room and, through every opening that is not a shut door, what lies behind
## it: each opening's box on the screen, cut to the one before it (`_look`). So with the
## doors shut only the room is drawn, not the rooms behind its walls, nor the garden.
## A camera outdoors sees the rooms the same way, less those RoomSight's table (worked out
## beforehand) says the houses' own walls hide. Drawn only: nothing here is read by a rule.

const SIGHT: Dictionary[String, String] = {"suburban": "res://art/rooms/suburban_sight.res"}
## The openings without a doorway marker, in House A: its box and the rooms on either side
## (&"" is outdoors). The garage front, the holes over both stairs, the basement's door.
const OPENINGS: Array[Dictionary] = [
	{"box": AABB(Vector3(1110, 300, 425), Vector3(480, 260, 30)), "from": "garage", "to": ""},
	{"box": AABB(Vector3(2190, 620, 835), Vector3(220, 40, 444)), "from": "living_room", "to": "playroom"},
	{"box": AABB(Vector3(1060, 620, 1781), Vector3(220, 40, 444)), "from": "laundry", "to": "kids_room"},
	{"box": AABB(Vector3(1260, 300, 1563), Vector3(20, 240, 200)), "from": "laundry", "to": "jail"}]
## The little hall and the steps behind the basement's door, drawn with the basement though
## they lie in the laundry's zone (House A).
const HALL: AABB = AABB(Vector3(1060, 260, 1545), Vector3(220, 360, 620))
## How often the list of viewports is looked up again, in frames.
const LOOK_AGAIN: int = 30
## A camera this near a room's walls (cm) may look into it.
const NEAR: float = 14.0
## In the wall or the slab between two rooms: both.
const WALL: float = 45.0
## A body this near a room is drawn with it (half its width and its swinging arms).
const BODY: float = 90.0
## An opening counts this much larger on the screen (share of half its width).
const MARGIN: float = 0.03
## Nearer the camera than this (cm) counts as behind it.
const CLOSE: float = 1.0
const EVERYWHERE: Rect2 = Rect2(-1.0, -1.0, 2.0, 2.0)

var _sight: RoomSight = null
## Per room: the boxes it fills, its drawn node. The last bit, `_out`, is outdoors.
var _boxes: Array[Array] = []
var _rooms: Array[Node3D] = []
## Its doorways' boards, shown with the room and with every room next to it (`_beside`).
var _frames: Array[Node3D] = []
var _beside: Array[int] = []
var _out: int = 0
var _outside: Array[Node3D] = []
## The openings: {box, a, b (its rooms), their faces}; per room, which it has.
var _openings: Array[Dictionary] = []
var _of_room: Array[Array] = []
## Whether the opening with this box is a shut door for a camera at this point.
var is_shut: Callable = Callable()
## The drawn bodies (GameMain's own list), and per body its meshes with their layers.
var _bodies: Dictionary[int, MeshInstance3D] = {}
var _meshes: Dictionary[int, Array] = {}
var _viewports: Array[Viewport] = []
var _age: int = LOOK_AGAIN
var _last: int = -1
## This look's openings on the screen, worked out when first asked for.
var _seen_at: Dictionary[int, Rect2] = {}

## One for `level`'s `parts` (everything drawn of the map), or null when it has no table.
static func make(level: MatchLevel, parts: Array[Node], doors: Node = null,
		bodies: Dictionary[int, MeshInstance3D] = {}) -> RoomCuller:
	var path: String = SIGHT.get(MatchLevel.MAPS[level.map_index]["id"], "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var made: RoomCuller = RoomCuller.new()
	made.name = "room_culler"
	made._sight = load(path)
	made._bodies = bodies
	if doors != null:
		made.is_shut = Callable(doors, &"is_shut")
	made._learn(level)
	made._rooms.resize(made._out)
	made._frames.resize(made._out)
	for part: Node in parts:
		var name: String = String(part.name)
		if name.begins_with("room_"):
			var bit: int = made._sight.rooms.find(StringName(name.trim_prefix("room_")))
			if bit >= 0:
				made._rooms[bit] = part as Node3D
		elif name.begins_with("frames_"):
			var bit: int = made._sight.rooms.find(StringName(name.trim_prefix("frames_")))
			if bit >= 0:
				made._frames[bit] = part as Node3D
		elif (name.begins_with("house_") and name != "house_shadows") \
				or (name.begins_with("exterior_") and not name.begins_with("exterior_ground")):
			made._outside.append(part as Node3D)
	return made

## The rooms' boxes and what joins them, for both houses.
func _learn(level: MatchLevel) -> void:
	_out = _sight.rooms.size()
	_boxes.resize(_out)
	for bit: int in _out + 1:
		_of_room.append([] as Array[int])
		_beside.append(1 << bit)
	for zone: ZoneDef in level.zones:
		var bit: int = _sight.rooms.find(zone.id)
		if bit >= 0:
			_boxes[bit] = [zone.bounds]
			if RoomArt.kind(zone) == "jail":
				_boxes[bit].append(turned(level, HALL) if String(zone.id).ends_with("_b") else HALL)
	for side: String in ["_a", "_b"]:
		for row: Dictionary in OPENINGS:
			_join(turned(level, row["box"]) if side == "_b" else row["box"],
				_sight.rooms.find(StringName(row["from"] + side)),
				_out if row["to"] == "" else _sight.rooms.find(StringName(row["to"] + side)))
	for box: AABB in level.level.doorways:
		var thin: int = 0 if box.size.x < box.size.z else 2
		var step: Vector3 = Vector3.ZERO
		step[thin] = box.size[thin] * 0.5 + 20.0
		_join(box, _room_at(box.get_center() - step), _room_at(box.get_center() + step))

static func turned(level: MatchLevel, box: AABB) -> AABB:
	var middle: Vector3 = level.collision.bounds.get_center()
	return AABB(Vector3(middle.x * 2.0 - box.end.x, box.position.y, middle.z * 2.0 - box.end.z), box.size)

func _join(box: AABB, a: int, b: int) -> void:
	_beside[a] |= 1 << b
	_beside[b] |= 1 << a
	_of_room[a].append(_openings.size())
	_of_room[b].append(_openings.size())
	# What is beyond shows through its far face: each room's own face, a flat box.
	var thin: int = box.size.min_axis_index()
	var low: AABB = box
	# A hole over the stairs shows its own sides and the top step, which are the rooms'.
	low.size[thin] = 0.0 if thin != 1 else box.size.y
	var high: AABB = low
	high.position[thin] = box.end[thin] if thin != 1 else box.position.y
	var step: Vector3 = Vector3.ZERO
	step[thin] = box.size[thin] * 0.5 + 20.0
	var a_low: bool = _touches(a, box.get_center() - step) if a != _out else not _touches(b, box.get_center() - step)
	_openings.append({"box": box, "a": a, "b": b, "thin": thin, "face_a": low if a_low else high,
		"face_b": high if a_low else low, "a_low": a_low})

func _touches(room: int, at: Vector3) -> bool:
	return _boxes[room].any(func(box: AABB) -> bool: return box.has_point(at))

func _room_at(at: Vector3) -> int:
	for bit: int in _out:
		if (_boxes[bit][0] as AABB).has_point(at):
			return bit
	return _out

## Every room `at` is in or within `reach` of, as bits; outdoors when it is in none.
func rooms_at(at: Vector3, reach: float) -> int:
	var found: int = 0
	var inside: bool = false
	for bit: int in _out:
		for box: AABB in _boxes[bit]:
			if box.grow(reach).has_point(at):
				found |= 1 << bit
				inside = inside or box.has_point(at)
	return found if inside else found | (1 << _out)

## What a camera at `eye` with `clip` (its projection times its inverse place) sees.
func sees(eye: Vector3, clip: Projection) -> int:
	_seen_at.clear()
	var start: int = 0
	for bit: int in _out:
		for box: AABB in _boxes[bit]:
			if box.grow(NEAR).has_point(eye):
				start |= 1 << bit
	for opening: Dictionary in _openings:
		var box: AABB = opening["box"]
		if box.grow(1.0).has_point(eye):
			# In the opening itself: the room on its half; the other shows through its face.
			var low: bool = eye[opening["thin"]] < box.get_center()[opening["thin"]]
			start |= 1 << int(opening["a"] if low == opening["a_low"] else opening["b"])
	if start == 0:
		start = rooms_at(eye, WALL)
	var seen: int = 0
	for bit: int in _out + 1:
		if start & (1 << bit) != 0:
			seen |= _look(bit, EVERYWHERE, 1 << bit, eye, clip)
	# Outdoors the table also knows which rooms the houses' walls hide.
	if start == 1 << _out:
		seen &= _sight.from(eye) | (1 << _out)
	return seen

func _look(room: int, window: Rect2, path: int, eye: Vector3, clip: Projection) -> int:
	var seen: int = path
	for i: int in _of_room[room]:
		var opening: Dictionary = _openings[i]
		var beyond: int = int(opening["b"]) if int(opening["a"]) == room else int(opening["a"])
		if path & (1 << beyond) != 0:
			continue
		var key: int = i * 2 + (1 if beyond == int(opening["b"]) else 0)
		if not _seen_at.has(key):
			_seen_at[key] = Rect2() if is_shut.is_valid() and is_shut.call(opening["box"], eye) \
				else on_screen(opening["face_b"] if key % 2 == 1 else opening["face_a"], clip)
		var through: Rect2 = window.intersection(_seen_at[key])
		if through.has_area():
			seen |= _look(beyond, through, path | (1 << beyond), eye, clip)
	return seen

## `box` on the screen (-1..1 each way), cut where it passes behind the camera; empty when
## it is all behind.
static func on_screen(box: AABB, clip: Projection) -> Rect2:
	var corners: Array[Vector4] = []
	for i: int in 8:
		var corner: Vector3 = box.get_endpoint(i)
		corners.append(clip * Vector4(corner.x, corner.y, corner.z, 1.0))
	var low: Vector2 = Vector2.INF
	var high: Vector2 = -Vector2.INF
	for i: int in 8:
		if corners[i].w >= CLOSE:
			var flat: Vector2 = Vector2(corners[i].x, corners[i].y) / corners[i].w
			low = low.min(flat)
			high = high.max(flat)
		# Endpoints that differ in one bit share an edge.
		for bit: int in [1, 2, 4]:
			var j: int = i | bit
			if j != i and (corners[i].w >= CLOSE) != (corners[j].w >= CLOSE):
				var at: Vector4 = corners[i].lerp(corners[j], (CLOSE - corners[i].w) / (corners[j].w - corners[i].w))
				var flat: Vector2 = Vector2(at.x, at.y) / CLOSE
				low = low.min(flat)
				high = high.max(flat)
	if low.x > high.x:
		return Rect2()
	low = low.clampf(-1000.0, 1000.0)
	return Rect2(low, high.clampf(-1000.0, 1000.0) - low).grow(MARGIN).intersection(EVERYWHERE)

## The viewports' cameras see this now, or everything (tools/cull_check.gd).
func show_all(everything: bool) -> void:
	_viewports.assign([get_viewport()])
	_age = 0
	_last = 0
	_show(-1 if everything else _seen())

func _process(_delta: float) -> void:
	_age += 1
	if _age >= LOOK_AGAIN:
		_age = 0
		_viewports.assign(get_tree().root.find_children("*", "SubViewport", true, false))
		_viewports.append(get_tree().root)
	_show(_seen())

func _seen() -> int:
	var world: World3D = get_viewport().find_world_3d()
	var seen: int = 0
	var cameras: int = 0
	for view: Viewport in _viewports:
		if not is_instance_valid(view) or view.find_world_3d() != world:
			continue
		var camera: Camera3D = view.get_camera_3d()
		if camera != null:
			cameras += 1
			seen |= sees(camera.global_position,
				camera.get_camera_projection() * Projection(camera.get_camera_transform().affine_inverse()))
	return seen if cameras > 0 else -1

func _show(seen: int) -> void:
	_show_bodies(seen)
	if seen == _last:
		return
	_last = seen
	for bit: int in _out:
		if is_instance_valid(_rooms[bit]):
			_rooms[bit].visible = seen & (1 << bit) != 0
		if is_instance_valid(_frames[bit]):
			_frames[bit].visible = seen & _beside[bit] != 0
	for part: Node3D in _outside:
		if is_instance_valid(part):
			part.visible = seen & (1 << _out) != 0

## A body in a room nobody sees is not drawn: skinning it costs as much as a whole room.
## By its meshes' layers: its node stays shown, which the doors and the sounds go by.
func _show_bodies(seen: int) -> void:
	for id: int in _bodies:
		var body: MeshInstance3D = _bodies[id]
		if not is_instance_valid(body):
			continue
		var kept: Array = _meshes.get(id, [])
		if kept.is_empty() or not is_instance_valid(kept[0]) or not body.is_ancestor_of(kept[0]):
			kept = body.find_children("Figure", "MeshInstance3D", true, false)
			for mesh: MeshInstance3D in kept:
				if not mesh.has_meta(&"drawn_layers"):
					mesh.set_meta(&"drawn_layers", mesh.layers)
			_meshes[id] = kept
		var shown: bool = rooms_at(body.global_position, BODY) & seen != 0
		for mesh: MeshInstance3D in kept:
			var layers: int = int(mesh.get_meta(&"drawn_layers")) if shown else 0
			if mesh.layers != layers:
				mesh.layers = layers
