class_name Capture
extends Node
## Plays the real game inside an off-screen viewport and saves what it shows, so
## screenshots and films never need a visible window or the player's mouse.
##
##   godot --path . --fixed-fps 60 res://tools/capture/capture.tscn -- \
##       --scenario=opening --out=/some/dir [--states=dir] [--lang=en] [--size=1920x1080]
##
## Scenarios live in tools/capture/scenarios/<name>.gd and extend CaptureScenario.

var main: Main
var viewport: SubViewport
var out: String = "user://captures"
var states: String = ""
var film_fps: float = 30.0
var options := {"scenario": "opening", "lang": "zh", "size": "1920x1080"}

## Scenarios that check something set this; it becomes the exit code.
var failed: bool = false

var _film: String = ""
var _film_frame: int = 0
var _tick: int = 0
var _mouse: Vector2 = Vector2(960, 1000)
var _cursor: Sprite2D
var _frame_ms: PackedFloat32Array = []
var _last_usec: int = 0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else "1"
	out = options.get("out", ProjectSettings.globalize_path(out))
	states = options.get("states", "")
	DirAccess.make_dir_recursive_absolute(out)
	var side: PackedStringArray = String(options["size"]).split("x")

	viewport = SubViewport.new()
	viewport.size = Vector2i(int(side[0]), int(side[1]))
	viewport.size_2d_override = Vector2i(roundi(1080.0 * viewport.size.x / viewport.size.y), 1080)
	viewport.size_2d_override_stretch = true
	viewport.msaa_2d = Viewport.MSAA_4X
	# What the project settings give the main window.
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	add_child(viewport)

	Main.save_directory = out + "/.saves"
	Settings.load_file()
	Settings.language = options["lang"]
	Settings.sound = 0.0
	Settings.music = 0.0
	Settings.fullscreen = false
	main = Main.new()
	viewport.add_child(main)
	Settings.language = options["lang"]
	TranslationServer.set_locale(Settings.language)
	main.title.refresh()

	var layer := CanvasLayer.new()
	layer.layer = 100
	viewport.add_child(layer)
	_cursor = Sprite2D.new()
	_cursor.texture = Art.tex("ui/hand")
	_cursor.centered = false
	_cursor.offset = Vector2(-22, -4)
	_cursor.scale = Vector2.ONE * 0.55
	_cursor.visible = false
	layer.add_child(_cursor)

	for name in String(options["scenario"]).split(","):
		var script: GDScript = load("res://tools/capture/scenarios/%s.gd" % name)
		var scenario: CaptureScenario = script.new()
		scenario.stage = self
		print("scenario ", name)
		await scenario.play()
	_report_frames()
	Main.save_directory = "user://saves"
	get_tree().quit(1 if failed else 0)


func _process(_delta: float) -> void:
	_tick += 1
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		_frame_ms.append((now - _last_usec) / 1000.0)
	_last_usec = now
	_cursor.position = _mouse
	if _film != "" and _tick % maxi(1, roundi(60.0 / film_fps)) == 0:
		viewport.get_texture().get_image().save_jpg("%s/%s/%05d.jpg" % [out, _film, _film_frame], 0.93)
		_film_frame += 1


func _report_frames() -> void:
	if _frame_ms.is_empty():
		return
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	print("frames %d  median %.2f ms  p95 %.2f ms  p99 %.2f ms  max %.1f ms" % [sorted.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[-1]])


func reset_frame_times() -> void:
	_frame_ms.clear()
	_last_usec = 0


# --- helpers for scenarios ----------------------------------------------------

func wait(seconds: float) -> void:
	var left := seconds
	while true:
		await get_tree().process_frame
		left -= get_process_delta_time()
		if left <= 0.001:
			return


func shot(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func film(name: String) -> void:
	_film = name
	_film_frame = 0
	_cursor.visible = name != ""
	if name != "":
		DirAccess.make_dir_recursive_absolute("%s/%s" % [out, name])


func move_mouse(to: Vector2, seconds: float = 0.0) -> void:
	var from := _mouse
	var frames := maxi(1, roundi(seconds / maxf(get_process_delta_time(), 0.001)))
	for i in frames:
		var t := (i + 1.0) / frames
		var before := _mouse
		_mouse = from.lerp(to, t * t * (3.0 - 2.0 * t))
		_push_motion(before)
		await get_tree().process_frame


func _push_motion(before: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _mouse
	event.global_position = _mouse
	event.relative = _mouse - before
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if _held else 0
	viewport.push_input(event, true)


var _held: bool = false


func press(button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_held = button == MOUSE_BUTTON_LEFT
	_push_button(button, true)
	# A wheel step is a press and a release at once.
	if button >= MOUSE_BUTTON_WHEEL_UP and button <= MOUSE_BUTTON_WHEEL_RIGHT:
		_push_button(button, false)


func release(button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_held = false
	_push_button(button, false)


func _push_button(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = _mouse
	event.global_position = _mouse
	viewport.push_input(event, true)


func click(at: Vector2, travel: float = 0.0) -> void:
	await move_mouse(at, travel)
	press()
	await wait(0.05)
	release()
	await wait(0.05)


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		viewport.push_input(event, true)
	await get_tree().process_frame


## Starts the game from a snapshot written by the bots.
func load_state(name: String) -> bool:
	var file := "%s/%s.json" % [states, name]
	if not FileAccess.file_exists(file):
		printerr("no state ", file)
		return false
	var sim := SaveCodec.decode(JSON.parse_string(FileAccess.get_file_as_string(file)))
	main._enter(sim)
	main.session.saving_enabled = false
	main.space.rig.system_zoom = main.space.rig.fit_radius(main.space.known_radius())
	return true


func slot_screen(world: int, slot: int, height: float = 10.0) -> Vector2:
	var view := main.space.worlds[world]
	return main.space.rig.to_screen(view.position + Vector2.from_angle(view.slot_angle(slot)) * (view.def.radius + height))


func button_screen(button: Control) -> Vector2:
	return button.global_position + button.size * 0.5
