class_name Surge
extends RefCounted
## Charges the player spends on whichever world they think is the bottleneck.

var sim: Sim
var charges: int = 0
## 0..1 towards the next charge.
var charge_progress: float = 0.0


func _init(p_sim: Sim) -> void:
	sim = p_sim


func capacity() -> int:
	return int(sim.mods.add("surge.max"))


## Seconds one charge lasts.
func duration() -> float:
	return sim.db.balance.surge_duration * sim.mods.mul("surge.duration")


func grant(amount: int) -> void:
	charges = mini(charges + amount, capacity())


func process(seconds: float) -> void:
	if charges >= capacity():
		charge_progress = 0.0
		return
	charge_progress += seconds * sim.mods.mul("surge.recharge") / sim.db.balance.surge_recharge
	if charge_progress >= 1.0:
		charge_progress = 0.0
		charges += 1
		sim.surge_ready.emit(charges)
