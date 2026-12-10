extends HBoxContainer

const TIME_SCALES := [0.0, 1.0, 2.0, 5.0, 10.0, 50.0, 100.0, 500.0]
const APPROXIMATE_THRESHOLD := 100.0

@onready var time_label: Label = $TimeLabel
@onready var mode_label: Label = $ModeLabel

var _current_scale_index := 1


func _ready() -> void:
	for i in TIME_SCALES.size():
		var btn := Button.new()
		if TIME_SCALES[i] == 0.0:
			btn.text = "⏸"
		else:
			btn.text = "%gx" % TIME_SCALES[i]
		btn.pressed.connect(_on_scale_button.bind(i))
		add_child(btn)
		move_child(btn, i)

	time_label = Label.new()
	time_label.name = "TimeLabel"
	add_child(time_label)

	mode_label = Label.new()
	mode_label.name = "ModeLabel"
	add_child(mode_label)

	_apply_scale(_current_scale_index)


func _on_scale_button(index: int) -> void:
	_current_scale_index = index
	_apply_scale(index)


func _apply_scale(index: int) -> void:
	var scale: float = TIME_SCALES[index]
	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return

	if scale == 0.0:
		game_world.paused = true
	else:
		game_world.paused = false
		game_world.time_scale = scale

	if scale >= APPROXIMATE_THRESHOLD:
		mode_label.text = "⚡ 近似模式"
	else:
		mode_label.text = ""


func _process(_delta: float) -> void:
	var game_world := get_node_or_null("/root/GameWorld")
	if game_world == null:
		return
	time_label.text = _format_game_time(game_world.game_time)


func _format_game_time(seconds: float) -> String:
	var days := int(seconds / 86400.0)
	var hours := int(fmod(seconds, 86400.0) / 3600.0)
	var mins := int(fmod(seconds, 3600.0) / 60.0)
	var secs := int(fmod(seconds, 60.0))
	if days > 0:
		return "Day %d  %02d:%02d:%02d" % [days + 1, hours, mins, secs]
	return "%02d:%02d:%02d" % [hours, mins, secs]
