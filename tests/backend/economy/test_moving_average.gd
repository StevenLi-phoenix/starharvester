class_name TestMovingAverageTracker
extends GdUnitTestSuite


var _tracker: MovingAverageTracker


func before_test() -> void:
	_tracker = MovingAverageTracker.new()


func test_empty_returns_zero() -> void:
	assert_float(_tracker.get_average(&"iron")).is_equal(0.0)


func test_single_sample() -> void:
	_tracker.record(&"iron", 10.0, 0.0)
	assert_float(_tracker.get_average(&"iron")).is_equal(10.0)


func test_exact_window() -> void:
	for i in MovingAverageTracker.WINDOW_SIZE:
		_tracker.record(&"iron", 2.0, float(i))
	assert_float(_tracker.get_average(&"iron")).is_equal(2.0)


func test_window_slides() -> void:
	for i in MovingAverageTracker.WINDOW_SIZE:
		_tracker.record(&"iron", 1.0, float(i))

	for i in 100:
		_tracker.record(&"iron", 3.0, float(MovingAverageTracker.WINDOW_SIZE + i))

	var avg := _tracker.get_average(&"iron")
	assert_float(avg).is_greater(1.0)


func test_multiple_resources() -> void:
	_tracker.record(&"iron", 5.0, 0.0)
	_tracker.record(&"copper", 10.0, 0.0)

	assert_float(_tracker.get_average(&"iron")).is_equal(5.0)
	assert_float(_tracker.get_average(&"copper")).is_equal(10.0)


func test_get_all_averages() -> void:
	_tracker.record(&"iron", 5.0, 0.0)
	_tracker.record(&"copper", 10.0, 0.0)

	var all := _tracker.get_all_averages()
	assert_int(all.size()).is_equal(2)
	assert_float(all[&"iron"]).is_equal(5.0)
	assert_float(all[&"copper"]).is_equal(10.0)
