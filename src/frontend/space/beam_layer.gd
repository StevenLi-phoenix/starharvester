class_name BeamLayer
extends Node2D
## The line of light through worlds that stand in conjunction, and shortly before
## that a dotted one where they are going to meet.

const HERALD := 30.0

var session: GameSession
var rig: CameraRig
var _strength: float = 0.0
var _angle: float = 0.0
## Where the next line will be, and how close it is (0..1).
var _coming: float = 0.0
var _coming_angle: float = 0.0


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func update(delta: float) -> void:
	var group := session.sim.events.aligned_worlds
	var was := _strength
	var left := session.sim.events.next_alignment()
	_coming = 1.0 - left / HERALD if left > 0.0 and left < HERALD and not session.scenery else 0.0
	if _coming > 0.0:
		var next := session.sim.events.next_group()
		_coming_angle = _axis(next["worlds"], next["time"])
		queue_redraw()
	_strength = move_toward(_strength, 1.0 if not group.is_empty() else 0.0, delta * 0.9)
	if not group.is_empty():
		_angle = _axis(group, session.now())
	if _strength > 0.0 or was > 0.0:
		queue_redraw()


func _axis(group: PackedInt32Array, time: float) -> float:
	var axis := Vector2.ZERO
	for world in group:
		var direction := session.sim.orrery.position(world, time).normalized()
		axis += direction if axis.dot(direction) >= 0.0 else -direction
	return axis.angle()


func _draw_coming() -> void:
	var pixel := 1.0 / rig.current_zoom()
	var direction := Vector2.from_angle(_coming_angle)
	var gap := 26.0 * pixel
	for i in range(-int(2700.0 / gap), int(2700.0 / gap) + 1):
		var at := i * gap
		if absf(at) > Orrery.STAR_RADIUS * 1.7:
			draw_circle(direction * at, 2.6 * pixel, Color(Art.GOLD_LIGHT, (0.15 + 0.6 * _coming) * (1.0 - absf(at) / 2700.0)), true, -1.0, true)


func _draw() -> void:
	if _coming > 0.0:
		_draw_coming()
	if _strength <= 0.0:
		return
	var zoom_now := rig.current_zoom()
	var direction := Vector2.from_angle(_angle)
	var reach := 3600.0 * (1.0 - pow(1.0 - _strength, 3.0))
	var pulse := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006)
	for layer: Array in [[46.0, 0.06], [18.0, 0.13], [4.0, 0.75]]:
		draw_line(-direction * reach, direction * reach, Color(Art.GOLD_LIGHT, layer[1] * _strength * pulse), layer[0] / sqrt(zoom_now), true)
	for world in session.sim.events.aligned_worlds:
		var at := rig.display_position(world)
		var r := (session.sim.worlds[world].def.radius + 40.0) * rig.world_scale()
		draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * r * 2.0, Vector2.ONE * r * 4.0), false, Color(Art.GOLD_LIGHT, 0.55 * _strength * pulse))
