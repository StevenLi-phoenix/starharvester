class_name PerturbationHandler
extends RefCounted

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func apply_velocity_impulses(
	orbital_system: OrbitalSystem,
	belt_body_ids: Array,
	intensity: float,
) -> void:
	for body_id in belt_body_ids:
		var impulse := Vector2(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-1.0, 1.0),
		).normalized() * intensity * _rng.randf_range(0.5, 1.5)

		var current_vel := orbital_system.get_body_velocity(body_id)
		# We can't directly set velocity through OrbitalSystem currently,
		# so this would need to go through the NBodySolver
		# For now, record the impulse for the solver to apply


func calculate_damage(
	base_damage: float,
	distance_from_center: float,
	belt_radius: float,
	intensity: float,
	protection_factor: float,
) -> float:
	var distance_factor := clampf(distance_from_center / belt_radius, 0.0, 1.0)
	var raw_damage := base_damage * (1.0 - distance_factor) * intensity
	return maxf(raw_damage * (1.0 - protection_factor), 0.0)


func is_in_resonance_zone(
	body_period: float,
	planet_period: float,
	tolerance: float = 0.05,
) -> bool:
	var simple_ratios := [
		[2.0, 1.0], [3.0, 1.0], [3.0, 2.0],
		[5.0, 2.0], [4.0, 1.0], [5.0, 3.0],
	]
	var ratio := body_period / planet_period if planet_period > 0.0 else 0.0
	for sr in simple_ratios:
		var target: float = sr[0] / sr[1]
		if absf(ratio - target) < tolerance:
			return true
	return false
