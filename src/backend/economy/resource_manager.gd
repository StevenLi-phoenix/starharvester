class_name ResourceManager
extends RefCounted

var _stockpiles: Dictionary = {}
var _capacities: Dictionary = {}
var _production_rates: Dictionary = {}
var _consumption_rates: Dictionary = {}


func init_resource(resource_id: StringName, capacity: float = 1000.0, initial: float = 0.0) -> void:
	_stockpiles[resource_id] = initial
	_capacities[resource_id] = capacity
	_production_rates[resource_id] = 0.0
	_consumption_rates[resource_id] = 0.0


func add(resource_id: StringName, amount: float) -> float:
	if not _stockpiles.has(resource_id):
		return 0.0
	var current: float = _stockpiles[resource_id]
	var cap: float = _capacities[resource_id]
	var actual := minf(amount, cap - current)
	actual = maxf(actual, 0.0)
	_stockpiles[resource_id] = current + actual
	return actual


func remove(resource_id: StringName, amount: float) -> float:
	if not _stockpiles.has(resource_id):
		return 0.0
	var current: float = _stockpiles[resource_id]
	var actual := minf(amount, current)
	actual = maxf(actual, 0.0)
	_stockpiles[resource_id] = current - actual
	return actual


func can_afford(costs: Dictionary) -> bool:
	for res_id in costs:
		var needed: float = costs[res_id]
		var have: float = _stockpiles.get(res_id, 0.0)
		if have < needed:
			return false
	return true


func deduct(costs: Dictionary) -> bool:
	if not can_afford(costs):
		return false
	for res_id in costs:
		remove(res_id, costs[res_id])
	return true


func get_stockpile(resource_id: StringName) -> float:
	return _stockpiles.get(resource_id, 0.0)


func get_capacity(resource_id: StringName) -> float:
	return _capacities.get(resource_id, 0.0)


func set_capacity(resource_id: StringName, cap: float) -> void:
	_capacities[resource_id] = cap
	if _stockpiles.has(resource_id):
		_stockpiles[resource_id] = minf(_stockpiles[resource_id], cap)


func get_net_rate(resource_id: StringName) -> float:
	var prod: float = _production_rates.get(resource_id, 0.0)
	var cons: float = _consumption_rates.get(resource_id, 0.0)
	return prod - cons


func set_production_rate(resource_id: StringName, rate: float) -> void:
	_production_rates[resource_id] = rate


func set_consumption_rate(resource_id: StringName, rate: float) -> void:
	_consumption_rates[resource_id] = rate


func get_all_stockpiles() -> Dictionary:
	return _stockpiles.duplicate()


func get_all_net_rates() -> Dictionary:
	var rates := {}
	var all_ids := {}
	for k in _production_rates:
		all_ids[k] = true
	for k in _consumption_rates:
		all_ids[k] = true
	for res_id in all_ids:
		rates[res_id] = get_net_rate(res_id)
	return rates


func get_resource_ids() -> Array:
	return _stockpiles.keys()
