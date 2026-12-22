extends CaptureScenario
## Films the title and the first minute, clicked through with the real mouse.


func play() -> void:
	stage.film("opening")
	await stage.wait(2.0)
	await stage.shot("title")
	await stage.click(stage.button_screen(stage.main.title._new), 0.6)
	await stage.wait(3.5)
	await stage.shot("opening_1_haven")
	var dial := stage.main.dial
	var sim := stage.main.session.sim
	for i in 11:
		await stage.click(stage.slot_screen(0, 0), 0.12)
		if i == 5:
			await stage.shot("opening_2_digging")
	await stage.move_mouse(stage.button_screen(dial._buttons[0]), 0.4)
	await stage.wait(0.3)
	await stage.shot("opening_3_menu")
	await stage.click(stage.button_screen(dial._buttons[0]))
	await stage.wait(0.25)
	await stage.shot("opening_4_landing")
	await stage.wait(6.0)
	await stage.shot("opening_5_running")
	stage.film("")
	print("goal ", sim.goals.current, " stock ", sim.economy.home_stock(0))
