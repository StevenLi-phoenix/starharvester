extends SceneTree
## godot --headless -s tools/dev/profile.gd -- state.json : cost of an hour of catch-up.


func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var sim := SaveCodec.decode(JSON.parse_string(FileAccess.get_file_as_string(path)))
		var started := Time.get_ticks_usec()
		sim.advance(3600.0)
		print("%s: 1 h in %.2f s, %d ships, %d machines" % [path.get_file(), (Time.get_ticks_usec() - started) / 1e6, sim.fleet.ships.size(), sim.economy.machine_slots.size()])
		started = Time.get_ticks_usec()
		sim.economy.native.advance(36000)
		print("   solver alone %.3f s" % ((Time.get_ticks_usec() - started) / 1e6))
		sim.dispose()
	quit()
