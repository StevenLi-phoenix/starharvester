extends Node2D

@onready var camera: Camera2D = $Camera2D

var _dragging := false
var _zoom_level := 0.8
const ZOOM_MIN := 0.05
const ZOOM_MAX := 50.0
const ZOOM_STEP := 1.12

var _follow_body_id := -1


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.05, 0.08))
	camera.zoom = Vector2(_zoom_level, _zoom_level)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom(ZOOM_STEP)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom(1.0 / ZOOM_STEP)
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
			if _dragging:
				_follow_body_id = -1
		MOUSE_BUTTON_LEFT:
			if event.pressed and event.double_click:
				_try_select_body(event.position)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _dragging:
		var delta := event.relative / camera.zoom
		camera.position -= delta


func _zoom(factor: float) -> void:
	_zoom_level = clampf(_zoom_level * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(_zoom_level, _zoom_level)


func _try_select_body(screen_pos: Vector2) -> void:
	var world_pos := (screen_pos - get_viewport_rect().size / 2.0) / camera.zoom + camera.position
	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return

	var au_to_px := 150.0
	var best_id := -1
	var best_dist := 30.0

	var bodies: Array[Dictionary] = game_world.get_bodies_data()
	for body in bodies:
		var btype: StringName = body.get("body_type", &"PLANET")
		if btype == &"ASTEROID":
			continue
		var id: int = body["id"]
		var pos: Vector2 = game_world.get_body_position(id) * au_to_px
		var d := world_pos.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best_id = id

	if best_id >= 0:
		_follow_body_id = best_id
	else:
		_follow_body_id = -1


func follow_body(body_id: int) -> void:
	_follow_body_id = body_id


func stop_following() -> void:
	_follow_body_id = -1


func _process(_delta: float) -> void:
	if _follow_body_id >= 0:
		var game_world := get_node_or_null("/root/GameWorld")
		if game_world:
			var au_to_px := 150.0
			camera.position = game_world.get_body_position(_follow_body_id) * au_to_px
