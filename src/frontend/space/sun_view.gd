class_name SunView
extends Node2D
## The star, and the sphere closing around it panel by panel.

const EXTENT := 4.2
const SHELL := 1.62
## Rings that can be told apart; later ones are laid over the first.
const RINGS := 9
const RING_STEPS := 96
const TILT := Basis(Vector3.RIGHT, 0.42)

var session: GameSession
var rig: CameraRig
var _sprite: Sprite2D
var _material: ShaderMaterial
var _back: Node2D
var _front: Node2D
var _faces: Array[PackedVector3Array] = []
var _flash: PackedFloat32Array = []
var _spin: float = 0.0
## The face shown to the player: the open one, or the one just closed.
var _shown_face: int = 0
var _flare: float = 0.0
var _ring_flash: float = 0.0
## Age and strength of the waves on their way out.
var _waves: Array[Vector2] = []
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


## The sphere sways around the face being worked on, so that nothing closes
## behind it; once done it turns freely.
func _turn(delta: float) -> void:
	var dyson := session.sim.dyson
	if dyson.is_complete():
		_spin += delta * 0.10
		return
	if _flash.count(0.0) == _flash.size() or _shown_face > dyson.panels:
		_shown_face = mini(dyson.panels, _faces.size() - 1)
	var center := Vector3.ZERO
	for corner in _faces[_shown_face]:
		center += TILT * corner
	var aim := -atan2(center.x, center.z) + 0.45 * sin(Time.get_ticks_msec() * 0.00022)
	_spin = lerp_angle(_spin, aim, 1.0 - exp(-delta * 1.6))


func send_wave(strength: float) -> void:
	_waves.append(Vector2(0.0, strength))


func flash_ring() -> void:
	_ring_flash = 1.0


func update(delta: float) -> void:
	scale = Vector2.ONE * rig.star_scale()
	_turn(delta)
	var flaring := 1.0 if session.sim.events.sunlight() > 1.0 else 0.0
	_flare = move_toward(_flare, flaring, delta * 1.2)
	_material.set_shader_parameter("flare", _flare)
	_material.set_shader_parameter("dim", maxf(dim, session.sim.dyson.progress() * (0.0 if session.sim.dyson.is_complete() else 0.3)))
	for i in _flash.size():
		_flash[i] = move_toward(_flash[i], 0.0, delta * 0.7)
	for i in range(_waves.size() - 1, -1, -1):
		_waves[i].x += delta / 1.3
		if _waves[i].x >= 1.0:
			_waves.remove_at(i)
	_ring_flash = move_toward(_ring_flash, 0.0, delta * 0.5)
	var shown := session.sim.is_building_unlocked("launcher") or session.sim.dyson.panels > 0
	_back.visible = true
	_front.visible = shown or rig.current_zoom() > 0.0
	_back.queue_redraw()
	_front.queue_redraw()


func _draw_shell(layer: Node2D, front: bool) -> void:
	if session.sim.dyson.is_complete() and not front:
		_draw_rings(layer, false)
	_draw_panels(layer, front)
	if session.sim.dyson.is_complete() and front:
		_draw_rings(layer, true)
	if front:
		_draw_waves(layer)


func _draw_waves(layer: Node2D) -> void:
	var pixel := 1.0 / rig.current_zoom() / scale.x
	for wave in _waves:
		var out := 1.0 - pow(1.0 - wave.x, 2.4)
		var radius := Orrery.STAR_RADIUS * SHELL * (1.0 + 3.6 * out)
		var fade := (1.0 - wave.x) * wave.y
		# A soft trail behind a bright front.
		for k in 5:
			layer.draw_arc(Vector2.ZERO, maxf(1.0, radius - k * 11.0 * pixel), 0.0, TAU, 128, Color(Art.GOLD, (0.34 - 0.06 * k) * fade), 12.0 * pixel, true)
		layer.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(Art.GOLD_LIGHT.lerp(Color.WHITE, 0.5), fade), (2.0 + 6.0 * (1.0 - wave.x)) * pixel, true)


## The rings of an armillary sphere, each tilted its own way. The open one grows
## with every sail that arrives.
func _draw_rings(layer: Node2D, front: bool) -> void:
	var dyson := session.sim.dyson
	var share := clampf(dyson.parts_done() / dyson.parts_needed(), 0.0, 1.0)
	var open := dyson.rings % RINGS
	var hairline := clampf(1.3 / rig.current_zoom(), 1.0, 5.0) / scale.x
	for ring in mini(dyson.rings + 1, RINGS):
		var laid := ring < dyson.rings
		if laid:
			var bright := _ring_flash if ring == posmod(dyson.rings - 1, RINGS) else 0.0
			_draw_arc(layer, front, ring, 1.0, Art.GOLD.lerp(Color.WHITE, bright), hairline * (2.6 + 4.0 * bright))
		elif ring == open:
			_draw_arc(layer, front, ring, 1.0, Color(Art.GOLD, 0.3), hairline)
		if ring == open:
			_draw_arc(layer, front, ring, share, Art.GOLD_LIGHT.lerp(Color.WHITE, 0.5), hairline * 3.2)


