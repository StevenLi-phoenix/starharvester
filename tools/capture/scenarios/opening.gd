extends CaptureScenario
## Title, then the first minute exactly as a new player would click through it.


func play() -> void:
	await stage.wait(2.5)
	await stage.shot("title")
	stage.main.settings.open(false)
	await stage.wait(0.4)
	await stage.shot("settings")
	stage.main.settings.close()
	stage.main.new_game()
	await stage.wait(0.4)
	await stage.shot("opening_0_system")
	await stage.wait(2.0)
	await stage.shot("opening_1_haven")
	var sim := stage.main.session.sim
	await stage.wait(2.5)
	await stage.shot("opening_2_hint")
	for i in 9:
		await stage.click(stage.slot_screen(0, 0), 0.12)
	await stage.shot("opening_3_tapping")
	await stage.wait(0.6)
	var dial := stage.main.dial
	stage.main.dial.open(0, 0)
	await stage.wait(0.5)
	await stage.shot("opening_4_build_menu")
	if dial._buttons.size() > 0:
		await stage.move_mouse(stage.button_screen(dial._buttons[0]), 0.2)
		await stage.wait(0.2)
		await stage.shot("opening_5_build_hover")
		await stage.click(stage.button_screen(dial._buttons[0]))
	await stage.wait(1.0)
	await stage.shot("opening_6_blueprint")
	await stage.wait(6.0)
	await stage.shot("opening_7_running")
	print("goal ", sim.goals.current, " stock ", sim.economy.home_stock(0))
