class_name TitleScreen
extends Control

signal continue_requested
signal new_requested
signal settings_requested
signal quit_requested

var can_continue: bool = false
var _row: HBoxContainer
var _confirm: float = 0.0
var _age: float = 0.0
var _new: Medallion


func _ready() -> void:
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 34)
	add_child(_row)
	refresh()


func refresh() -> void:
	for child in _row.get_children():
		child.queue_free()
	_confirm = 0.0
	if can_continue:
		var resume := Medallion.make(Art.tex("ui/play"), 132.0, func() -> void: continue_requested.emit())
		resume.tint = Art.GOLD_LIGHT
		resume.calling = true
		_row.add_child(_labelled(resume, "TITLE_CONTINUE"))
	_new = Medallion.make(Art.tex("ui/star") if can_continue else Art.tex("ui/play"), 96.0 if can_continue else 132.0, _press_new)
	_new.tint = Art.GOLD_LIGHT
	_new.calling = not can_continue
	_row.add_child(_labelled(_new, "TITLE_NEW"))
	_row.add_child(_labelled(Medallion.make(Art.tex("ui/gear"), 96.0, func() -> void: settings_requested.emit()), "TITLE_SETTINGS"))
	_row.add_child(_labelled(Medallion.make(Art.tex("ui/exit"), 96.0, func() -> void: quit_requested.emit()), "TITLE_QUIT"))


func _labelled(button: Medallion, key: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 14)
	column.add_child(button)
	var text := UiTheme.title(key, 26, Art.CREAM)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)
	return column


## Starting over with a save present takes a second press.
func _press_new() -> void:
	if can_continue and _confirm <= 0.0:
		_confirm = 4.0
		_new.refuse()
		_new.icon = Art.tex("ui/check")
		_new.tint = Art.CORAL
		return
	new_requested.emit()


func _process(delta: float) -> void:
	_age += delta
	if _confirm > 0.0:
		_confirm -= delta
		if _confirm <= 0.0:
			_new.icon = Art.tex("ui/star")
			_new.tint = Art.GOLD_LIGHT
	_row.position = Vector2((size.x - _row.size.x) * 0.5, size.y - _row.size.y - 84.0)
	queue_redraw()


func _draw() -> void:
	UiTheme.shared()
	var rise := 1.0 - pow(1.0 - clampf(_age / 1.4, 0.0, 1.0), 3.0)
	var center := Vector2(size.x * 0.5, size.y * 0.235)
	var shade := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, size.y * 0.5), Vector2(0, size.y * 0.5)])
	draw_polygon(shade, PackedColorArray([Color(Art.INK, 0.8), Color(Art.INK, 0.8), Color(Art.INK, 0), Color(Art.INK, 0)]))
	var floor_y := size.y * 0.62
	draw_polygon(PackedVector2Array([Vector2(0, floor_y), Vector2(size.x, floor_y), size, Vector2(0, size.y)]), PackedColorArray([Color(Art.INK, 0), Color(Art.INK, 0), Color(Art.INK, 0.85), Color(Art.INK, 0.85)]))
	var chinese := TranslationServer.get_locale().begins_with("zh")
	var title := tr("GAME_TITLE")
	var title_size := 148 if chinese else 124
	var width := UiTheme.display.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var at := center + Vector2(-width * 0.5, title_size * 0.34 + (1.0 - rise) * 30.0)
	draw_string(UiTheme.display, at + Vector2(0, 7), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(Art.GOLD_DARK, 0.9 * rise))
	draw_string(UiTheme.display, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(Art.GOLD_LIGHT, rise))
	var sub := tr("GAME_SUBTITLE")
	var sub_width := UiTheme.display.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var sub_at := center + Vector2(0, title_size * 0.34 + 62)
	draw_string(UiTheme.display, sub_at + Vector2(-sub_width * 0.5, 0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(Art.CREAM, 0.85 * rise))
	for side: float in [-1.0, 1.0]:
		var from := sub_at + Vector2(side * (sub_width * 0.5 + 24), -11)
		draw_line(from, from + Vector2(side * 190 * rise, 0), Color(Art.GOLD, 0.8 * rise), 2.0, true)
		draw_circle(from + Vector2(side * 190 * rise, 0), 4.5, Color(Art.GOLD_LIGHT, rise), true, -1.0, true)
