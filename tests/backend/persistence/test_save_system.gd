class_name TestSaveSystem
extends GdUnitTestSuite


var _save: SaveSystem
var _test_path := "user://test_save.json"


func before_test() -> void:
	_save = SaveSystem.new()


func after_test() -> void:
	if FileAccess.file_exists(_test_path):
		DirAccess.remove_absolute(_test_path)


func test_save_and_load_roundtrip() -> void:
	var state := {
		"game_time": 12345.0,
		"stockpiles": {&"iron": 100.0, &"copper": 50.0},
		"capacities": {&"iron": 1000.0, &"copper": 500.0},
		"completed_technologies": [&"mining_1", &"smelting_1"],
		"moving_averages": {&"iron": 5.0},
		"buildings": [],
		"ships": [],
		"settings": {"time_scale": 2.0},
	}

	var save_err := _save.save_game(_test_path, state)
	assert_int(save_err).is_equal(OK)

	var loaded := _save.load_game(_test_path)
	assert_bool(loaded.has("error")).is_false()
	assert_float(loaded["game_time"]).is_equal(12345.0)
	assert_float(loaded["schema_version"]).is_equal(float(SaveSystem.SCHEMA_VERSION))


func test_load_nonexistent_file() -> void:
	var loaded := _save.load_game("user://nonexistent.json")
	assert_bool(loaded.has("error")).is_true()


func test_schema_version_present() -> void:
	var state := {"game_time": 1.0}
	_save.save_game(_test_path, state)

	var loaded := _save.load_game(_test_path)
	assert_float(loaded["schema_version"]).is_equal(float(SaveSystem.SCHEMA_VERSION))


func test_save_time_utc_present() -> void:
	var state := {"game_time": 1.0}
	_save.save_game(_test_path, state)

	var loaded := _save.load_game(_test_path)
	assert_bool(loaded.has("save_time_utc")).is_true()
	assert_str(loaded["save_time_utc"]).is_not_empty()
