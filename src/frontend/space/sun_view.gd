class_name SunView
extends Node2D
## The star, and the sphere closing around it panel by panel.

const EXTENT := 4.2
const SHELL := 1.62

var session: GameSession
var rig: CameraRig
var _sprite: Sprite2D
var _material: ShaderMaterial
var _back: Node2D
var _front: Node2D
var _faces: Array[PackedVector3Array] = []
var _flash: PackedFloat32Array = []
var _spin: float = 0.0
var _flare: float = 0.0
var dim: float = 0.0


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig
	_faces = SphereMesh32.faces()
	_flash.resize(_faces.size())
	_back = Node2D.new()
	_back.draw.connect(_draw_shell.bind(_back, false))
	add_child(_back)
	_material = ShaderMaterial.new()
	_material.shader = load("res://assets/shaders/star.gdshader")
	_material.set_shader_parameter("extent", EXTENT)
	_sprite = Sprite2D.new()
	_sprite.texture = Art.white()
	_sprite.scale = Vector2.ONE * Orrery.STAR_RADIUS * EXTENT * 2.0 / 4.0
	_sprite.material = _material
	add_child(_sprite)
	_front = Node2D.new()
	_front.draw.connect(_draw_shell.bind(_front, true))
	add_child(_front)


func flash_panel(panel: int) -> void:
	if panel >= 0 and panel < _flash.size():
		_flash[panel] = 1.0


func update(delta: float) -> void:
	scale = Vector2.ONE * rig.star_scale()
	_spin += delta * 0.10
	var flaring := 1.0 if session.sim.events.sunlight() > 1.0 else 0.0
	_flare = move_toward(_flare, flaring, delta * 1.2)
	_material.set_shader_parameter("flare", _flare)
	_material.set_shader_parameter("dim", maxf(dim, session.sim.dyson.progress() * 0.35))
	for i in _flash.size():
		_flash[i] = move_toward(_flash[i], 0.0, delta * 0.7)
	var shown := session.sim.is_building_unlocked("launcher") or session.sim.dyson.panels > 0
	_back.visible = true
	_front.visible = shown or rig.current_zoom() > 0.0
	_back.queue_redraw()
	_front.queue_redraw()


func _draw_shell(layer: Node2D, front: bool) -> void:
	var sim := session.sim
	var active := sim.is_building_unlocked("launcher") or sim.dyson.panels > 0
	var basis := Basis(Vector3.UP, _spin) * Basis(Vector3.RIGHT, 0.42)
	var radius := Orrery.STAR_RADIUS * SHELL
	var hairline := clampf(1.3 / rig.current_zoom(), 1.0, 5.0) / scale.x
	for i in _faces.size():
		var points := PackedVector2Array()
		var center := Vector3.ZERO
		for corner in _faces[i]:
			var p := basis * corner
			center += p
			points.append(Vector2(p.x, p.y) * radius)
		center /= _faces[i].size()
		if (center.z > 0.0) != front:
			continue
		var closed := points.duplicate()
		closed.append(points[0])
		if i < sim.dyson.panels:
			var facing := absf(center.z)
			var tone := Color("7a4f1e").lerp(Color("f3c873"), 0.25 + 0.75 * facing) if front else Color("4a2f1a")
			tone = tone.lerp(Color.WHITE, _flash[i] * 0.85)
			layer.draw_colored_polygon(points, Color(tone, 0.90 if front else 1.0))
			var inner := PackedVector2Array()
			var middle := Vector2(center.x, center.y) * radius
			for p in points:
				inner.append(middle + (p - middle) * 0.72)
			layer.draw_colored_polygon(inner, Color(tone.lightened(0.16), 0.75))
			layer.draw_polyline(closed, Color(Art.GOLD_LIGHT, 0.95 if front else 0.5), hairline * 1.4, true)
		elif active and i == sim.dyson.panels:
			var share := clampf(sim.dyson.parts_done() / maxf(sim.dyson.parts_needed(), 1.0), 0.0, 1.0)
			var middle := Vector2(center.x, center.y) * radius
			var partial := PackedVector2Array()
			for p in points:
				partial.append(middle + (p - middle) * share)
			if share > 0.02:
				layer.draw_colored_polygon(partial, Color(Art.GOLD_LIGHT, 0.75))
			layer.draw_polyline(closed, Color(Art.GOLD_LIGHT, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.005)), hairline * 1.6, true)
		else:
			layer.draw_polyline(closed, Color(Art.GOLD, (0.34 if active else 0.13) * (1.0 if front else 0.45)), hairline, true)
