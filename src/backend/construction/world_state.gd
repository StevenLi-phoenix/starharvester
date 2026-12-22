class_name WorldState
extends RefCounted

var def: WorldDef
var index: int
var colonized: bool = false
## Tick at which the colony pod lands, or -1.
var landing_tick: int = -1
var launch_tick: int = -1
var slots: Array[SlotState] = []
var surge_until: int = 0
var aligned: bool = false


func _init(p_def: WorldDef, db: GameDB) -> void:
	def = p_def
	index = p_def.index
	for deposit in def.slots:
		add_slot(db.item(deposit).index if deposit != "" else -1)


func add_slot(deposit: int = -1) -> void:
	var slot := SlotState.new()
	slot.deposit = deposit
	slots.append(slot)


func left_of(slot: int) -> int:
	return (slot + slots.size() - 1) % slots.size()


func right_of(slot: int) -> int:
	return (slot + 1) % slots.size()


func count(building: String) -> int:
	var total := 0
	for slot in slots:
		if slot.building == building:
			total += 1
	return total


## First empty slot without a deposit, or -1.
func free_slot() -> int:
	for i in slots.size():
		if slots[i].deposit < 0 and slots[i].is_empty():
			return i
	return -1
