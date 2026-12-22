class_name Dyson
extends RefCounted
## The sphere: panels close one after another as launchers deliver parts. Once it
## is whole, further parts lay rings around it, and there is no last one.

var sim: Sim
var panels: int = 0
var rings: int = 0


func _init(p_sim: Sim) -> void:
	sim = p_sim


func total_panels() -> int:
	return sim.db.balance.dyson_panels


func is_complete() -> bool:
	return panels >= total_panels()


func parts_needed() -> float:
	var balance := sim.db.balance
	return ceilf(balance.dyson_base_parts * pow(balance.dyson_growth, panels + rings) * sim.mods.mul("dyson.parts"))


## Parts of all the panels still open, laid ones subtracted.
func parts_left() -> float:
	var balance := sim.db.balance
	var left := 0.0
	for n in range(panels, total_panels()):
		left += balance.dyson_base_parts * pow(balance.dyson_growth, n)
	return left * sim.mods.mul("dyson.parts") - (parts_done() if left > 0.0 else 0.0)


## Seconds until the open panel or ring closes at the present pace; INF when nothing flies.
func seconds_left() -> float:
	var pace := sim.economy.made[sim.economy.dyson_cell]
	return (parts_needed() - parts_done()) / pace if pace > 0.001 else INF


func parts_done() -> float:
	return sim.economy.native.get_stock(sim.economy.dyson_cell)


## 0..1 over the whole sphere, including the panel under construction.
func progress() -> float:
	if is_complete():
		return 1.0
	return (panels + parts_done() / parts_needed()) / total_panels()


func power_per_world() -> float:
	return panels * sim.db.balance.dyson_power * sim.mods.mul("dyson.power")


func process() -> void:
	if parts_done() < parts_needed() - 1e-6:
		return
	sim.stats["sails"] = sim.stats.get("sails", 0) + int(parts_done())
	sim.economy.native.take_stock(sim.economy.dyson_cell, parts_done())
	if is_complete():
		rings += 1
		sim.mark_dirty()
		sim.ring_closed.emit(rings)
		return
	panels += 1
	sim.mark_dirty()
	sim.dyson_panel_closed.emit(panels)
	if is_complete():
		sim.won_tick = sim.tick
		sim.sphere_completed.emit()
