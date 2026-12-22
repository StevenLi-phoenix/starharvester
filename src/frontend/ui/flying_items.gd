class_name FlyingItems
extends Control
## Goods arcing from where they were won to their place in the stock strip.

var _flights: Array[Dictionary] = []
var stock: StockStrip


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func fly(item: int, from: Vector2, count: int = 1) -> void:
	for i in mini(count, 10):
		if _flights.size() > 90:
			return
		_flights.append({"item": item, "from": from + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * mini(count, 6), "age": -0.05 * i,
			"life": randf_range(0.55, 0.75), "bend": randf_range(-160.0, 160.0)})


## Anything else, to wherever `to` says it is by then.
func fly_to(texture: Texture2D, tint: Color, from: Vector2, to: Callable, count: int = 1) -> void:
	for i in count:
		_flights.append({"texture": texture, "tint": tint, "to": to, "from": from, "age": -0.12 * i, "life": 0.9, "bend": randf_range(-160.0, 160.0)})


func clear() -> void:
	_flights.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _flights.is_empty():
		return
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		flight["age"] += delta
		if flight["age"] >= flight["life"]:
			if flight.has("item"):
				stock.pulse(flight["item"])
			_flights.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for flight in _flights:
		var t := clampf(flight["age"] / flight["life"], 0.0, 1.0) as float
		var eased := t * t * (3.0 - 2.0 * t)
		var from: Vector2 = flight["from"]
		var to: Vector2 = stock.chip_center(flight["item"]) if flight.has("item") else flight["to"].call()
		var control := (from + to) * 0.5 + (to - from).orthogonal().normalized() * float(flight["bend"])
		var at := Trajectory.point(from, control, to, eased)
		var size_now := lerpf(38.0, 26.0, eased) * clampf(t * 8.0, 0.0, 1.0)
		var picture: Texture2D = Art.item(flight["item"]) if flight.has("item") else flight["texture"]
		draw_texture_rect(picture, Rect2(at - Vector2.ONE * size_now * 0.5, Vector2.ONE * size_now), false, flight.get("tint", Color.WHITE))
