class_name TitleScreen
extends Control

signal continue_requested
signal new_requested
signal settings_requested
signal quit_requested
signal earlier_requested(stamp: String)

var can_continue: bool = false
## What the saved game looks like, and the systems left before it.
var current: Dictionary = {}
var earlier: Array[Dictionary] = []
var _row: HBoxContainer
var _shelf: VBoxContainer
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
	_shelf = VBoxContainer.new()
	_shelf.add_theme_constant_override("separation", 16)
	add_child(_shelf)
	refresh()


func refresh() -> void:
	for box: Container in [_row, _shelf]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if can_continue:
		var resume := Medallion.make(Art.tex("ui/play"), 132.0, func() -> void: continue_requested.emit())
		resume.tint = Art.GOLD_LIGHT
		resume.calling = true
		if not current.is_empty():
			resume.caption = _progress_text(current)
			resume.caption_stays = true
			resume.caption_side = SIDE_TOP
			resume.caption_size = 22
			resume.progress = _progress(current)
		_row.add_child(_labelled(resume, "TITLE_CONTINUE"))
	_new = Medallion.make(Art.tex("ui/star") if can_continue else Art.tex("ui/play"), 96.0 if can_continue else 132.0, func() -> void: new_requested.emit())
	_new.tint = Art.GOLD_LIGHT
	_new.calling = not can_continue
	_row.add_child(_labelled(_new, "TITLE_NEW"))
	_row.add_child(_labelled(Medallion.make(Art.tex("ui/gear"), 96.0, func() -> void: settings_requested.emit()), "TITLE_SETTINGS"))
	_row.add_child(_labelled(Medallion.make(Art.tex("ui/exit"), 96.0, func() -> void: quit_requested.emit()), "TITLE_QUIT"))


	_fill_shelf()


## Starting over costs nothing: earlier systems stay here and can be gone back to.
func _fill_shelf() -> void:
	if earlier.is_empty():
		return
	_shelf.add_child(UiTheme.title("TITLE_EARLIER", 24, Art.CREAM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	_shelf.add_child(row)
	for entry in earlier:
		var button := Medallion.make(Art.tex("ui/sphere" if entry["panels"] > 0 else "ui/emblem"), 72.0, func() -> void: earlier_requested.emit(entry["stamp"]))
		button.tint = Art.GOLD_LIGHT
		button.progress = _progress(entry)
		button.caption = Art.time_text(entry["seconds"])
		button.caption_stays = true
		row.add_child(button)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	_shelf.add_child(gap)


func _progress(entry: Dictionary) -> float:
	return float(entry["panels"]) / GameDB.shared().balance.dyson_panels


func _progress_text(entry: Dictionary) -> String:
	return Art.time_text(entry["seconds"])


func _labelled(button: Medallion, key: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 14)
	column.add_child(button)
	var text := UiTheme.title(key, 26, Art.CREAM)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)
	return column


func _process(delta: float) -> void:
	_age += delta
	_row.position = Vector2((size.x - _row.size.x) * 0.5, size.y - _row.size.y - 84.0)
	if _shelf.size != _shelf.get_combined_minimum_size():
		_shelf.reset_size()
	_shelf.position = Vector2(64.0, size.y - _shelf.size.y - 84.0)
	queue_redraw()


func _draw() -> void:
	UiTheme.shared()
	var rise := 1.0 - pow(1.0 - clampf(_age / 1.4, 0.0, 1.0), 3.0)
	var center := Vector2(size.x * 0.5, size.y * 0.235)
	var shade := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, size.y * 0.5), Vector2(0, size.y * 0.5)])
	draw_polygon(shade, PackedColorArray([Color(Art.INK, 0.8), Color(Art.INK, 0.8), Color(Art.INK, 0), Color(Art.INK, 0)]))
	var floor_y := size.y * 0.62
	draw_polygon(PackedVector2Array([Vector2(0, floor_y), Vector2(size.x, floor_y), size, Vector2(0, size.y)]), PackedColorArray([Color(Art.INK, 0), Color(Art.INK, 0), Color(Art.INK, 0.85), Color(Art.INK, 0.85)]))
	if not earlier.is_empty():
		draw_style_box(UiTheme.panel(Color(Art.INK, 0.72), Color(Art.GOLD, 0.35), 22, 1), Rect2(_shelf.position, _shelf.size).grow_individual(24, 14, 24, 10))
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
