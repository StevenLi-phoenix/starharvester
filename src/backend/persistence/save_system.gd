class_name SaveSystem
extends RefCounted

const SCHEMA_VERSION := 1
const AUTO_SAVE_SLOTS := 3

var _migrator: SchemaMigrator = SchemaMigrator.new()


func save_game(path: String, game_state: Dictionary) -> Error:
	var save_data := {
		"schema_version": SCHEMA_VERSION,
		"game_time": game_state.get("game_time", 0.0),
		"save_time_utc": Time.get_datetime_string_from_system(true),
		"stockpiles": game_state.get("stockpiles", {}),
		"capacities": game_state.get("capacities", {}),
		"completed_technologies": game_state.get("completed_technologies", []),
		"moving_averages": game_state.get("moving_averages", {}),
		"buildings": game_state.get("buildings", []),
		"ships": game_state.get("ships", []),
		"settings": game_state.get("settings", {}),
	}

	var json_str := JSON.stringify(save_data, "\t")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(json_str)
	file.close()
	return OK


func load_game(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": ERR_FILE_NOT_FOUND}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": FileAccess.get_open_error()}

	var json_str := file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_result := json.parse(json_str)
	if parse_result != OK:
		return {"error": ERR_PARSE_ERROR}

	var data: Dictionary = json.data
	var version: int = data.get("schema_version", 0)
	if version < SCHEMA_VERSION:
		data = _migrator.migrate(data, version, SCHEMA_VERSION)
	return data


func auto_save(base_path: String, game_state: Dictionary) -> Error:
	var slot := _get_oldest_slot(base_path)
	var path := "%s/autosave_%d.json" % [base_path, slot]
	return save_game(path, game_state)


func _get_oldest_slot(base_path: String) -> int:
	var oldest_slot := 0
	var oldest_time := ""
	for i in AUTO_SAVE_SLOTS:
		var path := "%s/autosave_%d.json" % [base_path, i]
		if not FileAccess.file_exists(path):
			return i
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return i
		var json := JSON.new()
		if json.parse(file.get_as_text()) != OK:
			file.close()
			return i
		file.close()
		var save_time: String = json.data.get("save_time_utc", "")
		if oldest_time.is_empty() or save_time < oldest_time:
			oldest_time = save_time
			oldest_slot = i
	return oldest_slot
