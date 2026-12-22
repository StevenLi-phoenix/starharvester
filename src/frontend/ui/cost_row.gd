class_name CostRow
extends HBoxContainer
## Price tags: icon and amount over a line that fills with what is in stock. An
## order may be given before it is full; coral means nothing is coming in either.

var _chips: Array = []
var _sim: Sim


static func make(cost: Dictionary, sim: Sim, icon_size: float = 26.0, multiplier: String = "") -> CostRow:
	var row := CostRow.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item: int in cost:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(UiTheme.icon(Art.item(item), icon_size))
		var text := UiTheme.label(multiplier + Art.short_number(cost[item]), int(icon_size * 0.84))
		chip.add_child(text)
		row.add_child(chip)
		row._chips.append([item, cost[item], text])
	row.refresh(sim)
	return row


func refresh(sim: Sim) -> void:
	if sim == null:
		return
	for chip: Array in _chips:
		var enough: bool = sim.economy.home_stock(chip[0]) >= chip[1]
		var coming: bool = sim.economy.flow[chip[0]] > 0.01
		(chip[2] as Label).add_theme_color_override("font_color", Art.CREAM if enough else Art.GOLD_LIGHT if coming else Art.CORAL)
	_sim = sim
	queue_redraw()


func _draw() -> void:
	if _sim == null:
		return
	for chip: Array in _chips:
		var tag := (chip[2] as Label).get_parent() as Control
		var share := clampf(_sim.economy.home_stock(chip[0]) / maxf(chip[1], 0.001), 0.0, 1.0)
		var from := tag.position + Vector2(2.0, tag.size.y + 2.0)
		draw_line(from, from + Vector2(tag.size.x - 4.0, 0.0), Color(Art.INK, 0.9), 4.0)
		if share > 0.0:
			draw_line(from, from + Vector2((tag.size.x - 4.0) * share, 0.0), Art.item_color(chip[0]), 4.0)
