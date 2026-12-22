class_name HoldRow
extends Control
## The hold of the seed ship under its button: three kinds of goods, each over a
## line that fills, and what the star will give. Coral: the home store has none
## left to load.

const SEAT := 48.0

var session: GameSession
var _hover: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size = Vector2(SEAT * Voyages.KINDS, 84.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_hover = move_toward(_hover, 1.0 if Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()) else 0.0, delta * 8.0)
	queue_redraw()


func _draw() -> void:
	# Asked for every time: leaving for the title throws the old game away.
	if session == null or session.sim == null or session.sim.voyages.cargo.is_empty():
		return
	var voyages := session.sim.voyages
	var font := UiTheme.numbers
	var left := (size.x - SEAT * voyages.cargo.size()) * 0.5
	var i := 0
	for item: int in voyages.cargo:
		var share := clampf(voyages.loaded.get(item, 0.0) / voyages.cargo[item], 0.0, 1.0)
		var x := left + SEAT * i
		var out := voyages.wants(item) and voyages.sim.economy.home_stock(item) < 1.0
		draw_texture_rect(Art.item(item), Rect2(x + 9, 0, 30, 30), false, Color(1, 1, 1, 1.0 if share < 1.0 else 0.55))
		var from := Vector2(x + 6, 38)
		draw_line(from, from + Vector2(SEAT - 12, 0), Art.INK.lerp(Art.GOLD, 0.25), 5.0, true)
		if share > 0.01:
			draw_line(from, from + Vector2((SEAT - 12) * share, 0), Art.TEAL if share >= 1.0 else Art.CORAL if out else Art.GOLD_LIGHT, 5.0, true)
		if _hover > 0.0:
			var text := "%s/%s" % [Art.short_number(voyages.loaded.get(item, 0.0)), Art.short_number(voyages.cargo[item])]
			# One under the other, left of the icons, where there is room.
			draw_string_outline(font, Vector2(left - 172, 4 + 24 * i), text, HORIZONTAL_ALIGNMENT_RIGHT, 160, 20, 7, Color(Art.INK, 0.9 * _hover))
			draw_string(font, Vector2(left - 172, 4 + 24 * i), text, HORIZONTAL_ALIGNMENT_RIGHT, 160, 20, Color(Art.item_color(item).lightened(0.3), _hover))
		i += 1
	var prize := "+%d%%" % roundi(session.sim.db.balance.star_rate * 100.0)
	var width := 28.0 + font.get_string_size(prize, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := Vector2((size.x - width) * 0.5, 68)
	draw_texture_rect(Art.tex("ui/star"), Rect2(at + Vector2(0, -18), Vector2.ONE * 22.0), false, Art.GOLD_LIGHT)
	draw_string(font, at + Vector2(27, 0), prize, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Art.GOLD_LIGHT)
