class_name TestResourceManager
extends GdUnitTestSuite


var _rm: ResourceManager


func before_test() -> void:
	_rm = ResourceManager.new()
	_rm.init_resource(&"iron", 100.0, 50.0)
	_rm.init_resource(&"copper", 200.0, 0.0)


func test_get_stockpile() -> void:
	assert_float(_rm.get_stockpile(&"iron")).is_equal(50.0)
	assert_float(_rm.get_stockpile(&"copper")).is_equal(0.0)
	assert_float(_rm.get_stockpile(&"nonexistent")).is_equal(0.0)


func test_add_clamps_to_capacity() -> void:
	var added := _rm.add(&"iron", 200.0)
	assert_float(added).is_equal(50.0)
	assert_float(_rm.get_stockpile(&"iron")).is_equal(100.0)


func test_add_returns_actual_amount() -> void:
	var added := _rm.add(&"iron", 10.0)
	assert_float(added).is_equal(10.0)
	assert_float(_rm.get_stockpile(&"iron")).is_equal(60.0)


func test_add_to_unknown_resource_returns_zero() -> void:
	var added := _rm.add(&"unobtainium", 10.0)
	assert_float(added).is_equal(0.0)


func test_remove_clamps_to_zero() -> void:
	var removed := _rm.remove(&"iron", 200.0)
	assert_float(removed).is_equal(50.0)
	assert_float(_rm.get_stockpile(&"iron")).is_equal(0.0)


func test_remove_returns_actual_amount() -> void:
	var removed := _rm.remove(&"iron", 10.0)
	assert_float(removed).is_equal(10.0)
	assert_float(_rm.get_stockpile(&"iron")).is_equal(40.0)


func test_can_afford_true() -> void:
	assert_bool(_rm.can_afford({&"iron": 50.0})).is_true()
	assert_bool(_rm.can_afford({&"iron": 10.0, &"copper": 0.0})).is_true()


func test_can_afford_false() -> void:
	assert_bool(_rm.can_afford({&"iron": 100.0})).is_false()
	assert_bool(_rm.can_afford({&"iron": 10.0, &"copper": 1.0})).is_false()


func test_deduct_success() -> void:
	var ok := _rm.deduct({&"iron": 20.0})
	assert_bool(ok).is_true()
	assert_float(_rm.get_stockpile(&"iron")).is_equal(30.0)


func test_deduct_failure_no_change() -> void:
	var ok := _rm.deduct({&"iron": 100.0})
	assert_bool(ok).is_false()
	assert_float(_rm.get_stockpile(&"iron")).is_equal(50.0)


func test_net_rate() -> void:
	_rm.set_production_rate(&"iron", 10.0)
	_rm.set_consumption_rate(&"iron", 3.0)
	assert_float(_rm.get_net_rate(&"iron")).is_equal(7.0)


func test_set_capacity_clamps_stockpile() -> void:
	_rm.set_capacity(&"iron", 30.0)
	assert_float(_rm.get_stockpile(&"iron")).is_equal(30.0)
	assert_float(_rm.get_capacity(&"iron")).is_equal(30.0)
