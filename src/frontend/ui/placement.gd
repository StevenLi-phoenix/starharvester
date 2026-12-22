class_name Placement
extends RefCounted
## Finds room for a card next to the thing it describes.


## Tries each side of `target` and keeps the one that covers least of `taken`.
static func beside(target: Rect2, card: Vector2, taken: Array[Rect2], bounds: Rect2, gap: float = 14.0) -> Vector2:
	var center := target.get_center()
	var sides := [
		Vector2(target.end.x + gap, center.y - card.y * 0.5),
		Vector2(target.position.x - gap - card.x, center.y - card.y * 0.5),
		Vector2(center.x - card.x * 0.5, target.end.y + gap),
		Vector2(center.x - card.x * 0.5, target.position.y - gap - card.y),
	]
	var best := Vector2.ZERO
	var least := INF
	for i in sides.size():
		var side: Vector2 = sides[i]
		var at := side.clamp(bounds.position, (bounds.end - card).max(bounds.position))
		var area := Rect2(at, card)
		# Earlier sides win ties; hiding the target itself is the worst of all.
		var covered := i * 40.0 + area.intersection(target).get_area() * 6.0
		for other in taken:
			covered += area.intersection(other).get_area()
		if covered < least:
			least = covered
			best = at
	return best
