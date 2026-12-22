class_name SlotState
extends RefCounted
## One place on a world's rim.

## Item index of the ore deposit here, or -1 for open ground.
var deposit: int = -1
var building: String = ""
var level: int = 0
var recipe: String = ""
## Everything spent on this building, returned in full when it is removed.
var invested: Dictionary = {}

## Index in the native solver, rebuilt by Economy; -1 when not a machine.
var machine: int = -1
## Neighbour slots currently piped to this one.
var pipes: PackedInt32Array = []
## Speed multiplier from pipes and amplifiers, for display.
var boost: float = 1.0
var stunned_until: int = 0


func is_empty() -> bool:
	return building == ""


func clear() -> void:
	building = ""
	level = 0
	recipe = ""
	invested = {}
	machine = -1
	pipes = PackedInt32Array()
	boost = 1.0
	stunned_until = 0
