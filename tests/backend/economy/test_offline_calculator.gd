class_name TestOfflineCalculator
extends GdUnitTestSuite


var _calc: OfflineCalculator


func before_test() -> void:
	_calc = OfflineCalculator.new()


func test_basic_gain() -> void:
	var gains := _calc.calculate_offline_gains(
		100.0,
		{&"iron": 5.0},
		{&"iron": 0.0},
		{&"iron": 1000.0},
	)
	assert_float(gains[&"iron"]).is_equal_approx(5.0 * 100.0 * 0.9, 0.01)


func test_negative_average_gives_zero() -> void:
	var gains := _calc.calculate_offline_gains(
		100.0,
		{&"iron": -5.0},
		{&"iron": 50.0},
		{&"iron": 1000.0},
	)
	assert_float(gains[&"iron"]).is_equal(0.0)


func test_clamps_to_remaining_capacity() -> void:
	var gains := _calc.calculate_offline_gains(
		1000.0,
		{&"iron": 100.0},
		{&"iron": 950.0},
		{&"iron": 1000.0},
	)
	assert_float(gains[&"iron"]).is_equal(50.0)


func test_zero_elapsed_gives_zero() -> void:
	var gains := _calc.calculate_offline_gains(
		0.0,
		{&"iron": 100.0},
		{&"iron": 0.0},
		{&"iron": 1000.0},
	)
	assert_float(gains[&"iron"]).is_equal(0.0)


func test_already_at_capacity() -> void:
	var gains := _calc.calculate_offline_gains(
		100.0,
		{&"iron": 10.0},
		{&"iron": 1000.0},
		{&"iron": 1000.0},
	)
	assert_float(gains[&"iron"]).is_equal(0.0)
