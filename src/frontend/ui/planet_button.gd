class_name PlanetButton
extends Medallion
## Takes the player to a world, whose miniature it wears.

var world: int = -1
var session: GameSession


static func create(p_session: GameSession, p_world: int, diameter: float) -> PlanetButton:
	var button := PlanetButton.new()
	button.session = p_session
	button.world = p_world
	button.world_face = p_world
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.size = Vector2(diameter, diameter)
	return button


func _process(delta: float) -> void:
	if session != null and session.sim != null:
		reveal = 1.0 if session.sim.worlds[world].colonized else 0.55
	super._process(delta)
