extends CaptureScenario
## Every menu and every special moment once.


func play() -> void:
	var main := stage.main
	var space := main.space
	if stage.load_state("normal_00720"):
		var sim := main.session.sim
		space.rig.focus_on(0, true)
		await stage.wait(1.0)
		for i in sim.worlds[0].slots.size():
			if sim.slot_at(0, i).building == "smelter" and sim.queue.at_slot(0, i) == null:
				main.dial.open(0, i)
				await stage.wait(0.6)
				await stage.shot("menu_inspect")
				main.dial._show(Dial.Page.RECIPE)
				await stage.wait(0.4)
				await stage.move_mouse(stage.button_screen(main.dial._buttons[1]))
				await stage.wait(0.3)
				await stage.shot("menu_recipe")
				main.dial.close()
				sim.demolish(0, i)
				main.dial.open(0, i)
				await stage.wait(0.6)
				await stage.move_mouse(stage.button_screen(main.dial._buttons[1]))
				await stage.wait(0.3)
				await stage.shot("menu_build")
				main.dial.close()
				break
		await stage.move_mouse(Vector2(700, 1000))
		main.chart.open()
		await stage.wait(0.8)
		await stage.shot("menu_chart")
		await stage.move_mouse(stage.button_screen(main.chart._nodes["outer_orbit"]))
		await stage.wait(0.3)
		await stage.shot("menu_chart_hover")
		main.chart.close()
		sim.doctrines.clear()
		main.picker.open()
		await stage.wait(1.2)
		await stage.move_mouse(Vector2(960, 540))
		await stage.wait(0.4)
		await stage.shot("menu_doctrine")
		main.picker.close()
		space.show_system()
		await stage.wait(1.6)
		await stage.shot("system_early")
		main.dial.close()
		(main._game_ui.get_child(3) as LanePanel).open(0)
		await stage.wait(0.6)
		await stage.shot("menu_lane")
		(main._game_ui.get_child(3) as LanePanel).close()
		sim.unlocked["world"]["rust"] = true
		sim.unlocked["world"]["cinder"] = true
		space.rig.focus_on(3)
		await stage.wait(1.6)
		await stage.shot("menu_colony")
	if stage.load_state("normal_05400"):
		var sim := main.session.sim
		space.show_system()
		await stage.wait(1.0)
		sim.events._next_comet = sim.tick + 1
		await stage.wait(9.0)
		await stage.shot("event_comet")
		sim.catch_comet()
		await stage.wait(1.5)
		await stage.shot("event_probe")
		sim.events._spawn_meteors()
		space.rig.focus_on(sim.events.meteors["world"])
		await stage.wait(4.0)
		await stage.shot("event_meteors")
		await stage.wait(3.0)
		await stage.shot("event_meteors_late")
		sim.surge.charges = 2
		sim.use_surge(space.rig.focus)
		await stage.wait(0.25)
		await stage.shot("event_surge")
		main.time_lapse.run(7200)
		space.show_system()
		await stage.wait(3.0)
		await stage.shot("time_lapse")
		await stage.wait(8.0)
		await stage.shot("time_lapse_done")
		main.time_lapse.visible = false
		main.session.held = false
	if stage.load_state("normal_panel_31"):
		space.show_system()
		await stage.wait(1.5)
		await stage.shot("sphere_31")
		space.rig.system_zoom = 0.9
		await stage.wait(1.5)
		await stage.shot("sphere_31_close")
		var sim := main.session.sim
		space.show_system()
		sim.economy.native.add_stock(sim.economy.dyson_cell, sim.dyson.parts_needed())
		await stage.wait(2.2)
		await stage.shot("finale_dark")
		await stage.wait(3.0)
		await stage.shot("finale_beams")
		await stage.wait(4.0)
		await stage.shot("finale_title")
