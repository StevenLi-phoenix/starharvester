class_name BeamLayer
extends Node2D
## The line of light through worlds that stand in conjunction.

var session: GameSession
var rig: CameraRig
var _strength: float = 0.0
var _angle: float = 0.0


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


func update(delta: float) -> void:
	var group := session.sim.events.aligned_worlds
	var was := _strength
	_strength = move_toward(_strength, 1.0 if not group.is_empty() else 0.0, delta * 0.9)
	if not group.is_empty():
		var axis := Vector2.ZERO
		for world in group:
			var direction := session.sim.orrery.position(world, session.now()).normalized()
			axis += direction if axis.dot(direction) >= 0.0 else -direction
		_angle = axis.angle()
	if _strength > 0.0 or was > 0.0:
		queue_redraw()


func _draw() -> void:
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
