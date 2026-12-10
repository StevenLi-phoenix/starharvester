class_name CelestialPresets
extends RefCounted

const G_AU := 39.478


static func create_sol_system() -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []

	# Star (center)
	bodies.append({
		"id": 0,
		"name": "恒星",
		"mass": 1.0,
		"position": Vector2.ZERO,
		"velocity": Vector2.ZERO,
		"body_type": &"STAR",
		"color": Color.YELLOW,
		"radius": 0.005,
	})

	# Mercury-like
	bodies.append({
		"id": 1,
		"name": "烈焰",
		"mass": 1.66e-7,
		"position": Vector2(0.387, 0.0),
		"velocity": Vector2(0.0, _circular_velocity(0.387)),
		"body_type": &"PLANET",
		"color": Color(0.7, 0.5, 0.3),
		"radius": 0.002,
	})

	# Venus-like
	bodies.append({
		"id": 2,
		"name": "碧云",
		"mass": 2.45e-6,
		"position": Vector2(0.723, 0.0),
		"velocity": Vector2(0.0, _circular_velocity(0.723)),
		"body_type": &"PLANET",
		"color": Color(0.9, 0.8, 0.5),
		"radius": 0.003,
	})

	# Earth-like (homeworld)
	bodies.append({
		"id": 3,
		"name": "蓝星",
		"mass": 3.0e-6,
		"position": Vector2(1.0, 0.0),
		"velocity": Vector2(0.0, _circular_velocity(1.0)),
		"body_type": &"PLANET",
		"color": Color(0.3, 0.5, 0.9),
		"radius": 0.003,
	})

	# Mars-like
	bodies.append({
		"id": 4,
		"name": "赤岩",
		"mass": 3.23e-7,
		"position": Vector2(1.524, 0.0),
		"velocity": Vector2(0.0, _circular_velocity(1.524)),
		"body_type": &"PLANET",
		"color": Color(0.8, 0.3, 0.2),
		"radius": 0.002,
	})

	# Jupiter-like
	bodies.append({
		"id": 5,
		"name": "巨灵",
		"mass": 9.55e-4,
		"position": Vector2(5.203, 0.0),
		"velocity": Vector2(0.0, _circular_velocity(5.203)),
		"body_type": &"PLANET",
		"color": Color(0.8, 0.6, 0.4),
		"radius": 0.01,
	})

	return bodies


static func _circular_velocity(radius: float) -> float:
	return sqrt(G_AU / radius)


static func create_asteroid_belt_params() -> Dictionary:
	return {
		"center_radius": 2.7,
		"width": 1.0,
		"count": 200,
		"mu": G_AU,
	}
