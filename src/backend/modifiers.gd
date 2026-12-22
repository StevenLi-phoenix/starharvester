class_name Modifiers
extends RefCounted
## Accumulated numeric effects of technologies and doctrines.

var _mul: Dictionary = {}
var _add: Dictionary = {}


func clear() -> void:
	_mul.clear()
	_add.clear()


func apply(effects: Array, times: int = 1) -> void:
	for effect: Dictionary in effects:
		match effect["op"]:
			"mul":
				_mul[effect["key"]] = mul(effect["key"]) * pow(float(effect["value"]), times)
			"add":
				_add[effect["key"]] = add(effect["key"]) + float(effect["value"]) * times


func mul(key: String) -> float:
	return _mul.get(key, 1.0)


func add(key: String) -> float:
	return _add.get(key, 0.0)
