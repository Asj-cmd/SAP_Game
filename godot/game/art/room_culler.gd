class_name RoomCuller
extends Node
## PT29-3: draws only the finished rooms some camera can see (RoomSight, worked out
## beforehand). A room comes back the frame a camera reaches a cell that sees it.

const SIGHT: Dictionary[String, String] = {"suburban": "res://art/rooms/suburban_sight.res"}
## How often the list of viewports is looked up again, in frames.
const LOOK_AGAIN: int = 30

var _sight: RoomSight = null
## Bit -> the room's drawn node.
var _rooms: Dictionary[int, Node3D] = {}
var _viewports: Array[Viewport] = []
var _age: int = LOOK_AGAIN
var _last: int = -1

## One for `level`'s `parts` (RoomArt.build's nodes), or null when it has no sight file.
static func make(level: MatchLevel, parts: Array[Node]) -> RoomCuller:
	var path: String = SIGHT.get(MatchLevel.MAPS[level.map_index]["id"], "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var made: RoomCuller = RoomCuller.new()
	made.name = "room_culler"
	made._sight = load(path)
	for part: Node in parts:
		var bit: int = made._sight.rooms.find(StringName(String(part.name).trim_prefix("room_")))
		if bit >= 0 and String(part.name).begins_with("room_"):
			made._rooms[bit] = part as Node3D
	return made

func _process(_delta: float) -> void:
	_age += 1
	if _age >= LOOK_AGAIN:
		_age = 0
		_viewports.assign(get_tree().root.find_children("*", "SubViewport", true, false))
		_viewports.append(get_tree().root)
	var seen: int = 0
	var cameras: int = 0
	for view: Viewport in _viewports:
		if is_instance_valid(view) and view.get_camera_3d() != null:
			cameras += 1
			seen |= _sight.from(view.get_camera_3d().global_position)
	if cameras == 0:
		seen = -1
	if seen == _last:
		return
	_last = seen
	for bit: int in _rooms:
		if is_instance_valid(_rooms[bit]):
			_rooms[bit].visible = seen & (1 << bit) != 0
