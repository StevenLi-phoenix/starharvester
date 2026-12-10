class_name TestTechTree
extends GdUnitTestSuite


var _tree: TechTree


func _make_tech(id: StringName, prereqs: Array[StringName] = []) -> TechTree.TechnologyDefinition:
	var tech := TechTree.TechnologyDefinition.new()
	tech.id = id
	tech.display_name = str(id)
	tech.prerequisites = prereqs
	tech.cycles = 5
	tech.cycle_time = 30.0
	tech.pack_cost = {&"red_pack": 1}
	return tech


func before_test() -> void:
	_tree = TechTree.new()


func test_register_and_get() -> void:
	var tech := _make_tech(&"mining_1")
	_tree.register_technology(tech)
	assert_object(_tree.get_technology(&"mining_1")).is_not_null()
	assert_object(_tree.get_technology(&"nonexistent")).is_null()


func test_available_no_prereqs() -> void:
	_tree.register_technology(_make_tech(&"mining_1"))
	assert_bool(_tree.is_available(&"mining_1")).is_true()


func test_available_with_prereqs() -> void:
	_tree.register_technology(_make_tech(&"mining_1"))
	_tree.register_technology(_make_tech(&"mining_2", [&"mining_1"]))

	assert_bool(_tree.is_available(&"mining_2")).is_false()
	_tree.complete_technology(&"mining_1")
	assert_bool(_tree.is_available(&"mining_2")).is_true()


func test_complete_marks_done() -> void:
	_tree.register_technology(_make_tech(&"mining_1"))
	_tree.complete_technology(&"mining_1")
	assert_bool(_tree.is_completed(&"mining_1")).is_true()
	assert_bool(_tree.is_available(&"mining_1")).is_false()


func test_chain_of_three() -> void:
	_tree.register_technology(_make_tech(&"a"))
	_tree.register_technology(_make_tech(&"b", [&"a"]))
	_tree.register_technology(_make_tech(&"c", [&"b"]))

	assert_bool(_tree.is_available(&"c")).is_false()
	_tree.complete_technology(&"a")
	assert_bool(_tree.is_available(&"c")).is_false()
	_tree.complete_technology(&"b")
	assert_bool(_tree.is_available(&"c")).is_true()


func test_get_available_technologies() -> void:
	_tree.register_technology(_make_tech(&"a"))
	_tree.register_technology(_make_tech(&"b"))
	_tree.register_technology(_make_tech(&"c", [&"a"]))

	var available := _tree.get_available_technologies()
	assert_int(available.size()).is_equal(2)
	assert_bool(&"a" in available).is_true()
	assert_bool(&"b" in available).is_true()


func test_validate_missing_prereq() -> void:
	_tree.register_technology(_make_tech(&"b", [&"nonexistent"]))
	var errors := _tree.validate_tree()
	assert_int(errors.size()).is_greater(0)


func test_validate_cycle_detected() -> void:
	_tree.register_technology(_make_tech(&"a", [&"b"]))
	_tree.register_technology(_make_tech(&"b", [&"a"]))
	var errors := _tree.validate_tree()
	assert_bool(errors.any(func(e: String) -> bool: return "cycle" in e.to_lower())).is_true()


func test_validate_clean_tree() -> void:
	_tree.register_technology(_make_tech(&"a"))
	_tree.register_technology(_make_tech(&"b", [&"a"]))
	var errors := _tree.validate_tree()
	assert_int(errors.size()).is_equal(0)


func test_serialize_deserialize() -> void:
	_tree.register_technology(_make_tech(&"a"))
	_tree.register_technology(_make_tech(&"b"))
	_tree.complete_technology(&"a")

	var serialized := _tree.serialize_completed()
	_tree.deserialize_completed([])
	assert_bool(_tree.is_completed(&"a")).is_false()

	_tree.deserialize_completed(serialized)
	assert_bool(_tree.is_completed(&"a")).is_true()
