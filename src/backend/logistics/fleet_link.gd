class_name FleetLink
extends RefCounted
## An undirected shipping lane between two worlds.

var a: int = 0
var b: int = 0
## Smoothed share of the hold that is actually used, 0..1.
var fill: float = 0.0
## Smoothed goods waiting at the docks, in shiploads. Above ~1.5 means "add ships".
var backlog: float = 0.0
## Ships queue at each dock (a, b). When the first in line finds too little to
## carry, the others wait with it until this tick instead of asking again.
var retry_tick: PackedInt64Array = [0, 0]
## What the first in line could have carried.
var offered: PackedFloat64Array = [0.0, 0.0]


func other(world: int) -> int:
	return b if world == a else a


func connects(x: int, y: int) -> bool:
	return (a == x and b == y) or (a == y and b == x)
