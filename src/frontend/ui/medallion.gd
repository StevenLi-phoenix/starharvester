class_name Medallion
extends Control
## The one button of the game: a round enamel badge with a brass rim. A second
## arc around the rim shows progress or how much of the price is in stock.

signal pressed
signal hovered(inside: bool)

var icon: Texture2D
var tint: Color = Color.WHITE
var face: Color = Color(Art.INK_PANEL, 0.96)
var rim: Color = Art.GOLD
var icon_scale: float = 0.60
## Small second glyph at the lower right.
var mark: Texture2D
var mark_tint: Color = Art.GOLD_LIGHT
## -1 hides the arc.
var progress: float = -1.0
var progress_color: Color = Art.GOLD_LIGHT
var badge: String = ""
var badge_color: Color = Art.CORAL
var enabled: bool = true
var dimmed: bool = false
## Slowly breathes to attract the eye.
var calling: bool = false
var key_hint: String = ""

var _hover: float = 0.0
var _press: float = 0.0
var _is_hover: bool = false
var _is_down: bool = false
var _shake: float = 0.0
var _shown_progress: float = 0.0
var _pop: float = 0.0
var _look: Array = []


static func make(texture: Texture2D, diameter: float, on_press: Callable = Callable()) -> Medallion:
	var button := Medallion.new()
	button.icon = texture
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.size = Vector2(diameter, diameter)
	if on_press.is_valid():
		button.pressed.connect(on_press)
	return button


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	_shown_progress = maxf(progress, 0.0)


func _set_hover(inside: bool) -> void:
	_is_hover = inside
	if not inside:
		_is_down = false
	if inside and enabled:
		Sfx.play("hover")
	hovered.emit(inside)


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= minf(size.x, size.y) * 0.5 + 4.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_is_down = true
		elif _is_down:
			_is_down = false
			if enabled:
				_pop = 1.0
				pressed.emit()
			else:
				refuse()


## Little head-shake for "not possible right now".
func refuse() -> void:
	_shake = 1.0
	Sfx.play("deny")


func celebrate() -> void:
	_pop = 1.0


func _process(delta: float) -> void:
	var before := [_hover, _press, _shake, _shown_progress, _pop]
	_hover = move_toward(_hover, 1.0 if _is_hover and enabled else 0.0, delta * 9.0)
	_press = move_toward(_press, 1.0 if _is_down else 0.0, delta * 16.0)
	_shake = move_toward(_shake, 0.0, delta * 3.2)
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	_shown_progress = lerpf(_shown_progress, clampf(progress, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	var look := [icon, tint, face, rim, icon_scale, mark, mark_tint, progress < 0.0, progress_color, badge, badge_color, dimmed, calling]
	if calling or look != _look or before != [_hover, _press, _shake, _shown_progress, _pop]:
		_look = look
		queue_redraw()


func _draw() -> void:
	var radius := minf(size.x, size.y) * 0.5
	var time := Time.get_ticks_msec() * 0.001
	var breathing := 0.5 + 0.5 * sin(time * 4.0) if calling else 0.0
	var grow := 1.0 + 0.07 * _hover - 0.08 * _press + 0.03 * breathing + 0.10 * sin(_pop * PI)
	var center := size * 0.5 + Vector2(sin(_shake * 24.0) * _shake * 7.0, 0.0)
	draw_set_transform(center, 0.0, Vector2(grow, grow))
	var alpha := 0.42 if dimmed else 1.0

	if calling:
		draw_circle(Vector2.ZERO, radius + 5.0 + 9.0 * breathing, Color(Art.GOLD_LIGHT, 0.20 * (1.0 - breathing) + 0.08), true, -1.0, true)
	draw_circle(Vector2(0, 3), radius, Color(0, 0, 0, 0.30 * alpha), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius - 1.0, Color(face.lerp(Color.WHITE, 0.10 * _hover), face.a), true, -1.0, true)
	# Sheen on the upper half of the enamel.
	draw_arc(Vector2.ZERO, radius - 7.0, PI * 1.12, PI * 1.62, 18, Color(1, 1, 1, 0.13 * alpha), 3.0, true)
	draw_arc(Vector2.ZERO, radius - 2.0, 0.0, TAU, 64, Color(rim.lerp(Art.GOLD_LIGHT, _hover), alpha), 2.6, true)
	if progress >= 0.0:
		draw_arc(Vector2.ZERO, radius - 2.0, 0.0, TAU, 64, Color(Art.INK.lerp(rim, 0.38), 0.95 * alpha), 5.5, true)
		if _shown_progress > 0.004:
			draw_arc(Vector2.ZERO, radius - 2.0, -PI * 0.5, -PI * 0.5 + TAU * _shown_progress, 64, Color(progress_color, alpha), 5.5, true)

	if icon != null:
		var box := Vector2.ONE * radius * 2.0 * icon_scale
		var source := icon.get_size()
		var fit := box * (source / maxf(source.x, source.y))
		draw_texture_rect(icon, Rect2(-fit * 0.5, fit), false, Color(tint, tint.a * alpha))
	if mark != null:
		var at := Vector2(radius, radius) * 0.62
		var mark_size := radius * 0.62
		draw_circle(at, mark_size * 0.72, Art.INK, true, -1.0, true)
		draw_texture_rect(mark, Rect2(at - Vector2.ONE * mark_size * 0.5, Vector2.ONE * mark_size), false, Color(mark_tint, alpha))
	if badge != "":
		_draw_badge(radius)
	if key_hint != "" and _hover > 0.0:
		var font := UiTheme.numbers
		draw_string(font, Vector2(-radius, radius + 20.0), key_hint, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 15, Color(Art.MUTED, _hover))


func _draw_badge(radius: float) -> void:
	var font := UiTheme.numbers
	var font_size := int(clampf(radius * 0.52, 14.0, 22.0))
	var width := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var half := maxf(width * 0.5 + 6.0, font_size * 0.66)
	var at := Vector2(radius * 0.70, -radius * 0.70)
	var height := font_size * 0.66
	draw_line(at - Vector2(half - height, 0), at + Vector2(half - height, 0) + Vector2(0.01, 0), badge_color, height * 2.0, true)
	draw_circle(at - Vector2(half - height, 0), height, badge_color, true, -1.0, true)
	draw_circle(at + Vector2(half - height, 0), height, badge_color, true, -1.0, true)
	draw_string(font, at + Vector2(-width * 0.5, font_size * 0.35), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Art.INK)
