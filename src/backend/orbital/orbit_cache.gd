class_name OrbitCache
extends RefCounted

const BUFFER_SIZE := 2048

var _buffers: Dictionary = {}
var _hits: int = 0
var _queries: int = 0


class RingBuffer extends RefCounted:
	var times: PackedFloat64Array
	var pos_x: PackedFloat64Array
	var pos_y: PackedFloat64Array
	var vel_x: PackedFloat64Array
	var vel_y: PackedFloat64Array
	var count: int = 0
	var write_index: int = 0

	func _init() -> void:
		times.resize(BUFFER_SIZE)
		pos_x.resize(BUFFER_SIZE)
		pos_y.resize(BUFFER_SIZE)
		vel_x.resize(BUFFER_SIZE)
		vel_y.resize(BUFFER_SIZE)

	func push(time: float, px: float, py: float, vx: float, vy: float) -> void:
		times[write_index] = time
		pos_x[write_index] = px
		pos_y[write_index] = py
		vel_x[write_index] = vx
		vel_y[write_index] = vy
		write_index = (write_index + 1) % BUFFER_SIZE
		if count < BUFFER_SIZE:
			count += 1

	func get_time_range() -> Vector2:
		if count == 0:
			return Vector2.ZERO
		var oldest_idx := (write_index - count + BUFFER_SIZE) % BUFFER_SIZE
		var newest_idx := (write_index - 1 + BUFFER_SIZE) % BUFFER_SIZE
		return Vector2(times[oldest_idx], times[newest_idx])

	func find_bracket(time: float) -> int:
		if count < 2:
			return -1
		var oldest_idx := (write_index - count + BUFFER_SIZE) % BUFFER_SIZE
		for i in range(count - 1):
			var idx := (oldest_idx + i) % BUFFER_SIZE
			var next_idx := (oldest_idx + i + 1) % BUFFER_SIZE
			if times[idx] <= time and time <= times[next_idx]:
				return idx
		return -1

	func sample_at(idx: int) -> Dictionary:
		return {
			"time": times[idx],
			"position": Vector2(pos_x[idx], pos_y[idx]),
			"velocity": Vector2(vel_x[idx], vel_y[idx]),
		}


func record(body_id: int, time: float, pos: Vector2, vel: Vector2) -> void:
	if not _buffers.has(body_id):
		_buffers[body_id] = RingBuffer.new()
	_buffers[body_id].push(time, pos.x, pos.y, vel.x, vel.y)


func query(body_id: int, time: float) -> Dictionary:
	_queries += 1
	if not _buffers.has(body_id):
		return {}

	var buf: RingBuffer = _buffers[body_id]
	var bracket := buf.find_bracket(time)
	if bracket < 0:
		return {}

	_hits += 1
	var next_idx := (bracket + 1) % BUFFER_SIZE
	var s0 := buf.sample_at(bracket)
	var s1 := buf.sample_at(next_idx)

	return _hermite_interpolate(s0, s1, time)


func _hermite_interpolate(s0: Dictionary, s1: Dictionary, time: float) -> Dictionary:
	var t0: float = s0["time"]
	var t1: float = s1["time"]
	var dt := t1 - t0
	if dt < 1e-15:
		return {"position": s0["position"], "velocity": s0["velocity"]}

	var t := (time - t0) / dt
	var t2 := t * t
	var t3 := t2 * t

	var h00 := 2.0 * t3 - 3.0 * t2 + 1.0
	var h10 := t3 - 2.0 * t2 + t
	var h01 := -2.0 * t3 + 3.0 * t2
	var h11 := t3 - t2

	var p0: Vector2 = s0["position"]
	var p1: Vector2 = s1["position"]
	var v0: Vector2 = s0["velocity"] * dt
	var v1: Vector2 = s1["velocity"] * dt

	var pos := h00 * p0 + h10 * v0 + h01 * p1 + h11 * v1

	var dh00 := (6.0 * t2 - 6.0 * t) / dt
	var dh10 := (3.0 * t2 - 4.0 * t + 1.0)
	var dh01 := (-6.0 * t2 + 6.0 * t) / dt
	var dh11 := (3.0 * t2 - 2.0 * t)

	var vel: Vector2 = dh00 * p0 + dh10 * (s0["velocity"] as Vector2) + dh01 * p1 + dh11 * (s1["velocity"] as Vector2)

	return {"position": pos, "velocity": vel}


func get_hit_rate() -> float:
	if _queries == 0:
		return 0.0
	return float(_hits) / float(_queries)


func clear(body_id: int) -> void:
	_buffers.erase(body_id)


func clear_all() -> void:
	_buffers.clear()
	_hits = 0
	_queries = 0
