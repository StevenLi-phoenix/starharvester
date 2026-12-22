extends SceneTree
## Loads every script in the project so parse errors fail loudly.


func _init() -> void:
	var failed := 0
	for path in _scripts("res://src") + _scripts("res://tools") + _scripts("res://tests"):
		var script: Variant = load(path)
		if script == null or not (script as GDScript).can_instantiate() and not path.contains("base"):
			printerr("cannot load ", path)
			failed += 1
	print("checked, %d failed" % failed)
	quit(1 if failed > 0 else 0)


func _scripts(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return found
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder + "/" + file)
	for child in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder + "/" + child))
	return found