func _draw_arc(layer: Node2D, front: bool, ring: int, share: float, color: Color, width: float) -> void:
	var turn := Basis(Vector3.FORWARD, ring * 2.4 + _spin * 0.12) * Basis(Vector3.RIGHT, 1.18 - 0.05 * ring)
	var radius := Orrery.STAR_RADIUS * SHELL * (1.17 + 0.05 * ring)
	var steps := ceili(RING_STEPS * share)
	var line := PackedVector2Array()
	var from := turn * Vector3.RIGHT
	for i in range(1, steps + 1):
		var angle := TAU * minf(float(i) / RING_STEPS, share)
		var to := turn * Vector3(cos(angle), sin(angle), 0.0)
		# A piece belongs to the half its middle lies in, so that the halves meet.
		if (from.z + to.z > 0.0) == front:
			if line.is_empty():
				line.append(Vector2(from.x, from.y) * radius)
			line.append(Vector2(to.x, to.y) * radius)
		elif not line.is_empty():
			_stroke(layer, front, line, color, width)
			line.clear()
		from = to
	if not line.is_empty():
		_stroke(layer, front, line, color, width)


func _stroke(layer: Node2D, front: bool, line: PackedVector2Array, color: Color, width: float) -> void:
	if front:
		# Gold on gold needs an edge.
		layer.draw_polyline(line, Color(Color("4a2f1a"), 0.55 * color.a), width * 2.2, true)
		layer.draw_polyline(line, color, width, true)
	else:
		layer.draw_polyline(line, Color(color.darkened(0.35), 0.8 * color.a), width, true)


## A panel seen from the edge has no area, and nothing to fill.
static func has_area(points: PackedVector2Array) -> bool:
	var twice := 0.0
	for i in points.size():
		twice += points[i].cross(points[(i + 1) % points.size()])
	return absf(twice) > 1.0


func _fill(layer: Node2D, points: PackedVector2Array, color: Color) -> void:
	if has_area(points):
		layer.draw_colored_polygon(points, color)


func _draw_panels(layer: Node2D, front: bool) -> void:
	var sim := session.sim
	var active := sim.is_building_unlocked("launcher") or sim.dyson.panels > 0
	var basis := Basis(Vector3.UP, _spin) * TILT
	var radius := Orrery.STAR_RADIUS * SHELL
	var hairline := clampf(1.3 / rig.current_zoom(), 1.0, 5.0) / scale.x
	# The more of it is closed, the harder the light presses through the seams.
	var press := sim.dyson.progress()
	var seam := Art.GOLD_LIGHT.lerp(Color(1.0, 0.98, 0.90), press)
	# A flare is felt even through a closed shell.
	press *= 1.0 + 1.6 * _flare
	var breath := 0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.0016)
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
		if i < sim.dyson.panels and _flash[i] > 0.0:
			# A new panel drops into its frame from outside.
			var heart := Vector2(center.x, center.y) * radius
			for k in points.size():
				points[k] = heart * (1.0 + 0.35 * _flash[i] * _flash[i]) + (points[k] - heart) * (1.0 + 0.55 * _flash[i] * _flash[i])
		var closed := points.duplicate()
		closed.append(points[0])
		if i < sim.dyson.panels:
			var facing := absf(center.z)
			var tone := Color("8a4f16").lerp(Color("ffc95e"), pow(facing, 0.8)) if front else Color("4a2f1a")
			tone = tone.lerp(Color.WHITE, maxf(_flash[i] * 0.85, 0.35 * _flare * breath))
			_fill(layer, points, Color(tone, 0.90 if front else 1.0))
			var inner := PackedVector2Array()
			var middle := Vector2(center.x, center.y) * radius
			for p in points:
				inner.append(middle + (p - middle) * 0.72)
			_fill(layer, inner, Color(tone.lightened(0.10 + 0.22 * facing), 0.75))
			if front:
				layer.draw_polyline(closed, Color(1.0, 0.72, 0.28, 0.42 * press * breath), hairline * (2.0 + 5.0 * press), true)
			layer.draw_polyline(closed, Color(seam, 0.95 if front else 0.5), hairline * (1.4 + 0.9 * press + 5.0 * _flash[i]), true)
		elif active and i == sim.dyson.panels:
			var share := clampf(sim.dyson.parts_done() / maxf(sim.dyson.parts_needed(), 1.0), 0.0, 1.0)
			var middle := Vector2(center.x, center.y) * radius
			var partial := PackedVector2Array()
			for p in points:
				partial.append(middle + (p - middle) * share)
			if share > 0.02:
				_fill(layer, partial, Color(Art.GOLD_LIGHT, 0.75))
			layer.draw_polyline(closed, Color(Art.GOLD_LIGHT, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.005)), hairline * 1.6, true)
		else:
			layer.draw_polyline(closed, Color(Art.GOLD, (0.34 if active else 0.13) * (1.0 if front else 0.45)), hairline, true)
