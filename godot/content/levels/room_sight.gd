class_name RoomSight
extends Resource
## PT29-3: which finished rooms can be seen from each cell of a map (tools/rooms/sight.c,
## packed by tools/pack_sight.gd). Drawing only; no rule reads it.

@export var origin: Vector3 = Vector3.ZERO
@export var cell: Vector3 = Vector3.ONE
@export var counts: Vector3i = Vector3i.ZERO
## The rooms' zone ids, in bit order.
@export var rooms: Array[StringName] = []
## A bit a room, by cell: x first, then z, then y.
@export var seen: PackedInt32Array = PackedInt32Array()

## The rooms seen from `at`, as bits; all of them outside the grid.
func from(at: Vector3) -> int:
	var c: Vector3i = Vector3i(((at - origin) / cell).floor())
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= counts.x or c.y >= counts.y or c.z >= counts.z:
		return -1
	return seen[(c.y * counts.z + c.z) * counts.x + c.x]
