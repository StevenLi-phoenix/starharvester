class_name MovingAverageTracker
extends RefCounted

const WINDOW_SIZE := 300

var _buffers: Dictionary = {}
var _sums: Dictionary = {}
var _counts: Dictionary = {}
var _write_indices: Dictionary = {}


func record(resource_id: StringName, net_rate: float, _game_time: float) -> void:
	if not _buffers.has(resource_id):
		_buffers[resource_id] = PackedFloat64Array()
		_buffers[resource_id].resize(WINDOW_SIZE)
		_sums[resource_id] = 0.0
		_counts[resource_id] = 0
		_write_indices[resource_id] = 0

	var buf: PackedFloat64Array = _buffers[resource_id]
	var idx: int = _write_indices[resource_id]
	var count: int = _counts[resource_id]

	if count >= WINDOW_SIZE:
		_sums[resource_id] -= buf[idx]
	else:
		_counts[resource_id] = count + 1

	buf[idx] = net_rate
	_sums[resource_id] += net_rate
	_write_indices[resource_id] = (idx + 1) % WINDOW_SIZE


func get_average(resource_id: StringName) -> float:
	var count: int = _counts.get(resource_id, 0)
	if count == 0:
		return 0.0
	return _sums[resource_id] / float(count)


func get_all_averages() -> Dictionary:
	var result := {}
	for res_id in _buffers:
		result[res_id] = get_average(res_id)
	return result
