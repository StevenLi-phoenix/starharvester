class_name UiTheme
extends RefCounted
## One look for every control: ink panels, hairline gold, no engine defaults.

static var _theme: Theme
static var display: FontFile
static var numbers: Font
static var body: FontFile


static func shared() -> Theme:
	if _theme == null:
		_build()
	return _theme


static func panel(fill: Color = Color(Art.INK_PANEL, 0.94), border: Color = Color(Art.GOLD, 0.55), radius: int = 18, width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.anti_aliasing = true
	style.set_content_margin_all(16)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 12
	return style


static func label(text: String, size: int, color: Color = Art.CREAM, font: Font = null) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	shared()
	node.add_theme_font_override("font", font if font != null else numbers)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func title(text: String, size: int, color: Color = Art.GOLD_LIGHT) -> Label:
	shared()
	return label(text, size, color, display)


static func icon(texture: Texture2D, size: float, tint: Color = Color.WHITE) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.custom_minimum_size = Vector2(size, size)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.modulate = tint
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func _build() -> void:
	_theme = Theme.new()
	display = load("res://assets/fonts/display.ttf")
	body = load("res://assets/fonts/body.ttf")
	var latin: FontFile = load("res://assets/fonts/numbers.ttf")
	var mixed := FontVariation.new()
	mixed.base_font = latin
	mixed.fallbacks = [body]
	mixed.opentype_features = {"tnum": 1}
	numbers = mixed
	_theme.default_font = mixed
	_theme.default_font_size = 22
	_theme.set_color("font_color", "Label", Art.CREAM)

	_theme.set_stylebox("panel", "PanelContainer", panel())
	_theme.set_stylebox("panel", "Panel", panel())

	var groove := StyleBoxFlat.new()
	groove.bg_color = Color("0a0f28")
	groove.set_corner_radius_all(5)
	groove.content_margin_top = 5
	groove.content_margin_bottom = 5
	groove.border_color = Art.INK_LINE
	groove.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Art.GOLD
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	_theme.set_stylebox("slider", "HSlider", groove)
	_theme.set_stylebox("grabber_area", "HSlider", fill)
	_theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _knob()
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_theme.set_icon(state, "HSlider", knob)


static func _knob() -> Texture2D:
	var size := 30
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length()
			var color := Art.CREAM if d < 8.5 else Art.GOLD
			color.a = clampf(13.5 - d, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
