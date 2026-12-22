class_name Ship
extends RefCounted

enum State { DOCKED, FLYING }

var id: int = 0
## Index into Fleet.links, or -1 while in the reserve pool.
var link: int = -1
var state: State = State.DOCKED
## World the ship is docked at, or flying away from.
var from: int = 0
var to: int = 0
var depart_tick: int = 0
## Arrival while flying; next loading attempt while docked.
var event_tick: int = 0
var start: Vector2 = Vector2.ZERO
var end: Vector2 = Vector2.ZERO
## {item index: amount}
var cargo: Dictionary = {}
var boosted: bool = false
## When it last arrived; the longer it waits, the smaller a load will do.
var docked_tick: int = 0


func load_total() -> float:
	var total := 0.0
	for item in cargo:
		total += cargo[item]
	return total


func progress(time_ticks: float) -> float:
	if state != State.FLYING or event_tick <= depart_tick:
		return 0.0
	return clampf((time_ticks - depart_tick) / float(event_tick - depart_tick), 0.0, 1.0)
