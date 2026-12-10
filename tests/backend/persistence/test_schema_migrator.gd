class_name TestSchemaMigrator
extends GdUnitTestSuite


var _migrator: SchemaMigrator


func before_test() -> void:
	_migrator = SchemaMigrator.new()


func test_migrate_v0_to_v1_adds_defaults() -> void:
	var data := {
		"schema_version": 0,
		"game_time": 100.0,
	}
	var migrated := _migrator.migrate(data, 0, 1)

	assert_int(migrated["schema_version"]).is_equal(1)
	assert_bool(migrated.has("stockpiles")).is_true()
	assert_bool(migrated.has("capacities")).is_true()
	assert_bool(migrated.has("completed_technologies")).is_true()
	assert_bool(migrated.has("buildings")).is_true()
	assert_bool(migrated.has("ships")).is_true()
	assert_bool(migrated.has("settings")).is_true()


func test_migrate_preserves_existing_data() -> void:
	var data := {
		"schema_version": 0,
		"game_time": 100.0,
		"stockpiles": {&"iron": 50.0},
	}
	var migrated := _migrator.migrate(data, 0, 1)
	assert_float(migrated["stockpiles"][&"iron"]).is_equal(50.0)


func test_no_migration_needed() -> void:
	var data := {"schema_version": 1, "game_time": 100.0}
	var result := _migrator.migrate(data, 1, 1)
	assert_float(result["game_time"]).is_equal(100.0)
