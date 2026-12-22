class_name Medallion
extends Control
## The one button of the game: a round enamel badge with a brass rim. A second
## arc around the rim shows progress or how much of the price is in stock.

signal pressed
signal hovered(inside: bool)
## Again and again while the button is held, when it `repeats`. Whoever listens
## and does something says so with `spend_hold`; otherwise it stays a click.
signal repeated

const REPEAT_AFTER := 0.45
const REPEAT_EVERY := 0.20

var icon: Texture2D
var tint: Color = Color.WHITE
var face: Color = Color(Art.INK_PANEL, 0.96)
var rim: Color = Art.GOLD
var icon_scale: float = 0.60
## Small second glyph at the lower right, or a numeral in its place.
var mark: Texture2D
var numeral: String = ""
var mark_tint: Color = Art.GOLD_LIGHT
## -1 hides the arc.
var progress: float = -1.0
var progress_color: Color = Art.GOLD_LIGHT
## Share of the price in stock; -1 when it has none. Like a blueprint on the
## ground the picture fills from its foot; the button itself is always ready.
var price: float = -1.0
var badge: String = ""
var badge_color: Color = Art.CORAL
var enabled: bool = true
var repeats: bool = false
var dimmed: bool = false
## Slowly breathes to attract the eye.
var calling: bool = false
var key_hint: String = ""
## A name shown below while pointed at, or all the time.
var caption: String = ""
var caption_stays: bool = false
var caption_side: Side = SIDE_BOTTOM
## Keep the whole name on the screen; off for buttons that scroll.
var caption_clamped: bool = true
var caption_size: int = 19
var caption_color: Color = Art.CREAM
## Drawn in front of the caption.
var caption_icon: Texture2D
## The first words of the caption that stand out in coral.
var caption_alarm: String = ""

## A live miniature of a world instead of an icon; -1 for none.
var world_face: int = -1:
	set(value):
		if value != world_face:
			world_face = value
			_dress()
## 0..1: how much of the miniature's colours shows.
var reveal: float = 1.0

var _planet: ColorRect
var _hover: float = 0.0
var _press: float = 0.0
var _is_hover: bool = false
var _is_down: bool = false
var _shake: float = 0.0
var _held: float = 0.0
var _has_repeated: bool = false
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
			_held = 0.0
			_has_repeated = false
		elif _is_down:
			_is_down = false
			if _has_repeated:
				pass
			elif enabled:
				_pop = 1.0
				pressed.emit()
			else:
				refuse()


func spend_hold() -> void:
	_has_repeated = true


func is_held() -> bool:
	return _is_down


## Little head-shake for "not possible right now".
func refuse() -> void:
	_shake = 1.0
	Sfx.play("deny")


func celebrate() -> void:
	_pop = 1.0


func _dress() -> void:
	if _planet != null:
		_planet.queue_free()
		_planet = null
	if world_face < 0:
		return
	_planet = ColorRect.new()
	_planet.material = Art.planet_material(GameDB.shared().worlds[world_face], 1.15)
	(_planet.material as ShaderMaterial).set_shader_parameter("light", Vector2(-0.8, -0.6))
	_planet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_planet)


func _place_planet() -> void:
	var inset := size * 0.17
	_planet.position = inset
	_planet.size = size - inset * 2.0
	_planet.pivot_offset = _planet.size * 0.5
	_planet.scale = Vector2.ONE * (1.0 + 0.07 * _hover - 0.08 * _press)
	_planet.modulate.a = 0.6 if dimmed else 1.0
	(_planet.material as ShaderMaterial).set_shader_parameter("reveal", reveal)


