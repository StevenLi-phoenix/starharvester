extends CaptureScenario
## Lets someone without a screen play: orders come from a text file, one per
## line, and the game stands still between them.
##
##   click X Y | right X Y | hold X Y SECONDS | drag X1 Y1 X2 Y2 | move X Y
##   scroll X Y STEPS | key NAME | wait SECONDS | shot NAME | load STATE | quit
##
##   away SECONDS   as if the game had been closed for so long
##   sky comet|meteors|flare   brings one on right away
##   film NAME SECONDS   twelve pictures spread over that time, in <out>/NAME/
##
## Coordinates are pixels of a picture that is --picture=1280 wide.
## Orders are read from <out>/orders.txt as they are appended; <out>/done.txt
## holds the number of orders carried out.

const LONGEST_WAIT := 600.0
const FILM_PICTURES := 12.0


func play() -> void:
	var orders := stage.out + "/orders.txt"
	var done := 0
	_note(done)
	while true:
		stage.viewport.process_mode = Node.PROCESS_MODE_DISABLED
		var lines: PackedStringArray = []
		while lines.size() <= done:
			OS.delay_msec(40)
			await stage.get_tree().process_frame
			if FileAccess.file_exists(orders):
				# The last piece is an unfinished line or nothing.
				lines = FileAccess.get_file_as_string(orders).split("\n")
				lines.resize(lines.size() - 1)
		stage.viewport.process_mode = Node.PROCESS_MODE_INHERIT
		while done < lines.size():
			var words := lines[done].strip_edges().split(" ", false)
			if not words.is_empty():
				if words[0] == "quit":
					_note(done + 1)
					return
				await _obey(words)
			done += 1
		_note(done)


func _obey(words: PackedStringArray) -> void:
	var zoom := stage.viewport.get_visible_rect().size.x / float(stage.options.get("picture", "1280"))
	var at := Vector2(float(words[1]), float(words[2])) * zoom if words.size() > 2 else Vector2.ZERO
	match words[0]:
		"click":
			await stage.click(at, 0.15)
			await stage.wait(0.3)
		"right":
			await stage.move_mouse(at, 0.15)
			stage.press(MOUSE_BUTTON_RIGHT)
			await stage.wait(0.05)
			stage.release(MOUSE_BUTTON_RIGHT)
			await stage.wait(0.3)
		"hold":
			await stage.move_mouse(at, 0.15)
			stage.press()
			await stage.wait(clampf(float(words[3]), 0.05, 10.0))
			stage.release()
		"drag":
			await stage.move_mouse(at, 0.15)
			stage.press()
			await stage.wait(0.1)
			await stage.move_mouse(Vector2(float(words[3]), float(words[4])) * zoom, 0.6)
			await stage.wait(0.1)
			stage.release()
			await stage.wait(0.3)
		"move":
			await stage.move_mouse(at, 0.2)
			await stage.wait(0.5)
		"scroll":
			await stage.move_mouse(at, 0.1)
			for i in absi(int(words[3])):
				stage.press(MOUSE_BUTTON_WHEEL_UP if int(words[3]) > 0 else MOUSE_BUTTON_WHEEL_DOWN)
				await stage.wait(0.05)
			await stage.wait(0.6)
		"key":
			await stage.key(OS.find_keycode_from_string(words[1]))
			await stage.wait(0.3)
		"wait":
			await _pass(clampf(float(words[1]), 0.0, LONGEST_WAIT))
		"load":
			# Saves go to a folder of this session, so the title can offer the game again.
			if stage.load_state(words[1]):
				stage.main.session.saving_enabled = true
			await stage.wait(1.0)
		"away":
			stage.main.time_lapse.run(float(words[1]))
		"sky":
			var events := stage.main.session.sim.events
			var now := stage.main.session.sim.tick
			match words[1]:
				"comet":
					events._next_comet = now
				"meteors":
					events._next_meteors = now
				"flare":
					events._next_flare = now
		"shot":
			await stage.shot(words[1])
		"film":
			var seconds := clampf(float(words[2]), 0.4, 60.0)
			stage.film_fps = 60.0 * FILM_PICTURES * stage.get_process_delta_time() / seconds
			stage.film(words[1])
			await stage.wait(seconds)
			stage.film("")
		_:
			print("unknown order: ", " ".join(words))


## Long waits run the simulation several times faster than the picture.
func _pass(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var session := stage.main.session
		var delta := stage.get_process_delta_time()
		if left > 5.0 and session.is_running() and not stage.main.on_title:
			var extra := snappedf(delta * 7.0, Sim.STEP)
			session.sim.advance(extra)
			left -= extra
		left -= delta
		await stage.get_tree().process_frame


func _note(count: int) -> void:
	var file := FileAccess.open(stage.out + "/done.txt", FileAccess.WRITE)
	file.store_string(str(count))
