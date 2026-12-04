class_name YardGesture
extends RefCounted

const TAP_SLOP: float = 10.0
const MOUSE: int = -2

var pointer: int = -1
var start: Vector2
var moved: bool = false


func begin(id: int, point: Vector2) -> bool:
	if pointer != -1:
		return false
	pointer = id
	start = point
	moved = false
	return true


func track(id: int, point: Vector2) -> void:
	if id == pointer and start.distance_squared_to(point) > TAP_SLOP * TAP_SLOP:
		moved = true


func end(id: int, point: Vector2, canceled: bool = false) -> bool:
	if pointer != id:
		return false
	track(id, point)
	var tap: bool = not moved and not canceled
	reset()
	return tap


func reset() -> void:
	pointer = -1
	moved = false
