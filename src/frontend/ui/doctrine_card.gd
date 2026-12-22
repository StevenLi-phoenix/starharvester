class_name DoctrineCard
extends Control
## One of three ways to go on. The picture is a little world living that way.

signal chosen

## Planet and what stands on it; `sky` is a glyph above, `pipes` joins the
## buildings, `row` lines planets up, `ships` lets shuttles circle.
const SCENES := {
	"tight_weld": {"world": 0, "stands": ["miner_1", "smelter_1", "assembler_1"], "pipes": true},
	"swift_fleet": {"world": 0, "ships": 3},
	"deep_bore": {"world": 3, "stands": ["miner_0", "miner_2", "miner_0"]},
	"specialist": {"world": 0, "stands": ["smelter_2", "smelter_2", "smelter_2"]},
	"all_trades": {"world": 0, "stands": ["miner_1", "smelter_1", "assembler_1", "lab_1", "depot_1"]},
	"hot_grid": {"world": 2, "stands": ["solar_1", "solar_1", "solar_1"], "sky": "ui/sun"},
	"syzygy_cult": {"world": 0, "row": [2, 0, 7]},
	"stormcallers": {"world": 7, "sky": "ui/bolt", "stands": ["reactor_1", "reactor_1"]},
	"trawlers": {"world": 1, "sky": "ui/comet", "ships": 1},
	"sunbathers": {"world": 0, "sky": "ui/sphere", "stands": ["assembler_2", "lab_2", "smelter_2"]},
	"sail_makers": {"world": 2, "stands": ["launcher_1"], "sky": "items/sail"},
	"wide_ring": {"world": 1, "stands": ["miner_1", "smelter_1", "solar_1", "assembler_1", "lab_1", "depot_1", "amplifier_1", "smelter_1"], "around": true},
	"overdrive": {"world": 2, "stands": ["reactor_2", "assembler_2", "reactor_2"], "sky": "ui/power"},
	"masterwork": {"world": 0, "stands": ["smelter_2"], "sky": "ui/upgrade"},
	"convoy": {"world": 6, "ships": 6},
	"hearths": {"world": 3, "stands": ["miner_2", "smelter_2", "miner_2"], "pipes": true},
	"workshops": {"world": 0, "stands": ["assembler_2", "launcher_2", "assembler_2"]},
	"long_storm": {"world": 5, "stands": ["assembler_1", "smelter_1"], "sky": "ui/bolt"},
}
const CENTER := Vector2(170, 186)
const FACE := 116.0

var doctrine: String = ""
var rise: float = 0.0
var _hover: float = 0.0
var _inside: bool = false
var _planets: Array[ColorRect] = []
var _front: Control


func _init() -> void:
	custom_minimum_size = Vector2(340, 500)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		_inside = true
		Sfx.play("hover"))
	mouse_exited.connect(func() -> void: _inside = false)


func _ready() -> void:
	var scene: Dictionary = SCENES.get(doctrine, {"world": 0})
	for world: int in scene.get("row", [scene["world"]]):
		var planet := ColorRect.new()
		planet.material = Art.planet_material(GameDB.shared().worlds[world], 1.4)
		(planet.material as ShaderMaterial).set_shader_parameter("light", Vector2(-0.7, -0.7))
		planet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(planet)
		_planets.append(planet)
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front.bind(scene))
	add_child(_front)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		chosen.emit()


func _process(delta: float) -> void:
	_hover = move_toward(_hover, 1.0 if _inside else 0.0, delta * 6.0)
	for i in _planets.size():
		var reach := _planet_radius(i) * 1.4
		_planets[i].size = Vector2.ONE * reach * 2.0
		_planets[i].position = _planet_at(i) + Vector2(0, _lift()) - Vector2.ONE * reach
	queue_redraw()
	_front.queue_redraw()


func _lift() -> float:
	return (1.0 - rise) * 60.0 - _hover * 14.0


func _planet_radius(index: int) -> float:
	return [23.0, 31.0, 23.0][index] if _planets.size() > 1 else 50.0


func _planet_at(index: int) -> Vector2:
	if _planets.size() > 1:
		return CENTER + Vector2(-66, 34).lerp(Vector2(66, -34), index / 2.0)
	var scene: Dictionary = SCENES[doctrine]
	return CENTER + (Vector2.ZERO if scene.has("around") or not scene.has("stands") and not scene.has("sky") else Vector2(0, 34))


