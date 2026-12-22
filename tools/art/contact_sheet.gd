extends SceneTree
## Lays out SVGs on one PNG for review, using the engine's own rasteriser.
## godot --headless --path . -s tools/art/contact_sheet.gd -- out.png cell columns file-or-folder...


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cell := int(args[1])
	var columns := int(args[2])
	var files: Array[String] = []
	for source in args.slice(3):
		if source.ends_with(".svg"):
			files.append(source)
		else:
			for name in DirAccess.get_files_at("res://" + source):
				if name.ends_with(".svg"):
					files.append(source + "/" + name)
	var rows := ceili(files.size() / float(columns))
	var sheet := Image.create(cell * columns, cell * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("141a3a"))
	for i in files.size():
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string("res://" + files[i]), 1.0) != OK:
			printerr("cannot draw ", files[i])
			continue
		var fit := (cell - 12.0) / maxf(image.get_width(), image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * fit)), maxi(1, roundi(image.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		var at := Vector2i(i % columns * cell, i / columns * cell) + (Vector2i(cell, cell) - image.get_size()) / 2
		sheet.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), at)
	sheet.save_png(args[0])
	print(files.size(), " drawings -> ", args[0])
	quit()
