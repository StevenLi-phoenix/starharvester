class_name SchemaMigrator
extends RefCounted


func migrate(data: Dictionary, from_version: int, to_version: int) -> Dictionary:
	var current := data.duplicate(true)
	for v in range(from_version, to_version):
		current = _apply_migration(current, v)
		current["schema_version"] = v + 1
	return current


func _apply_migration(data: Dictionary, version: int) -> Dictionary:
	match version:
		0:
			return _migrate_v0_to_v1(data)
	return data


func _migrate_v0_to_v1(data: Dictionary) -> Dictionary:
	if not data.has("stockpiles"):
		data["stockpiles"] = {}
	if not data.has("capacities"):
		data["capacities"] = {}
	if not data.has("completed_technologies"):
		data["completed_technologies"] = []
	if not data.has("moving_averages"):
		data["moving_averages"] = {}
	if not data.has("buildings"):
		data["buildings"] = []
	if not data.has("ships"):
		data["ships"] = []
	if not data.has("settings"):
		data["settings"] = {}
	return data
