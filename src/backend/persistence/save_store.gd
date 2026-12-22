class_name SaveStore
extends RefCounted
## Save files on disk: a checksummed envelope, written to a temporary file and
## renamed into place, with the previous two generations kept as fallbacks.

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
	var envelope := JSON.stringify({"saved_at": now_unix, "checksum": body.sha256_text(), "body": body}, "", true, true)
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
	var target := directory + "/archive"
	DirAccess.make_dir_recursive_absolute(target)
	for generation in GENERATIONS:
		if FileAccess.file_exists(path(generation)):
			DirAccess.rename_absolute(path(generation), "%s/%s_%d.json" % [target, stamp, generation])
