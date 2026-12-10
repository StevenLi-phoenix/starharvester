class_name EventSystem
extends RefCounted

const CHECK_INTERVAL := 30.0

var _definitions: Array[EventDefinition] = []
var _cooldowns: Dictionary = {}
var _active_events: Dictionary = {}
var _last_check_time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

signal event_warning(event_id: StringName, warning_time: float)
signal event_triggered(event_id: StringName)
signal event_ended(event_id: StringName)


func register_event(definition: EventDefinition) -> void:
	_definitions.append(definition)


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func tick(delta: float, game_time: float) -> Array[StringName]:
	_last_check_time += delta
	var triggered: Array[StringName] = []

	_process_active_events(delta, game_time, triggered)

	if _last_check_time < CHECK_INTERVAL:
		return triggered
	_last_check_time = 0.0

	for definition in _definitions:
		if _is_on_cooldown(definition.id, game_time):
			continue
		if _active_events.has(definition.id):
			continue
		if _should_trigger(definition, game_time):
			_start_event(definition, game_time)
			triggered.append(definition.id)

	return triggered


func _should_trigger(definition: EventDefinition, game_time: float) -> bool:
	match definition.trigger_type:
		EventDefinition.TriggerType.RANDOM:
			var min_interval: float = definition.trigger_params.get("min_interval", 300.0)
			var max_interval: float = definition.trigger_params.get("max_interval", 600.0)
			var probability := CHECK_INTERVAL / ((min_interval + max_interval) / 2.0)
			return _rng.randf() < probability
		EventDefinition.TriggerType.PERIODIC:
			var interval: float = definition.trigger_params.get("interval", 600.0)
			var offset: float = definition.trigger_params.get("offset", 0.0)
			return fmod(game_time - offset, interval) < CHECK_INTERVAL
		EventDefinition.TriggerType.THRESHOLD:
			return false
	return false


func check_threshold(resource_id: StringName, value: float, game_time: float) -> Array[StringName]:
	var triggered: Array[StringName] = []
	for definition in _definitions:
		if definition.trigger_type != EventDefinition.TriggerType.THRESHOLD:
			continue
		if _is_on_cooldown(definition.id, game_time):
			continue
		if _active_events.has(definition.id):
			continue
		var target_res: StringName = definition.trigger_params.get("resource", &"")
		var threshold: float = definition.trigger_params.get("threshold", 0.0)
		if resource_id == target_res and value >= threshold:
			_start_event(definition, game_time)
			triggered.append(definition.id)
	return triggered


func _start_event(definition: EventDefinition, game_time: float) -> void:
	if definition.warning_time > 0.0:
		_active_events[definition.id] = {
			"state": "warning",
			"time_remaining": definition.warning_time,
			"definition": definition,
		}
		event_warning.emit(definition.id, definition.warning_time)
	else:
		_activate_event(definition, game_time)


func _activate_event(definition: EventDefinition, game_time: float) -> void:
	_active_events[definition.id] = {
		"state": "active",
		"time_remaining": definition.duration,
		"definition": definition,
	}
	_cooldowns[definition.id] = game_time + definition.cooldown
	event_triggered.emit(definition.id)


func _process_active_events(delta: float, game_time: float, triggered: Array[StringName]) -> void:
	var to_remove: Array[StringName] = []
	for event_id in _active_events:
		var event: Dictionary = _active_events[event_id]
		event["time_remaining"] -= delta
		if event["time_remaining"] <= 0.0:
			if event["state"] == "warning":
				_activate_event(event["definition"], game_time)
				triggered.append(event_id)
			else:
				to_remove.append(event_id)
				event_ended.emit(event_id)
	for event_id in to_remove:
		_active_events.erase(event_id)


func _is_on_cooldown(event_id: StringName, game_time: float) -> bool:
	if not _cooldowns.has(event_id):
		return false
	return game_time < _cooldowns[event_id]


func is_event_active(event_id: StringName) -> bool:
	return _active_events.has(event_id) and _active_events[event_id]["state"] == "active"


func get_active_events() -> Array[StringName]:
	var result: Array[StringName] = []
	for event_id in _active_events:
		if _active_events[event_id]["state"] == "active":
			result.append(event_id)
	return result
