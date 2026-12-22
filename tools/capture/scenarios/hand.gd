extends CaptureScenario
## A player who only does what the pointing hand shows, with real mouse input.
## Proves that every step of the opening can be found and carried out.
##
##   godot --headless --fixed-fps 20 res://tools/capture/capture.tscn -- --scenario=hand --minutes=40

const LOST_AFTER := 90.0


func play() -> void:
	stage.failed = stage.options.has("until")
	var minutes := float(stage.options.get("minutes", "30"))
	var main := stage.main
	await stage.wait(1.0)
	while main.on_title:
		await stage.click(main.title._new.get_global_rect().get_center())
		await stage.wait(1.0)
	await stage.wait(3.0)
	if stage.options.has("from"):
		main._enter(SaveCodec.decode(JSON.parse_string(FileAccess.get_file_as_string(stage.options["from"]))))
	var sim := main.session.sim
	var clicks := 0
	var since_hand := 0.0
	var goal := -1
	var goal_started := 0.0
	var lost := 0
	var pictured := {}
	while sim.time() < minutes * 60.0 and sim.goals.active() != null:
		if sim.goals.current != goal:
			if goal >= 0:
				print("%s  %-16s %5.0f s  %d clicks" % [_clock(sim.time()), sim.db.goals[goal].id, sim.time() - goal_started, clicks])
			goal = sim.goals.current
			goal_started = sim.time()
			clicks = 0
			if DisplayServer.get_name() != "headless":
				await stage.shot("hand_%02d_%s" % [goal, sim.goals.active().id])
		var guide := main.guide
		if main.picker.visible:
			await stage.click(stage.viewport.get_visible_rect().get_center(), 0.2)
			clicks += 1
			since_hand = 0.0
		elif not guide._target.is_empty() and not guide._target.has("wait") and guide._alpha > 0.7:
			since_hand = 0.0
			clicks += 1
			var kind := "%s_%s" % [guide._intention.get("do", "leave"), guide._intention.get("building", "")]
			if not pictured.has(kind) and DisplayServer.get_name() != "headless":
				pictured[kind] = true
				await stage.wait(0.6 if guide._target.has("to") else 0.0)
				await stage.shot("tip_" + kind)
			var at: Vector2 = guide._target["at"]
			if guide._target.has("to"):
				var to: Vector2 = guide._target["to"]
				await stage.move_mouse(at, 0.2)
				stage.press()
				await stage.move_mouse(to, 0.5)
				stage.release()
				await stage.wait(0.5)
			else:
				await stage.click(at, 0.08 if guide._target.get("fast", false) else 0.25)
				await stage.wait(0.1 if guide._target.get("fast", false) else 0.5)
		else:
			await stage.wait(0.5)
			since_hand += 0.5
			if fmod(since_hand, 25.0) == 0.0 and not main.chart.visible:
				await stage.click(main.hud.goal_center(), 0.2)
				clicks += 1
		if sim.time() - goal_started > LOST_AFTER * (lost + 1):
			lost += 1
			print("%s  slow at %s (%.0f s): queue %d, focus %d, chart %s, still %.0f, intention %s, target %s, stock %s" % [_clock(sim.time()), sim.goals.active().id, sim.time() - goal_started,
				sim.queue.entries.size(), main.space.rig.focus, main.chart.visible, guide._still, guide._intention, guide._target, _stock(sim)])
		elif sim.time() - goal_started < 1.0:
			lost = 0
		# Several goals can fall at once, so look at all that lie behind.
		var until: String = stage.options.get("until", "-")
		if sim.db.goals.slice(0, sim.goals.current).any(func(done: GoalDef) -> bool: return done.id == until):
			stage.failed = false
			break
	var file := FileAccess.open(stage.out + "/hand.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(SaveCodec.encode(sim), "", true, true))
	print("reached goal %d of %d at %s" % [sim.goals.current, sim.db.goals.size(), _clock(sim.time())])


func _stock(sim: Sim) -> String:
	var text := ""
	for item in sim.db.items:
		if sim.economy.home_stock(item.index) >= 1.0:
			text += "%s %d  " % [item.id, sim.economy.home_stock(item.index)]
	return text


func _clock(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
