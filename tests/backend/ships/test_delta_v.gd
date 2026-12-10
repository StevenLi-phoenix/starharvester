class_name TestDeltaVCalculator
extends GdUnitTestSuite


var _calc: DeltaVCalculator
const MU := 1.327e20


func before_test() -> void:
	_calc = DeltaVCalculator.new()


func test_hohmann_earth_to_mars() -> void:
	var r_earth := 1.496e11
	var r_mars := 2.279e11
	var dv := _calc.hohmann_dv(r_earth, r_mars, MU)
	# Total Hohmann Δv Earth→Mars ≈ 5.6 km/s (real value ~5.59 km/s)
	assert_float(dv / 1000.0).is_between(5.0, 6.5)


func test_hohmann_same_orbit_is_zero() -> void:
	var dv := _calc.hohmann_dv(1.0, 1.0, 1.0)
	assert_float(dv).is_equal_approx(0.0, 1e-10)


func test_hohmann_inner_to_outer() -> void:
	var dv_in := _calc.hohmann_dv(1.0, 2.0, 1.0)
	var dv_out := _calc.hohmann_dv(2.0, 1.0, 1.0)
	assert_float(dv_in).is_equal_approx(dv_out, 1e-10)


func test_fuel_cost_tsiolkovsky() -> void:
	var dv := 3000.0
	var wet_mass := 1000.0
	var ve := 3000.0
	var fuel := _calc.fuel_cost(dv, wet_mass, ve)
	var expected := wet_mass * (1.0 - exp(-dv / ve))
	assert_float(fuel).is_equal_approx(expected, 0.01)


func test_fuel_cost_zero_dv() -> void:
	var fuel := _calc.fuel_cost(0.0, 1000.0, 3000.0)
	assert_float(fuel).is_equal_approx(0.0, 1e-10)


func test_transfer_time_positive() -> void:
	var t := _calc.transfer_time(1.0, 2.0, 1.0)
	assert_float(t).is_greater(0.0)


func test_invalid_inputs_return_zero() -> void:
	assert_float(_calc.hohmann_dv(0.0, 1.0, 1.0)).is_equal(0.0)
	assert_float(_calc.hohmann_dv(1.0, -1.0, 1.0)).is_equal(0.0)
	assert_float(_calc.fuel_cost(1.0, 0.0, 1.0)).is_equal(0.0)
	assert_float(_calc.fuel_cost(1.0, 1.0, 0.0)).is_equal(0.0)
	assert_float(_calc.transfer_time(1.0, 1.0, 0.0)).is_equal(0.0)
