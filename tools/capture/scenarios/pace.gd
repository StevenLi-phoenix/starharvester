extends CaptureScenario
## How long a frame takes, view by view, early and late in the game. Run it with
## vsync off on a machine that has nothing else to do.

const SECONDS := 8.0


func play() -> void:
	for state: String in stage.options.get("only", "normal_00360,normal_02700,normal_panel_31,seed_25").split(","):
		if not stage.load_state(state):
			continue
		var rig := stage.main.space.rig
		rig.focus_on(Sim.HOME)
		await _measure(state + " planet")
		stage.main.space.show_system()
		await _measure(state + " system")
		stage.main.chart.open()
		await _measure(state + " chart")
		stage.main.chart.close()
		await _measure_flights(state)


func _measure(what: String) -> void:
	await stage.wait(2.0)
	stage.reset_frame_times()
	await stage.wait(SECONDS)
	printraw(what, ": ")
	stage._report_frames()


## The camera on its way: worlds come into sight and leave it.
func _measure_flights(state: String) -> void:
	var space := stage.main.space
	stage.reset_frame_times()
	for world in stage.main.session.sim.worlds:
		if world.colonized:
			space.rig.focus_on(world.index)
			await stage.wait(1.0)
			space.show_system()
			await stage.wait(1.0)
	printraw(state, " flights: ")
	stage._report_frames()
