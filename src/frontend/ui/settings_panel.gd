class_name SettingsPanel
extends Control

signal closed
signal title_requested
signal language_changed

var in_game: bool = false
var _panel: PanelContainer
var _body: VBoxContainer


func _ready() -> void:
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_panel = PanelContainer.new()
	var style := UiTheme.panel(Color(Art.INK_PANEL, 0.98), Art.GOLD, 26, 3)
	style.set_content_margin_all(38)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 26)
	_panel.add_child(_body)


func open(p_in_game: bool) -> void:
	in_game = p_in_game
	visible = true
	_build()
	Sfx.play("open")


func close() -> void:
	if visible:
		visible = false
		Settings.save_file()
		Sfx.play("pick", 0.9)
		closed.emit()


func _build() -> void:
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_slider("ui/sound", Settings.sound, func(value: float) -> void:
		Settings.sound = value
		Sfx.play("tap")))
	_body.add_child(_slider("ui/music", Settings.music, func(value: float) -> void: Settings.music = value))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	var language := Medallion.make(Art.tex("ui/language"), 84.0, func() -> void:
		Settings.language = "en" if Settings.language == "zh" else "zh"
		TranslationServer.set_locale(Settings.language)
		language_changed.emit()
		_build())
	language.badge = "中" if Settings.language == "zh" else "EN"
	language.badge_color = Art.GOLD
	row.add_child(language)
	var screen := Medallion.make(Art.tex("ui/fullscreen"), 84.0)
	screen.rim = Art.GOLD_LIGHT if Settings.fullscreen else Art.GOLD_DARK
	screen.tint = Art.GOLD_LIGHT if Settings.fullscreen else Color.WHITE
	screen.pressed.connect(func() -> void:
		Settings.fullscreen = not Settings.fullscreen
		Settings.apply_window()
		_build())
	row.add_child(screen)
	var calm := Medallion.make(Art.tex("ui/spark"), 84.0)
	calm.mark = Art.tex("ui/close") if Settings.reduce_motion else null
	calm.mark_tint = Art.CORAL
	calm.pressed.connect(func() -> void:
		Settings.reduce_motion = not Settings.reduce_motion
		_build())
	row.add_child(calm)
	_body.add_child(row)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 22)
	if in_game:
		bottom.add_child(Medallion.make(Art.tex("ui/home"), 72.0, func() -> void:
			close()
			title_requested.emit()))
	var done := Medallion.make(Art.tex("ui/check"), 84.0, close)
	done.tint = Art.TEAL
	bottom.add_child(done)
	_body.add_child(bottom)
	_panel.reset_size()


func _slider(icon: String, value: float, changed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.add_child(UiTheme.icon(Art.tex(icon), 46, Art.GOLD_LIGHT))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(340, 46)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(changed)
	row.add_child(slider)
	return row


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if visible:
		_panel.position = (size - _panel.size) * 0.5
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.027, 0.075, 0.72))
