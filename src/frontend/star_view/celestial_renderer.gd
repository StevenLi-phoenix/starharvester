extends Node2D

const AU_TO_PIXELS := 150.0
const STAR_DRAW_RADIUS := 12.0
const PLANET_DRAW_RADIUS := 6.0
const ASTEROID_DRAW_RADIUS := 1.5
const ORBIT_SEGMENTS := 128
const ORBIT_LINE_WIDTH := 1.0

var _orbit_lines: Dictionary = {}
var _label_nodes: Dictionary = {}


func _ready() -> void:
	_build_orbit_lines()


func _build_orbit_lines() -> void:
	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return

	var bodies: Array[Dictionary] = game_world.get_bodies_data()
	var mu: float = CelestialPresets.G_AU

	for body in bodies:
		var body_type: StringName = body.get("body_type", &"PLANET")
		if body_type == &"STAR" or body_type == &"ASTEROID":
			continue

		var id: int = body["id"]
		var pos := body["position"] as Vector2
		var r := pos.length()

		var line := Line2D.new()
		line.width = ORBIT_LINE_WIDTH
		var col: Color = body.get("color", Color.WHITE)
		line.default_color = Color(col, 0.25)
		line.antialiased = true

		var points := PackedVector2Array()
		for i in ORBIT_SEGMENTS + 1:
			var angle := TAU * float(i) / float(ORBIT_SEGMENTS)
			points.append(Vector2(cos(angle), sin(angle)) * r * AU_TO_PIXELS)
		line.points = points
		add_child(line)
		_orbit_lines[id] = line

		var label := Label.new()
		label.text = body.get("name", "")
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color(col, 0.7))
		add_child(label)
		_label_nodes[id] = label


func _process(_delta: float) -> void:
	queue_redraw()

	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return

	for id in _label_nodes:
		var lpos: Vector2 = game_world.get_body_position(id) * AU_TO_PIXELS
		_label_nodes[id].position = lpos + Vector2(8, -16)


func _draw() -> void:
	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return

	var bodies: Array[Dictionary] = game_world.get_bodies_data()

	for body in bodies:
		var id: int = body["id"]
		var pos: Vector2 = game_world.get_body_position(id) * AU_TO_PIXELS
		var col: Color = body.get("color", Color.WHITE)
		var body_type: StringName = body.get("body_type", &"PLANET")

		match body_type:
			&"STAR":
				draw_circle(pos, STAR_DRAW_RADIUS, col)
				draw_circle(pos, STAR_DRAW_RADIUS * 1.8, Color(col, 0.15))
				draw_circle(pos, STAR_DRAW_RADIUS * 3.0, Color(col, 0.05))
			&"PLANET":
				draw_circle(pos, PLANET_DRAW_RADIUS, col)
				draw_circle(pos, PLANET_DRAW_RADIUS + 1.5, Color(col, 0.3))
			&"ASTEROID":
				draw_circle(pos, ASTEROID_DRAW_RADIUS, col)