func _process(delta: float) -> void:
	if _planet != null:
		_place_planet()
	if repeats and _is_down and enabled:
		_held += delta
		if _held >= REPEAT_AFTER:
			_held -= REPEAT_EVERY
			repeated.emit()
	var before := [_hover, _press, _shake, _shown_progress, _pop]
	_hover = move_toward(_hover, 1.0 if _is_hover and enabled else 0.0, delta * 9.0)
	_press = move_toward(_press, 1.0 if _is_down else 0.0, delta * 16.0)
	_shake = move_toward(_shake, 0.0, delta * 3.2)
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	_shown_progress = lerpf(_shown_progress, clampf(progress, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	var look := [icon, tint, face, rim, icon_scale, mark, mark_tint, progress < 0.0, price, progress_color, badge, badge_color, dimmed, calling, caption, caption_color, caption_icon, caption_alarm, numeral]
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
	var alpha := 0.55 if dimmed else 1.0

	if calling:
		draw_circle(Vector2.ZERO, radius + 5.0 + 9.0 * breathing, Color(Art.GOLD_LIGHT, 0.20 * (1.0 - breathing) + 0.08), true, -1.0, true)
	draw_circle(Vector2(0, 3), radius, Color(0, 0, 0, 0.30 * alpha), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius - 1.0, Color(face.lerp(Color.WHITE, 0.10 * _hover), face.a), true, -1.0, true)
	# Sheen on the upper half of the enamel.
	draw_arc(Vector2.ZERO, radius - 7.0, PI * 1.12, PI * 1.62, 18, Color(1, 1, 1, 0.13 * alpha), 3.0, true)
	var edge := rim.lerp(Art.GOLD_LIGHT, 1.0 if price >= 1.0 else _hover)
	if price >= 0.0 and price < 1.0:
		edge = Art.BLUEPRINT.lerp(Color.WHITE, 0.6 * _hover)
	draw_arc(Vector2.ZERO, radius - 2.0, 0.0, TAU, 64, Color(edge, alpha), 5.0 if price >= 1.0 else 2.6, true)
	if progress >= 0.0:
		draw_arc(Vector2.ZERO, radius - 2.0, 0.0, TAU, 64, Color(Art.INK.lerp(rim, 0.38), 0.95 * alpha), 5.5, true)
		if _shown_progress > 0.004:
			draw_arc(Vector2.ZERO, radius - 2.0, -PI * 0.5, -PI * 0.5 + TAU * _shown_progress, 64, Color(progress_color, alpha), 5.5, true)

	if icon != null and _planet == null:
		var box := Vector2.ONE * radius * 2.0 * icon_scale
		var source := icon.get_size()
		var fit := box * (source / maxf(source.x, source.y))
		if price >= 0.0 and price < 1.0:
			var empty := 1.0 - price
			draw_texture_rect(icon, Rect2(-fit * 0.5, fit), false, Color(Art.BLUEPRINT, 0.80 * alpha))
			draw_texture_rect_region(icon, Rect2(-fit.x * 0.5, fit.y * (empty - 0.5), fit.x, fit.y * price), Rect2(0.0, source.y * empty, source.x, source.y * price), Color(tint, tint.a * alpha))
		else:
			draw_texture_rect(icon, Rect2(-fit * 0.5, fit), false, Color(tint, tint.a * alpha))
	if mark != null:
		var at := Vector2(radius, radius) * 0.62
		var mark_size := radius * 0.62
		draw_circle(at, mark_size * 0.72, Art.INK, true, -1.0, true)
		draw_texture_rect(mark, Rect2(at - Vector2.ONE * mark_size * 0.5, Vector2.ONE * mark_size), false, Color(mark_tint, alpha))
	elif numeral != "":
		var at := Vector2(radius, radius) * 0.64
		var size_of := int(radius * 0.54)
		var wide := UiTheme.numbers.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of).x
		draw_circle(at, radius * 0.40, Art.INK, true, -1.0, true)
		draw_string(UiTheme.numbers, at + Vector2(-wide * 0.5, size_of * 0.35), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of, Color(mark_tint, alpha))
	if badge != "":
		_draw_badge(radius)
	_draw_caption(radius)


func _draw_caption(radius: float) -> void:
	var strength := 1.0 if caption_stays else _hover
	if strength <= 0.0 or caption + key_hint == "":
		return
	UiTheme.shared()
	var font := UiTheme.numbers
	var alarm := font.get_string_size(caption_alarm, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x if caption_alarm != "" else 0.0
	var words := alarm + font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x
	var key := font.get_string_size(key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var gap := 9.0 if caption != "" and key_hint != "" else 0.0
	var picture := caption_size * 1.35 if caption_icon != null else 0.0
	# The key only shows while pointed at, beside a name that does not move.
	var total := picture + words + (0.0 if caption_stays else gap + key)
	var at := Vector2(-total * 0.5, radius + caption_size + 3.0)
	match caption_side:
		SIDE_RIGHT:
			at = Vector2(radius + 14.0, caption_size * 0.36)
		SIDE_LEFT:
			at = Vector2(-radius - 14.0 - total, caption_size * 0.36)
		SIDE_TOP, SIDE_BOTTOM when caption_clamped:
			if caption_side == SIDE_TOP:
				at.y = -radius - 11.0
			# Buttons near the edge keep their names on the screen.
			var middle := global_position.x + size.x * 0.5
			at.x = clampf(at.x, 10.0 - middle, maxf(10.0 - middle, get_viewport_rect().size.x - 10.0 - middle - total))
	if caption_icon != null:
		draw_texture_rect(caption_icon, Rect2(at + Vector2(-2.0, -caption_size * 0.98), Vector2.ONE * caption_size * 1.25), false, Color(1, 1, 1, strength))
		at.x += picture
	if caption_alarm != "":
		draw_string_outline(font, at, caption_alarm, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, 7, Color(Art.INK, 0.85 * strength))
		draw_string(font, at, caption_alarm, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, Color(Art.CORAL, strength))
	if caption != "":
		draw_string_outline(font, at + Vector2(alarm, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, 7, Color(Art.INK, 0.85 * strength))
		draw_string(font, at + Vector2(alarm, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, Color(caption_color, strength))
	if key_hint != "" and _hover > 0.0:
		strength = _hover
		var key_at := at + Vector2(words + gap, 0)
		draw_string_outline(font, key_at, key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(Art.INK, 0.85 * strength))
		draw_string(font, key_at, key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Art.MUTED, strength))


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
