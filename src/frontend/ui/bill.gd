class_name Bill
extends HBoxContainer
## What a blueprint has received of each material: 33 / 80.

var _entry: Blueprint
var _amounts: Dictionary = {}


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 16)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(entry: Blueprint) -> void:
	if entry != _entry:
		_entry = entry
		_amounts.clear()
		for child in get_children():
			remove_child(child)
			child.queue_free()
		for item: int in entry.cost:
			var chip := HBoxContainer.new()
			chip.add_theme_constant_override("separation", 5)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_child(UiTheme.icon(Art.item(item), 28))
			_amounts[item] = UiTheme.label("", 23)
			chip.add_child(_amounts[item])
			add_child(chip)
	for item: int in _amounts:
		var label: Label = _amounts[item]
		label.text = Bill.state(entry, item)
		label.add_theme_color_override("font_color", Art.CORAL if entry.missing(item) > 0.0 else Art.TEAL)


static func state(entry: Blueprint, item: int) -> String:
	return "%s / %s" % [Art.short_number(entry.cost[item] - entry.missing(item)), Art.short_number(entry.cost[item])]


## The material a blueprint waits for most, or -1.
static func scarcest(entry: Blueprint) -> int:
	var worst := -1
	var least := 0.999
	for item: int in entry.cost:
		var share := 1.0 - entry.missing(item) / float(entry.cost[item])
		if share < least:
			least = share
			worst = item
	return worst
