class_name SettingsPanel
extends Control

signal closed
signal title_requested
signal language_changed

const BUTTON := 84.0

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
	style.set_content_margin_all(40)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 24)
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
	# Leaving at once, so that the panel is measured without them.
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var heading := UiTheme.title(tr("TITLE_SETTINGS"), 38)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(heading)
	_body.add_child(_slider("ui/sound", "SETTING_SOUND", Settings.sound, func(value: float) -> void:
		Settings.sound = value
		Sfx.play("tap")))
	_body.add_child(_slider("ui/music", "SETTING_MUSIC", Settings.music, func(value: float) -> void: Settings.music = value))

	var language := _button("ui/language", "SETTING_LANGUAGE", func() -> void:
		Settings.language = "en" if Settings.language == "zh" else "zh"
		TranslationServer.set_locale(Settings.language)
		language_changed.emit()
		_build())
	var screen := _button("ui/fullscreen", "SETTING_FULLSCREEN" if Settings.fullscreen else "SETTING_WINDOW", func() -> void:
		Settings.fullscreen = not Settings.fullscreen
		Settings.apply_window()
		_build())
	var calm := _button("ui/spark", "SETTING_CALM" if Settings.reduce_motion else "SETTING_MOTION", func() -> void:
		Settings.reduce_motion = not Settings.reduce_motion
		_build())
	if Settings.reduce_motion:
		calm.mark = Art.tex("ui/close")
		calm.mark_tint = Art.CORAL
	_body.add_child(_row([language, screen, calm]))

	var done := _button("ui/check", "SETTING_DONE", close)
	done.tint = Art.TEAL
	var bottom: Array[Medallion] = [done]
	if in_game:
		bottom.push_front(_button("ui/home", "SETTING_HOME", func() -> void:
			close()
			title_requested.emit()))
	_body.add_child(_row(bottom))
	_panel.reset_size()


func _button(icon: String, words: String, action: Callable) -> Medallion:
	var button := Medallion.make(Art.tex(icon), BUTTON, action)
	button.icon_scale = 0.54
	button.tint = Art.GOLD_LIGHT
	button.caption = tr(words)
	button.caption_stays = true
	button.caption_size = 21
	return button


## The captions hang below the buttons, so each row leaves room for them.
func _row(buttons: Array[Medallion]) -> MarginContainer:
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_bottom", 24)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 56)
	for button in buttons:
		row.add_child(button)
	room.add_child(row)
	return room


func _slider(icon: String, words: String, value: float, changed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.add_child(UiTheme.icon(Art.tex(icon), 44, Art.GOLD_LIGHT))
	var name_of := UiTheme.label(tr(words), 23)
	name_of.custom_minimum_size.x = 70
	row.add_child(name_of)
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
		_panel.position = ((size - _panel.size) * 0.5).round()
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.027, 0.075, 0.72))
