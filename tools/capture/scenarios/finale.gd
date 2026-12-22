extends CaptureScenario
## The ending, frame by frame.


func play() -> void:
	if not stage.load_state("normal_panel_31"):
		return
	var space := stage.main.space
	var sim := stage.main.session.sim
	space.show_system()
	await stage.wait(1.5)
	await stage.shot("finale_0_before")
	sim.economy.native.add_stock(sim.economy.dyson_cell, sim.dyson.parts_needed())
	for moment: Array in [[1.2, "1_dimming"], [2.2, "2_dark"], [0.9, "3_strike"], [0.7, "4_beams"], [0.9, "5_retreat"], [1.6, "6_wide"], [2.0, "7_title"], [2.0, "8_done"]]:
		await stage.wait(moment[0])
		await stage.shot("finale_" + moment[1])
