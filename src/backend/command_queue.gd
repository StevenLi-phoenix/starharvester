class_name CommandQueue
extends RefCounted

var _queue: Array[Command] = []


class Command extends RefCounted:
	var type: CommandTypes.Type
	var payload: Dictionary

	func _init(p_type: CommandTypes.Type, p_payload: Dictionary = {}) -> void:
		type = p_type
		payload = p_payload


func enqueue(cmd: Command) -> void:
	_queue.push_back(cmd)


func dequeue() -> Command:
	if _queue.is_empty():
		return null
	return _queue.pop_front()


func peek() -> Command:
	if _queue.is_empty():
		return null
	return _queue[0]


func size() -> int:
	return _queue.size()


func is_empty() -> bool:
	return _queue.is_empty()


func clear() -> void:
	_queue.clear()
