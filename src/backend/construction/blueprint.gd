class_name Blueprint
extends RefCounted
## A purchase in progress. Materials flow in from the home stockpile as they are
## produced; it completes the moment everything is paid.

enum Kind { BUILD, UPGRADE, COLONY, SHIP }

var id: int = 0
var kind: Kind = Kind.BUILD
var world: int = -1
var slot: int = -1
var building: String = ""
var recipe: String = ""
## Fleet link to assign a finished ship to, or -1.
var link: int = -1
## {item index: amount}
var cost: Dictionary = {}
var paid: Dictionary = {}


func missing(item: int) -> float:
	return maxf(0.0, cost.get(item, 0.0) - paid.get(item, 0.0))


func is_paid() -> bool:
	for item in cost:
		if missing(item) > 1e-6:
			return false
	return true


func progress() -> float:
	var total := 0.0
	var done := 0.0
	for item in cost:
		total += 1.0
		done += clampf(paid.get(item, 0.0) / cost[item], 0.0, 1.0)
	return done / total if total > 0.0 else 1.0
