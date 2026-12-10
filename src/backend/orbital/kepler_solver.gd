class_name KeplerSolver
extends RefCounted

const MAX_ITERATIONS := 50
const TOLERANCE := 1e-12
const TWO_PI := TAU


func solve_eccentric_anomaly(mean_anomaly: float, eccentricity: float) -> float:
	var e := eccentricity
	var M := fmod(mean_anomaly, TWO_PI)
	if M < 0.0:
		M += TWO_PI

	var E := M if e < 0.8 else PI
	for i in MAX_ITERATIONS:
		var dE := (E - e * sin(E) - M) / (1.0 - e * cos(E))
		E -= dE
		if absf(dE) < TOLERANCE:
			break
	return E


func elements_to_state(elements: Dictionary, mu: float) -> Dictionary:
	var a: float = elements["semi_major_axis"]
	var e: float = elements["eccentricity"]
	var omega: float = elements.get("arg_periapsis", 0.0)
	var M: float = elements.get("mean_anomaly", 0.0)

	var E := solve_eccentric_anomaly(M, e)

	var cos_E := cos(E)
	var sin_E := sin(E)
	var sqrt_1me2 := sqrt(1.0 - e * e)

	var x_orb := a * (cos_E - e)
	var y_orb := a * sqrt_1me2 * sin_E

	var r := a * (1.0 - e * cos_E)
	var n := sqrt(mu / (a * a * a))
	var vx_orb := -a * n * sin_E / (1.0 - e * cos_E)
	var vy_orb := a * n * sqrt_1me2 * cos_E / (1.0 - e * cos_E)

	var cos_w := cos(omega)
	var sin_w := sin(omega)
	var px := x_orb * cos_w - y_orb * sin_w
	var py := x_orb * sin_w + y_orb * cos_w
	var vx := vx_orb * cos_w - vy_orb * sin_w
	var vy := vx_orb * sin_w + vy_orb * cos_w

	return {
		"position": Vector2(px, py),
		"velocity": Vector2(vx, vy),
	}


func state_to_elements(pos: Vector2, vel: Vector2, mu: float) -> Dictionary:
	var r := pos.length()
	var v := vel.length()

	var a := 1.0 / (2.0 / r - v * v / mu)

	var h := pos.x * vel.y - pos.y * vel.x

	var ex := (v * v / mu - 1.0 / r) * pos.x - (pos.dot(vel) / mu) * vel.x
	var ey := (v * v / mu - 1.0 / r) * pos.y - (pos.dot(vel) / mu) * vel.y
	var e := sqrt(ex * ex + ey * ey)

	var omega := atan2(ey, ex)

	var cos_theta := (a * (1.0 - e * e) / r - 1.0) / e if e > 1e-10 else 0.0
	cos_theta = clampf(cos_theta, -1.0, 1.0)
	var theta := acos(cos_theta)
	if pos.x * vel.y - pos.y * vel.x < 0:
		theta = TWO_PI - theta

	var E := atan2(sqrt(1.0 - e * e) * sin(theta), e + cos(theta))
	var M := E - e * sin(E)
	if M < 0.0:
		M += TWO_PI

	return {
		"semi_major_axis": a,
		"eccentricity": e,
		"arg_periapsis": omega,
		"mean_anomaly": M,
	}


func solve_position(elements: Dictionary, time: float, mu: float) -> Vector2:
	var a: float = elements["semi_major_axis"]
	var n := sqrt(mu / (a * a * a))
	var M0: float = elements.get("mean_anomaly", 0.0)
	var evolved := elements.duplicate()
	evolved["mean_anomaly"] = M0 + n * time
	var state := elements_to_state(evolved, mu)
	return state["position"]


func solve_velocity(elements: Dictionary, time: float, mu: float) -> Vector2:
	var a: float = elements["semi_major_axis"]
	var n := sqrt(mu / (a * a * a))
	var M0: float = elements.get("mean_anomaly", 0.0)
	var evolved := elements.duplicate()
	evolved["mean_anomaly"] = M0 + n * time
	var state := elements_to_state(evolved, mu)
	return state["velocity"]


func orbital_period(semi_major_axis: float, mu: float) -> float:
	return TWO_PI * sqrt(semi_major_axis ** 3 / mu)
