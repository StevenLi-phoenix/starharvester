class_name SaveMigrator
extends RefCounted
## Upgrades old save dictionaries one version at a time.

const REQUIRED := ["tick", "rng", "worlds", "ships", "links", "blueprints", "next_ids",
	"research", "doctrines", "dyson", "surge", "events", "goal", "stats", "won", "flows"]


## Returns {} when the save is newer than the game or damaged.
static func migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 0))
	if version <= 0 or version > SaveCodec.VERSION:
		return {}
	var current := data.duplicate(true)
	while version < SaveCodec.VERSION:
		current = _step(current, version)
		version += 1
	current["version"] = SaveCodec.VERSION
	for key: String in REQUIRED:
		if not current.has(key):
			return {}
	return current


static func _step(data: Dictionary, _from_version: int) -> Dictionary:
	return data