func _draw() -> void:
	draw_set_transform(Vector2(0, _lift()))
	var box := Rect2(Vector2.ZERO, custom_minimum_size)
	draw_style_box(UiTheme.panel(Art.INK_PANEL.lerp(Color("2a2f63"), _hover * 0.6), Art.GOLD.lerp(Art.GOLD_LIGHT, _hover), 26, 3), box)
	draw_style_box(UiTheme.panel(Color(0, 0, 0, 0), Color(Art.GOLD, 0.35), 20, 1), box.grow(-12))
	var time := Time.get_ticks_msec() * 0.001
	for i in 24:
		var ray := Vector2.from_angle(TAU * i / 24.0 + time * 0.06)
		draw_line(CENTER + ray * (FACE + 12.0), CENTER + ray * (FACE + (34.0 if i % 2 == 0 else 24.0)), Color(Art.GOLD, 0.45 + 0.4 * _hover), 2.4, true)
	draw_circle(CENTER, FACE, Color("0d1433"), true, -1.0, true)
	draw_texture_rect(Art.glow(), Rect2(CENTER - Vector2.ONE * FACE, Vector2.ONE * FACE * 2.0), false, Color(Art.GOLD, 0.20 + 0.20 * _hover))
	draw_arc(CENTER, FACE, 0, TAU, 96, Art.GOLD, 3.4, true)
	UiTheme.shared()
	draw_string(UiTheme.display, Vector2(0, 376), tr("DOCTRINE_" + doctrine), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 42, Art.GOLD_LIGHT)
	draw_multiline_string(UiTheme.numbers, Vector2(28, 420), tr("DOCTRINE_HINT_" + doctrine).replace("，", "\n").replace(", ", "\n"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 56, 24, 3, Art.CREAM)
	draw_set_transform(Vector2.ZERO)


func _draw_front(scene: Dictionary) -> void:
	var time := Time.get_ticks_msec() * 0.001
	var shift := Vector2(0, _lift())
	if scene.has("row"):
		var along := Vector2(66, -34).normalized()
		_front.draw_line(shift + CENTER - along * 108.0, shift + CENTER + along * 108.0, Color(Art.GOLD_LIGHT, 0.35 + 0.25 * sin(time * 3.0)), 9.0, true)
		_front.draw_line(shift + CENTER - along * 108.0, shift + CENTER + along * 108.0, Art.GOLD_LIGHT, 2.4, true)
		return
	var center := shift + _planet_at(0)
	var radius := _planet_radius(0)
	var stands: Array = scene.get("stands", [])
	var step := TAU / 8.0 if scene.has("around") else deg_to_rad(50.0 if stands.size() < 5 else 38.0)
	var scale_of := 0.32 if stands.size() < 5 else 0.235
	var first := -PI * 0.5 - step * (stands.size() - 1) * 0.5
	if scene.has("pipes"):
		for i in stands.size() - 1:
			_front.draw_arc(center, radius + 9.0, first + step * i, first + step * (i + 1), 16, Art.GOLD_LIGHT, 5.0, true)
			var t := fposmod(time * 0.7 + i * 0.5, 1.0)
			_front.draw_circle(center + Vector2.from_angle(first + step * (i + t)) * (radius + 9.0), 4.5, Art.CREAM, true, -1.0, true)
	for i in stands.size():
		var angle := first + step * i
		var bob := 1.0 + 0.03 * sin(time * 3.0 + i)
		_front.draw_set_transform(center + Vector2.from_angle(angle) * (radius - 1.0), angle + PI * 0.5, Vector2(scale_of, scale_of * bob))
		_front.draw_texture_rect(Art.tex("buildings/" + stands[i]), Rect2(-96, -208, 192, 224), false)
		if String(stands[i]).begins_with("solar"):
			_front.draw_texture_rect(Art.tex("buildings/solar_head_1"), Rect2(-96, -208, 192, 224), false)
	for i in int(scene.get("ships", 0)):
		var angle := time * 1.1 + TAU * i / float(scene["ships"])
		var orbit := radius + 36.0
		for k in 7:
			_front.draw_set_transform(Vector2.ZERO)
			_front.draw_circle(center + Vector2.from_angle(angle - 0.10 * (k + 2)) * orbit, 4.0 - k * 0.45, Color(Art.TEAL, 0.55 - k * 0.07), true, -1.0, true)
		_front.draw_set_transform(center + Vector2.from_angle(angle) * orbit, angle + PI * 0.5, Vector2.ONE)
		_draw_fit("ships/shuttle", Vector2.ZERO, 38.0)
	_front.draw_set_transform(Vector2.ZERO)
	if scene.has("sky"):
		var lone := stands.is_empty()
		var tint := Art.SURGE if scene["sky"] == "ui/bolt" else Art.GOLD_LIGHT if String(scene["sky"]).begins_with("ui/") else Color.WHITE
		var at := shift + CENTER + (Vector2(44, -46) if lone else Vector2(0, -84))
		_front.draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * 40, Vector2.ONE * 80), false, Color(tint, 0.35))
		_draw_fit(scene["sky"], at + Vector2(0, 3.0 * sin(time * 2.0)), 52.0 if lone else 44.0, tint)


func _draw_fit(texture: String, at: Vector2, extent: float, tint: Color = Color.WHITE) -> void:
	var picture := Art.tex(texture)
	var source := picture.get_size()
	var fit := Vector2.ONE * extent * (source / maxf(source.x, source.y))
	_front.draw_texture_rect(picture, Rect2(at - fit * 0.5, fit), false, tint)
