class_name NamePlate
extends Control
## Below a focused planet: its name, how much power it has, and what it is good at.

var session: GameSession
var space: SpaceView
var _alpha: float = 0.0
var _ratio: float = 0.0


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var on := session.sim != null and space.rig.focus >= 0
	_alpha = move_toward(_alpha, 1.0 if on else 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0 or space.rig.focus < 0:
		return
	var sim := session.sim
	var world := sim.worlds[space.rig.focus]
	var center := Vector2(size.x * 0.5, size.y - 62.0)
	var name_text := tr("WORLD_" + world.def.id)
	UiTheme.shared()
	var font := UiTheme.display
	var width := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	draw_style_box(UiTheme.panel(Color(Art.INK, 0.94 * _alpha), Color(Art.GOLD, 0.0), 30, 0), Rect2(center + Vector2(-235, -46), Vector2(470, 92)))
	draw_string_outline(font, center + Vector2(-width * 0.5, 0), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 10, Color(Art.INK, 0.8 * _alpha))
	draw_string(font, center + Vector2(-width * 0.5, 0), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(Art.GOLD_LIGHT, _alpha))
	if not world.colonized:
		return
	var supply := sim.economy.power_supply[world.index]
	var demand := sim.economy.power_demand[world.index]
	_ratio = lerpf(_ratio, clampf(demand / maxf(supply, 0.1), 0.0, 1.25), 0.15)
	var over := _ratio > 1.0
	var text := "%d / %d" % [roundi(demand), roundi(supply)]
	var wide := UiTheme.numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	# Light nobody needs drives the machines harder.
	var beam := sim.economy.sphere_bonus(world.index)
	var extra := "+%d%%" % roundi(beam * 100.0) if beam > 0.005 else ""
	var extra_wide := UiTheme.numbers.get_string_size(extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 38.0 if extra != "" else 0.0
	wide += extra_wide
	# Plug, bar and number are centred as one.
	var bar := Rect2(center + Vector2(40.0 - (260.0 + wide) * 0.5, 18), Vector2(206, 10))
	var color := Art.CORAL if over else Art.GOLD_LIGHT if _ratio > 0.85 else Art.TEAL
	draw_line(bar.position + Vector2(0, 5), bar.position + Vector2(206, 5), Color(Art.INK, 0.9 * _alpha), 14.0, true)
	draw_line(bar.position + Vector2(0, 5), bar.position + Vector2(maxf(1.0, 206.0 * minf(_ratio, 1.0)), 5), Color(color, _alpha), 8.0, true)
	var bolt := 26.0 * (1.0 + (0.18 * sin(Time.get_ticks_msec() * 0.012) if over else 0.0))
	draw_texture_rect(Art.tex("ui/power"), Rect2(bar.position + Vector2(-34 - bolt * 0.5 + 8, 5 - bolt * 0.5), Vector2.ONE * bolt), false, Color(color, _alpha))
	draw_string(UiTheme.numbers, bar.position + Vector2(220, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Art.MUTED if not over else Art.CORAL, _alpha))
	if extra != "":
		var at := bar.position + Vector2(220.0 + wide - extra_wide + 14.0, 12)
		draw_texture_rect(Art.tex("ui/sphere"), Rect2(at + Vector2(0, -19), Vector2.ONE * 23.0), false, Color(Art.GOLD_LIGHT, _alpha))
		draw_string(UiTheme.numbers, at + Vector2(27, 0), extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(Art.GOLD_LIGHT, _alpha))
