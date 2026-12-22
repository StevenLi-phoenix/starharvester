class_name DoctrineCard
extends Control

signal chosen

var doctrine: String = ""
var rise: float = 0.0
var _hover: float = 0.0
var _inside: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(340, 500)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		_inside = true
		Sfx.play("hover"))
	mouse_exited.connect(func() -> void: _inside = false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		chosen.emit()


func _process(delta: float) -> void:
	_hover = move_toward(_hover, 1.0 if _inside else 0.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var lift := (1.0 - rise) * 60.0 - _hover * 14.0
	draw_set_transform(Vector2(0, lift))
	var box := Rect2(Vector2.ZERO, custom_minimum_size)
	draw_style_box(UiTheme.panel(Art.INK_PANEL.lerp(Color("2a2f63"), _hover * 0.6), Art.GOLD.lerp(Art.GOLD_LIGHT, _hover), 26, 3), box)
	draw_style_box(UiTheme.panel(Color(0, 0, 0, 0), Color(Art.GOLD, 0.35), 20, 1), box.grow(-12))
	var center := Vector2(box.size.x * 0.5, 188)
	var time := Time.get_ticks_msec() * 0.001
	for i in 24:
		var ray := Vector2.from_angle(TAU * i / 24.0 + time * 0.06)
		draw_line(center + ray * 112.0, center + ray * (136.0 if i % 2 == 0 else 126.0), Color(Art.GOLD, 0.45 + 0.4 * _hover), 2.4, true)
	draw_texture_rect(Art.glow(), Rect2(center - Vector2.ONE * 170, Vector2.ONE * 340), false, Color(Art.GOLD, 0.16 + 0.22 * _hover))
	draw_circle(center, 98, Color(Art.INK, 0.9), true, -1.0, true)
	draw_arc(center, 98, 0, TAU, 96, Art.GOLD, 3.4, true)
	draw_texture_rect(Art.tex(Art.DOCTRINE_ICONS.get(doctrine, "ui/star")), Rect2(center - Vector2.ONE * 56, Vector2.ONE * 112), false, Art.GOLD_LIGHT)
	UiTheme.shared()
	draw_string(UiTheme.display, Vector2(0, 366), tr("DOCTRINE_" + doctrine), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 42, Art.GOLD_LIGHT)
	draw_multiline_string(UiTheme.numbers, Vector2(30, 414), tr("DOCTRINE_HINT_" + doctrine), HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 60, 22, 3, Art.CREAM)
	draw_set_transform(Vector2.ZERO)
