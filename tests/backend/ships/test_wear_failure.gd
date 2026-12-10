class_name TestWearFailure
extends GdUnitTestSuite


var _ship: ShipComponents.ShipData


func before_test() -> void:
	_ship = ShipComponents.ShipData.new()
	_ship.wear = 0.0
	_ship.base_failure_rate = 0.01
	_ship.wear_per_au = 1.0
	_ship.hull = 100.0
	_ship.max_hull = 100.0


func test_failure_rate_at_zero_wear() -> void:
	var rate := _ship.get_failure_rate()
	assert_float(rate).is_equal_approx(0.01, 1e-10)


func test_failure_rate_at_50_wear() -> void:
	_ship.wear = 50.0
	var rate := _ship.get_failure_rate()
	var expected := 0.01 * (1.0 + 50.0 / 100.0) ** 2
	assert_float(rate).is_equal_approx(expected, 1e-10)
	assert_float(rate).is_equal_approx(0.0225, 1e-4)


func test_failure_rate_at_80_wear() -> void:
	_ship.wear = 80.0
	var rate := _ship.get_failure_rate()
	var expected := 0.01 * (1.0 + 80.0 / 100.0) ** 2
	assert_float(rate).is_equal_approx(expected, 1e-10)
	assert_float(rate).is_equal_approx(0.0324, 1e-4)


func test_failure_rate_at_100_wear() -> void:
	_ship.wear = 100.0
	var rate := _ship.get_failure_rate()
	var expected := 0.01 * 4.0
	assert_float(rate).is_equal_approx(expected, 1e-10)


func test_wear_accumulates() -> void:
	_ship.apply_wear(5.0)
	assert_float(_ship.wear).is_equal(5.0)
	_ship.apply_wear(10.0)
	assert_float(_ship.wear).is_equal(15.0)


func test_wear_capped_at_100() -> void:
	_ship.apply_wear(200.0)
	assert_float(_ship.wear).is_equal(100.0)


func test_reset_wear() -> void:
	_ship.wear = 75.0
	_ship.hull = 50.0
	_ship.reset_wear()
	assert_float(_ship.wear).is_equal(0.0)
	assert_float(_ship.hull).is_equal(_ship.max_hull)


func test_wet_mass_includes_cargo_and_fuel() -> void:
	_ship.dry_mass = 100.0
	_ship.cargo_total = 50.0
	_ship.fuel = 30.0
	assert_float(_ship.get_wet_mass()).is_equal(180.0)
