extends CaptureScenario
## Walks through bot-made save states: every world, the system view and menus.


func play() -> void:
	for name: String in ["normal_00180", "normal_00720", "normal_02700", "normal_05400", "normal_10800", "normal_panel_14"]:
		if not stage.load_state(name):
			continue
		var sim := stage.main.session.sim
		stage.main.space.show_system()
		await stage.wait(2.5)
		await stage.shot(name + "_system")
		stage.main.space.rig.focus_on(0)
		await stage.wait(2.0)
		await stage.shot(name + "_w0")
		if name in ["normal_05400", "normal_10800"]:
			for world in sim.worlds:
				if world.index > 0 and world.colonized:
					stage.main.space.rig.focus_on(world.index)
					await stage.wait(1.6)
					await stage.shot("%s_w%d" % [name, world.index])
