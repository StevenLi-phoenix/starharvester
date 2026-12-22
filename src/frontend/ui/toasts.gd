class_name Toasts
extends Control
## One banner at a time, for moments worth a breath: under the stock strip and
## left of whatever stands on top of the planet.

var _waiting: Array[Dictionary] = []
var _current: Dictionary = {}
var _age: float = 0.0
const LIFE := 2.8


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_banner(icon: Texture2D, text: String, tint: Color = Color.WHITE, loot: Dictionary = {}) -> void:
	_waiting.append({"icon": icon, "text": text, "tint": tint, "loot": loot})
	while _waiting.size() > 4:
		_waiting.pop_front()


func clear() -> void:
	_waiting.clear()
	_current = {}
	queue_redraw()


func _process(delta: float) -> void:
	if _current.is_empty():
		if _waiting.is_empty():
			return
		_current = _waiting.pop_front()
		_age = 0.0
	_age += delta * (1.7 if not _waiting.is_empty() else 1.0)
	if _age >= LIFE:
		_current = {}
	queue_redraw()


func _draw() -> void:
	if _current.is_empty():
		return
	UiTheme.shared()
	var enter := 1.0 - pow(1.0 - clampf(_age / 0.35, 0.0, 1.0), 3.0)
	var leave := clampf((LIFE - _age) / 0.4, 0.0, 1.0)
	var alpha := minf(enter, leave)
	var text: String = _current["text"]
	var loot: Dictionary = _current["loot"]
	var text_width := UiTheme.display.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x if text != "" else 0.0
	var loot_width := loot.size() * 96.0
	var width := 104.0 + text_width + loot_width + (18.0 if text != "" and not loot.is_empty() else 0.0)
	var at := Vector2(maxf(140.0, size.x * 0.5 - 250.0 - width) - (1.0 - enter) * 60.0, 108.0)
	draw_style_box(_style(alpha), Rect2(at, Vector2(width, 70)))
	draw_texture_rect(Art.glow(), Rect2(at + Vector2(-16, -31), Vector2(132, 132)), false, Color(Art.GOLD, 0.45 * alpha))
	_draw_fit(_current["icon"], Rect2(at + Vector2(22, 9), Vector2(52, 52)), Color(_current["tint"], alpha))
	var x := at.x + 86.0
	if text != "":
		draw_string(UiTheme.display, Vector2(x, at.y + 47), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(Art.GOLD_LIGHT, alpha))
		x += text_width + 18.0
	for item: int in loot:
		draw_texture_rect(Art.item(item), Rect2(x, at.y + 19, 32, 32), false, Color(1, 1, 1, alpha))
		draw_string(UiTheme.numbers, Vector2(x + 36, at.y + 44), "+" + Art.short_number(loot[item]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Art.CREAM, alpha))
		x += 96.0


func _draw_fit(texture: Texture2D, box: Rect2, color: Color) -> void:
	var source := texture.get_size()
	var fit := box.size * (source / maxf(source.x, source.y))
	draw_texture_rect(texture, Rect2(box.get_center() - fit * 0.5, fit), false, color)


func _style(alpha: float) -> StyleBoxFlat:
	var style := UiTheme.panel(Color(Art.INK_PANEL, 0.95 * alpha), Color(Art.GOLD, 0.8 * alpha), 35)
	style.shadow_color = Color(0, 0, 0, 0.35 * alpha)
	return style
