class_name PlanetButton
extends Medallion
## A medallion whose face is a live miniature of the world.

var world: int = -1
var session: GameSession
var _planet: ColorRect


static func create(p_session: GameSession, p_world: int, diameter: float) -> PlanetButton:
	var button := PlanetButton.new()
	button.session = p_session
	button.world = p_world
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.size = Vector2(diameter, diameter)
	return button


func _ready() -> void:
	super._ready()
	var def := GameDB.shared().worlds[world]
	_planet = ColorRect.new()
	_planet.material = Art.planet_material(def, 1.15)
	(_planet.material as ShaderMaterial).set_shader_parameter("light", Vector2(-0.8, -0.6))
	_planet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_planet)


func _process(delta: float) -> void:
	super._process(delta)
	var inset := size * 0.17
	_planet.position = inset
	_planet.size = size - inset * 2.0
	_planet.pivot_offset = _planet.size * 0.5
	_planet.scale = Vector2.ONE * (1.0 + 0.07 * _hover - 0.08 * _press)
	if session != null and session.sim != null:
		(_planet.material as ShaderMaterial).set_shader_parameter("reveal", 1.0 if session.sim.worlds[world].colonized else 0.35)
