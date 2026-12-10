class_name TestKeplerSolver
extends GdUnitTestSuite


var _solver: KeplerSolver
const MU := 1.0


func before_test() -> void:
	_solver = KeplerSolver.new()


func test_circular_orbit_period() -> void:
	var a := 1.0
	var period := _solver.orbital_period(a, MU)
	var expected := TAU * sqrt(a ** 3 / MU)
	assert_float(period).is_equal_approx(expected, 1e-10)


func test_circular_orbit_position_returns_to_start() -> void:
	var elements := {
		"semi_major_axis": 1.0,
		"eccentricity": 0.0,
		"arg_periapsis": 0.0,
		"mean_anomaly": 0.0,
	}
	var period := _solver.orbital_period(1.0, MU)
	var p0 := _solver.solve_position(elements, 0.0, MU)
	var p1 := _solver.solve_position(elements, period, MU)
	assert_float(p0.distance_to(p1)).is_less(0.001)


func test_elliptical_orbit_state_roundtrip() -> void:
	var elements := {
		"semi_major_axis": 2.0,
		"eccentricity": 0.5,
		"arg_periapsis": 0.3,
		"mean_anomaly": 1.0,
	}
	var state := _solver.elements_to_state(elements, MU)
	var recovered := _solver.state_to_elements(state["position"], state["velocity"], MU)

	assert_float(recovered["semi_major_axis"]).is_equal_approx(2.0, 0.01)
	assert_float(recovered["eccentricity"]).is_equal_approx(0.5, 0.01)


func test_highly_eccentric_orbit() -> void:
	var elements := {
		"semi_major_axis": 5.0,
		"eccentricity": 0.99,
		"arg_periapsis": 0.0,
		"mean_anomaly": 0.5,
	}
	var state := _solver.elements_to_state(elements, MU)
	assert_bool(state["position"].length() > 0.0).is_true()
	assert_bool(state["velocity"].length() > 0.0).is_true()


func test_eccentric_anomaly_convergence() -> void:
	var E := _solver.solve_eccentric_anomaly(PI, 0.9)
	var check := E - 0.9 * sin(E) - PI
	assert_float(absf(check)).is_less(1e-10)


func test_position_at_periapsis() -> void:
	var elements := {
		"semi_major_axis": 1.0,
		"eccentricity": 0.5,
		"arg_periapsis": 0.0,
		"mean_anomaly": 0.0,
	}
	var state := _solver.elements_to_state(elements, MU)
	var expected_r := 1.0 * (1.0 - 0.5)
	assert_float(state["position"].length()).is_equal_approx(expected_r, 0.001)
