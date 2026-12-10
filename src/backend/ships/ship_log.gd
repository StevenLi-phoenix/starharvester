class_name ShipLog
extends RefCounted

var _db: RefCounted = null
var _db_path: String = ""


func open(path: String) -> bool:
	_db_path = path
	# SQLite integration will be connected when godot-sqlite addon is installed
	# For now, use in-memory storage as fallback
	_create_tables()
	return true


func _create_tables() -> void:
	if _db == null:
		return
	_db.query("""
		CREATE TABLE IF NOT EXISTS ship_events (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			ship_id INTEGER NOT NULL,
			game_time REAL NOT NULL,
			event_type TEXT NOT NULL,
			location_id INTEGER,
			cargo_delta TEXT,
			fuel_delta REAL,
			wear_delta REAL,
			notes TEXT,
			created_at TEXT DEFAULT CURRENT_TIMESTAMP
		)
	""")
	_db.query("CREATE INDEX IF NOT EXISTS idx_ship_events_ship_id ON ship_events(ship_id)")
	_db.query("CREATE INDEX IF NOT EXISTS idx_ship_events_game_time ON ship_events(game_time)")
	_db.query("CREATE INDEX IF NOT EXISTS idx_ship_events_type ON ship_events(event_type)")


func log_event(
	ship_id: int,
	game_time: float,
	event_type: StringName,
	location_id: int = -1,
	cargo_delta: Dictionary = {},
	fuel_delta: float = 0.0,
	wear_delta: float = 0.0,
	notes: String = "",
) -> void:
	if _db == null:
		_log_in_memory(ship_id, game_time, event_type, location_id, cargo_delta, fuel_delta, wear_delta, notes)
		return
	_db.query_with_bindings(
		"INSERT INTO ship_events (ship_id, game_time, event_type, location_id, cargo_delta, fuel_delta, wear_delta, notes) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
		[ship_id, game_time, str(event_type), location_id, JSON.stringify(cargo_delta), fuel_delta, wear_delta, notes],
	)


func query_ship_timeline(ship_id: int, limit: int = 100) -> Array:
	if _db == null:
		return _query_memory_timeline(ship_id, limit)
	_db.query_with_bindings(
		"SELECT * FROM ship_events WHERE ship_id = ? ORDER BY game_time DESC LIMIT ?",
		[ship_id, limit],
	)
	return _db.query_result


func query_recent_events(event_type: StringName, since_game_time: float) -> Array:
	if _db == null:
		return _query_memory_recent(event_type, since_game_time)
	_db.query_with_bindings(
		"SELECT * FROM ship_events WHERE event_type = ? AND game_time >= ? ORDER BY game_time DESC",
		[str(event_type), since_game_time],
	)
	return _db.query_result


func query_ship_stats(ship_id: int) -> Dictionary:
	if _db == null:
		return _query_memory_stats(ship_id)
	_db.query_with_bindings(
		"SELECT COUNT(*) as event_count, SUM(ABS(fuel_delta)) as total_fuel, SUM(ABS(wear_delta)) as total_wear FROM ship_events WHERE ship_id = ?",
		[ship_id],
	)
	if _db.query_result.is_empty():
		return {"event_count": 0, "total_fuel": 0.0, "total_wear": 0.0}
	return _db.query_result[0]


func get_drifting_ships() -> Array:
	if _db == null:
		return _get_memory_drifting()
	_db.query("SELECT DISTINCT ship_id FROM ship_events WHERE event_type = 'DRIFT' ORDER BY game_time DESC")
	return _db.query_result


func close() -> void:
	if _db != null:
		_db.close_db()
		_db = null


# In-memory fallback (used when SQLite addon not available)
var _memory_log: Array[Dictionary] = []


func _log_in_memory(ship_id: int, game_time: float, event_type: StringName, location_id: int, cargo_delta: Dictionary, fuel_delta: float, wear_delta: float, notes: String) -> void:
	_memory_log.append({
		"ship_id": ship_id,
		"game_time": game_time,
		"event_type": str(event_type),
		"location_id": location_id,
		"cargo_delta": cargo_delta,
		"fuel_delta": fuel_delta,
		"wear_delta": wear_delta,
		"notes": notes,
	})


func _query_memory_timeline(ship_id: int, limit: int) -> Array:
	var results: Array = []
	for i in range(_memory_log.size() - 1, -1, -1):
		if _memory_log[i]["ship_id"] == ship_id:
			results.append(_memory_log[i])
			if results.size() >= limit:
				break
	return results


func _query_memory_recent(event_type: StringName, since: float) -> Array:
	var results: Array = []
	var type_str := str(event_type)
	for i in range(_memory_log.size() - 1, -1, -1):
		var entry: Dictionary = _memory_log[i]
		if entry["event_type"] == type_str and entry["game_time"] >= since:
			results.append(entry)
	return results


func _query_memory_stats(ship_id: int) -> Dictionary:
	var count := 0
	var total_fuel := 0.0
	var total_wear := 0.0
	for entry in _memory_log:
		if entry["ship_id"] == ship_id:
			count += 1
			total_fuel += absf(entry["fuel_delta"])
			total_wear += absf(entry["wear_delta"])
	return {"event_count": count, "total_fuel": total_fuel, "total_wear": total_wear}


func _get_memory_drifting() -> Array:
	var ships := {}
	for entry in _memory_log:
		if entry["event_type"] == "DRIFT":
			ships[entry["ship_id"]] = true
	var result: Array = []
	for sid in ships:
		result.append({"ship_id": sid})
	return result
