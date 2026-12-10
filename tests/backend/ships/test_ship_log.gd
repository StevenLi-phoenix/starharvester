class_name TestShipLog
extends GdUnitTestSuite


var _log: ShipLog


func before_test() -> void:
	_log = ShipLog.new()
	_log.open("user://test_ship_log.db")


func test_log_and_query_timeline() -> void:
	_log.log_event(1, 100.0, &"DEPART", 10, {}, -5.0, 0.5, "Departed")
	_log.log_event(1, 200.0, &"ARRIVE", 20, {}, 0.0, 1.0, "Arrived")
	_log.log_event(2, 150.0, &"DEPART", 10, {}, -3.0, 0.3, "Ship 2 departed")

	var timeline := _log.query_ship_timeline(1, 10)
	assert_int(timeline.size()).is_equal(2)
	assert_str(timeline[0]["event_type"]).is_equal("ARRIVE")


func test_query_recent_events() -> void:
	_log.log_event(1, 100.0, &"DEPART", 10)
	_log.log_event(1, 200.0, &"BREAKDOWN", 15)
	_log.log_event(2, 300.0, &"BREAKDOWN", 20)

	var breakdowns := _log.query_recent_events(&"BREAKDOWN", 150.0)
	assert_int(breakdowns.size()).is_equal(2)


func test_query_ship_stats() -> void:
	_log.log_event(1, 100.0, &"DEPART", 10, {}, -5.0, 0.5)
	_log.log_event(1, 200.0, &"ARRIVE", 20, {}, -2.0, 1.0)
	_log.log_event(1, 300.0, &"BREAKDOWN", 20, {}, 0.0, 5.0)

	var stats := _log.query_ship_stats(1)
	assert_int(stats["event_count"]).is_equal(3)
	assert_float(stats["total_fuel"]).is_equal(7.0)
	assert_float(stats["total_wear"]).is_equal(6.5)


func test_empty_timeline() -> void:
	var timeline := _log.query_ship_timeline(999, 10)
	assert_int(timeline.size()).is_equal(0)


func test_get_drifting_ships() -> void:
	_log.log_event(1, 100.0, &"DRIFT", 10)
	_log.log_event(3, 200.0, &"DRIFT", 20)
	_log.log_event(2, 150.0, &"DEPART", 10)

	var drifting := _log.get_drifting_ships()
	assert_int(drifting.size()).is_equal(2)
