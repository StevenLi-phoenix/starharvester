class_name AsteroidBelt
extends RefCounted

const DEFAULT_DISTRIBUTION := {
	&"iron_ore": 0.70,
	&"copper_ore": 0.15,
	&"silicon": 0.08,
	&"rare_earth": 0.05,
	&"titanium_ore": 0.02,
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func generate(
	center_radius: float,
	width: float,
	count: int,
	mu: float,
	distribution: Dictionary = DEFAULT_DISTRIBUTION,
) -> Array[Dictionary]:
	var asteroids: Array[Dictionary] = []
	for i in count:
		var r := center_radius + _rng.randf_range(-width / 2.0, width / 2.0)
		var angle := _rng.randf() * TAU
		var orbital_speed := sqrt(mu / r)
		var pos := Vector2(cos(angle), sin(angle)) * r
		var vel_dir := Vector2(-sin(angle), cos(angle))
		var vel := vel_dir * orbital_speed * _rng.randf_range(0.95, 1.05)

		var resource_type := _pick_resource(distribution)
		var volume_class := _rng.randi_range(1, 5)

		asteroids.append({
			"position": pos,
			"velocity": vel,
			"resource_type": resource_type,
			"volume_class": volume_class,
			"radius": r,
			"angle": angle,
		})
	return asteroids


func _pick_resource(distribution: Dictionary) -> StringName:
	var roll := _rng.randf()
	var cumulative := 0.0
	for res_id in distribution:
		cumulative += distribution[res_id]
		if roll <= cumulative:
			return res_id
	return distribution.keys().back()
