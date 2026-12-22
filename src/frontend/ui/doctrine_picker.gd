class_name DoctrinePicker
extends Control
## Three cards, keep one. Permanent, so each gets a big picture and one line.

signal closed
signal chosen(id: String)

var session: GameSession
var _row: HBoxContainer
var _tier: int = -1
var _open: float = 0.0


func setup(p_session: GameSession) -> void:
	session = p_session
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 44)
	add_child(_row)


func open() -> void:
	var tiers := session.sim.open_doctrine_tiers()
	if tiers.is_empty():
		return
	_tier = tiers[0]
	# Leaving at once, or the new cards would share the row with the old ones.
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for def in session.sim.db.doctrines:
		if def.tier == _tier:
			_row.add_child(_card(def))
	_row.reset_size()
	visible = true
	_open = 0.0
	Sfx.play("chart")


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _card(def: DoctrineDef) -> Control:
	var card := DoctrineCard.new()
	card.doctrine = def.id
	card.chosen.connect(func() -> void:
		if session.sim.choose_doctrine(def.id):
			Sfx.play("doctrine")
			close()
			chosen.emit(def.id))
	return card


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if not visible:
		return
	_open = move_toward(_open, 1.0, delta * 3.0)
	_row.position = (size - _row.size) * 0.5 + Vector2(0, 46)
	for i in _row.get_child_count():
		var card := _row.get_child(i) as Control
		var t := clampf(_open * 1.8 - i * 0.28, 0.0, 1.0)
		card.modulate.a = t
		card.set("rise", 1.0 - pow(1.0 - t, 3.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.027, 0.075, 0.86 * _open))
	UiTheme.shared()
	var top := _row.position.y - 96.0
	draw_string(UiTheme.display, Vector2(0, top), tr("DOCTRINE_PICK"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 58, Color(Art.GOLD_LIGHT, _open))
	draw_string(UiTheme.numbers, Vector2(0, top + 42), tr("DOCTRINE_ONCE"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 25, Color(Art.CREAM, 0.85 * _open))
