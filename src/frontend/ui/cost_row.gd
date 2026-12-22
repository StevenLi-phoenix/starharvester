class_name CostRow
extends HBoxContainer
## Price tags: icon and amount, coral while the home stockpile is short of it.

var _chips: Array = []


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
		(chip[2] as Label).add_theme_color_override("font_color", Art.CREAM if enough else Art.CORAL)
