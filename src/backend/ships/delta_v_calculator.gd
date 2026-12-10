class_name DeltaVCalculator
extends RefCounted


func hohmann_dv(r1: float, r2: float, mu: float) -> float:
	if r1 <= 0.0 or r2 <= 0.0 or mu <= 0.0:
		return 0.0

	var a_transfer := (r1 + r2) / 2.0

	var v1_circular := sqrt(mu / r1)
	var v1_transfer := sqrt(mu * (2.0 / r1 - 1.0 / a_transfer))
	var dv1 := absf(v1_transfer - v1_circular)

	var v2_circular := sqrt(mu / r2)
	var v2_transfer := sqrt(mu * (2.0 / r2 - 1.0 / a_transfer))
	var dv2 := absf(v2_circular - v2_transfer)

	return dv1 + dv2


func fuel_cost(dv: float, wet_mass: float, exhaust_velocity: float) -> float:
	if exhaust_velocity <= 0.0 or wet_mass <= 0.0:
		return 0.0
	return wet_mass * (1.0 - exp(-dv / exhaust_velocity))


func transfer_time(r1: float, r2: float, mu: float) -> float:
	if mu <= 0.0:
		return 0.0
	var a_transfer := (r1 + r2) / 2.0
	return PI * sqrt(a_transfer ** 3 / mu)


func vis_viva_speed(r: float, a: float, mu: float) -> float:
	if r <= 0.0 or a <= 0.0 or mu <= 0.0:
		return 0.0
	return sqrt(mu * (2.0 / r - 1.0 / a))
