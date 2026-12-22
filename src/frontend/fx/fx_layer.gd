class_name FxLayer
extends Node2D
## Pooled particles drawn in the local frame of whatever they are attached to.

const LIMIT := 260

enum Kind { SPARK, PUFF, RING, CHIP, GLOW }

var _particles: Array[Dictionary] = []


func puff(at: Vector2, velocity: Vector2, size: float, color: Color, life: float = 1.6) -> void:
	_add({"kind": Kind.PUFF, "at": at, "v": velocity, "size": size, "grow": size * 1.6, "color": color, "life": life, "drag": 0.7, "pull": Vector2.ZERO, "spin": 0.0})


func burst(at: Vector2, up: Vector2, color: Color, count: int, speed: float = 60.0, size: float = 1.6) -> void:
	for i in count:
		var direction := up.rotated(randf_range(-1.2, 1.2))
		_add({"kind": Kind.SPARK, "at": at, "v": direction * speed * randf_range(0.4, 1.1), "size": size * randf_range(0.6, 1.3), "grow": -size,
			"color": color.lerp(Color.WHITE, randf() * 0.35), "life": randf_range(0.35, 0.8), "drag": 2.0, "pull": -up * speed * 1.6, "spin": 0.0})


func dust(at: Vector2, up: Vector2, width: float, color: Color) -> void:
	var side := up.orthogonal()
	for i in 12:
		var way := 1.0 if i % 2 == 0 else -1.0
		puff(at + side * way * width * randf_range(0.1, 0.5), side * way * randf_range(10.0, 34.0) + up * randf_range(2.0, 14.0), randf_range(2.5, 5.0), color, randf_range(0.5, 0.95))


func ring(at: Vector2, from_radius: float, to_radius: float, color: Color, life: float = 0.6) -> void:
	_add({"kind": Kind.RING, "at": at, "v": Vector2.ZERO, "size": from_radius, "grow": (to_radius - from_radius) / life, "color": color, "life": life, "drag": 0.0, "pull": Vector2.ZERO, "spin": 0.0})


func glow(at: Vector2, size: float, color: Color, life: float = 0.5) -> void:
	_add({"kind": Kind.GLOW, "at": at, "v": Vector2.ZERO, "size": size, "grow": size, "color": color, "life": life, "drag": 0.0, "pull": Vector2.ZERO, "spin": 0.0})


## A small tumbling piece of an item, e.g. ore knocked loose.
func chip(at: Vector2, up: Vector2, item: int) -> void:
	_add({"kind": Kind.CHIP, "at": at, "v": up.rotated(randf_range(-0.7, 0.7)) * randf_range(40.0, 75.0), "size": 5.0, "grow": 0.0, "color": Color.WHITE,
		"life": 0.75, "drag": 0.4, "pull": -up * 130.0, "spin": randf_range(-9.0, 9.0), "item": item})


## An item gliding in from a parked ship and vanishing at the surface.
func fall(up: Vector2, radius: float, item: int) -> void:
	var life := randf_range(0.8, 1.2)
	_add({"kind": Kind.CHIP, "at": up * (radius + 72.0), "v": -up * 62.0 / life, "size": 5.5, "grow": -1.5, "color": Color.WHITE,
		"life": life, "drag": 0.0, "pull": Vector2.ZERO, "spin": randf_range(-2.0, 2.0), "item": item})


func _add(particle: Dictionary) -> void:
	particle["age"] = 0.0
	particle["turn"] = 0.0
	if _particles.size() >= LIMIT:
		_particles.pop_front()
	_particles.append(particle)


func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["age"] += delta
		if p["age"] >= p["life"]:
			_particles.remove_at(i)
			continue
		p["v"] += (p["pull"] - p["v"] * p["drag"]) * delta
		p["at"] += p["v"] * delta
		p["size"] = maxf(0.0, p["size"] + p["grow"] * delta)
		p["turn"] += p["spin"] * delta
	queue_redraw()


func _draw() -> void:
	var soft := Art.glow()
	for p in _particles:
		var left := 1.0 - p["age"] / p["life"] as float
		var color: Color = p["color"]
		var at: Vector2 = p["at"]
		var size: float = p["size"]
		match p["kind"]:
			Kind.SPARK:
				draw_circle(at, size, Color(color, color.a * minf(1.0, left * 2.0)))
			Kind.PUFF:
				draw_circle(at, size, Color(color, color.a * left))
			Kind.RING:
				draw_arc(at, size, 0.0, TAU, 48, Color(color, color.a * left), 0.6 + 2.2 * left)
			Kind.GLOW:
				draw_texture_rect(soft, Rect2(at - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(color, color.a * left))
			Kind.CHIP:
				draw_set_transform(at, p["turn"], Vector2.ONE)
				draw_texture_rect(Art.item(p["item"]), Rect2(-size, -size, size * 2.0, size * 2.0), false, Color(1, 1, 1, minf(1.0, left * 3.0)))
				draw_set_transform(Vector2.ZERO)
