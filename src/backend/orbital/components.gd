class_name OrbitalComponents
extends RefCounted


class CelestialBody extends Resource:
	@export var mass: float = 1.0
	@export var radius: float = 0.01
	@export var body_type: StringName = &"PLANET"
	@export var display_name: String = ""
	@export var visual_color: Color = Color.WHITE


class OrbitalState extends Resource:
	@export var position: Vector2 = Vector2.ZERO
	@export var velocity: Vector2 = Vector2.ZERO
	@export var is_test_particle: bool = false
