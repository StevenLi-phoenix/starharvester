class_name SaveStore
extends RefCounted
## Save files on disk: a checksummed envelope, written to a temporary file and
## renamed into place, with the previous two generations kept as fallbacks.
## Starting over puts the old system on a shelf, from where it can be taken back.

const GENERATIONS := 3

var directory: String


func _init(p_directory: String = "user://saves") -> void:
	directory = p_directory
	DirAccess.make_dir_recursive_absolute(directory)


func path(generation: int = 0) -> String:
	return "%s/save_%d.json" % [directory, generation]


func exists() -> bool:
	for generation in GENERATIONS:
		if FileAccess.file_exists(path(generation)):
			return true
	return false


func save(sim: Sim, now_unix: float) -> Error:
	var body := JSON.stringify(SaveCodec.encode(sim), "", true, true)
	var envelope := JSON.stringify({"saved_at": now_unix, "about": _about(sim), "checksum": body.sha256_text(), "body": body}, "", true, true)
	var temporary := directory + "/save.tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_string(envelope):
		file.close()
		return ERR_FILE_CANT_WRITE
	file.close()
	for generation in range(GENERATIONS - 1, 0, -1):
		if FileAccess.file_exists(path(generation - 1)):
			var moved := DirAccess.rename_absolute(path(generation - 1), path(generation))
			if moved != OK:
				return moved
	return DirAccess.rename_absolute(temporary, path(0))


## What a menu can tell about a game without loading it.
static func _about(sim: Sim) -> Dictionary:
	return {"seconds": sim.time(), "panels": sim.dyson.panels, "worlds": sim.colony_count()}


func about(file_path: String = path()) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var envelope: Variant = _parse(FileAccess.get_file_as_string(file_path))
	if not envelope is Dictionary:
		return {}
	if envelope.get("about") is Dictionary and envelope["about"].has_all(["seconds", "panels", "worlds"]):
		return SaveCodec.ints(envelope["about"], ["panels", "worlds"])
	# Saved before menus told anything.
	var data: Variant = _parse(str(envelope.get("body", "")))
	if not data is Dictionary or not data.has_all(["tick", "dyson", "worlds"]):
		return {}
	var settled := 0
	for world: Variant in data["worlds"].values() if data["worlds"] is Dictionary else data["worlds"]:
		settled += 1 if world is Dictionary and world.get("colonized", false) else 0
	return {"seconds": float(data["tick"]) * Sim.STEP, "panels": int(data["dyson"]["panels"]), "worlds": settled}


## Newest readable save: {sim, saved_at, generation}, or {} when there is none.
func load_latest(db: GameDB = null) -> Dictionary:
	for generation in GENERATIONS:
		var result := _load(path(generation), db)
		if not result.is_empty():
			result["generation"] = generation
			return result
	return {}


func _load(file_path: String, db: GameDB) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var envelope: Variant = _parse(FileAccess.get_file_as_string(file_path))
	if not envelope is Dictionary or not envelope.has_all(["saved_at", "checksum", "body"]):
		push_warning("Skipping damaged save %s" % file_path)
		return {}
	var body: String = envelope["body"]
	if body.sha256_text() != envelope["checksum"]:
		push_warning("Skipping save with a bad checksum %s" % file_path)
		return {}
	var data: Variant = _parse(body)
	if not data is Dictionary:
		return {}
	var sim := SaveCodec.decode(data, db)
	if sim == null:
		push_warning("Skipping save from another version %s" % file_path)
		return {}
	return {"sim": sim, "saved_at": float(envelope["saved_at"])}


func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


## Moves every generation aside instead of deleting it.
func archive(stamp: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory + "/archive")
	var free := stamp
	var serial := 1
	while FileAccess.file_exists(_shelved(free, 0)):
		serial += 1
		free = "%s.%d" % [stamp, serial]
	var place := 0
	for generation in GENERATIONS:
		if FileAccess.file_exists(path(generation)):
			DirAccess.rename_absolute(path(generation), _shelved(free, place))
			place += 1


func _shelved(stamp: String, generation: int) -> String:
	return "%s/archive/%s_%d.json" % [directory, stamp, generation]


## The systems put aside, newest first: [{stamp, seconds, panels, worlds}].
func shelf(most: int = 5) -> Array[Dictionary]:
	var stamps := PackedStringArray()
	if DirAccess.dir_exists_absolute(directory + "/archive"):
		for file in DirAccess.get_files_at(directory + "/archive"):
			if file.ends_with("_0.json"):
				stamps.append(file.trim_suffix("_0.json"))
	stamps.sort()
	stamps.reverse()
	var result: Array[Dictionary] = []
	for stamp in stamps:
		if result.size() >= most:
			break
		for generation in GENERATIONS:
			var entry := about(_shelved(stamp, generation))
			if not entry.is_empty():
				result.append(entry.merged({"stamp": stamp}))
				break
	return result


## Takes a system back from the shelf; the present one takes its place there.
func take_back(stamp: String, now_stamp: String) -> void:
	if not FileAccess.file_exists(_shelved(stamp, 0)):
		return
	archive(now_stamp)
	for generation in GENERATIONS:
		if FileAccess.file_exists(_shelved(stamp, generation)):
			DirAccess.rename_absolute(_shelved(stamp, generation), path(generation))
