extends SceneTree
## godot --headless --path . -s tools/bots/run_bots.gd -- [--style=normal] [--seeds=1] [--hours=8] [--picks=doctrine,...] [--out=dir] [--quiet] [--snapshots=dir] [--require-finish]

const SAMPLE := 30.0

var options := {"style": "all", "seeds": "1", "first_seed": "1", "hours": "8", "picks": "", "out": "", "quiet": "", "snapshots": "", "require-finish": ""}

## Moments worth keeping as save files for screenshots and tests.
const SNAPSHOT_TIMES := [60, 180, 360, 720, 1500, 2700, 5400, 7200, 9000, 10800, 12600]
const SNAPSHOT_PANELS := [1, 6, 14, 24, 31]


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	var styles: Array = ["novice", "normal", "expert"] if options["style"] == "all" else Array(String(options["style"]).split(","))
	var unfinished := 0
	for style: String in styles:
		for i in int(options["seeds"]):
			var report := play(style, int(options["first_seed"]) + i)
			if options["out"] != "":
				var file := FileAccess.open("%s/%s_%d%s.json" % [options["out"], style, report["seed"], ("_" + String(options["picks"]).replace(",", "-")) if options["picks"] != "" else ""], FileAccess.WRITE)
				file.store_string(JSON.stringify(report, "\t"))
			_print_report(report)
			if not report["finished"]:
				unfinished += 1
	quit(1 if unfinished > 0 and options["require-finish"] != "" else 0)


func play(style: String, seed_value: int) -> Dictionary:
	var started := Time.get_ticks_msec()
	var sim := Sim.new(null, seed_value)
	var bot := Bot.new(sim, style, seed_value * 7919, Array(String(options["picks"]).split(",", false)))
	var report := {"style": style, "seed": seed_value, "milestones": [], "samples": [], "gaps": [], "dead": [], "limits": {}}
	var note := func(what: String) -> void:
		report["milestones"].append([snappedf(sim.time(), 0.1), what])
	sim.goal_completed.connect(func(goal: GoalDef, _r: Dictionary) -> void: note.call("goal:" + goal.id))
	sim.tech_completed.connect(func(id: String) -> void: note.call("tech:" + id))
	sim.colony_landed.connect(func(world: int) -> void: note.call("land:" + sim.db.worlds[world].id))
	sim.doctrine_chosen.connect(func(id: String) -> void: note.call("doctrine:" + id))
	sim.dyson_panel_closed.connect(func(panels: int) -> void: note.call("panel:%d" % panels))

	var pending_times := SNAPSHOT_TIMES.duplicate()
	if options["snapshots"] != "":
		sim.dyson_panel_closed.connect(func(panels: int) -> void:
			if panels in SNAPSHOT_PANELS:
				_snapshot(sim, "%s_panel_%02d" % [style, panels]))
	var limit := float(options["hours"]) * 3600.0
	var next_sample := 0.0
	var idle_since := -1.0
	var last_action_time := 0.0
	var actions := 0
	while sim.time() < limit:
		bot.think()
		if bot.actions != actions:
			if sim.time() - last_action_time > 45.0:
				report["gaps"].append([snappedf(last_action_time, 1.0), snappedf(sim.time() - last_action_time, 1.0)])
			last_action_time = sim.time()
			actions = bot.actions
		sim.advance(1.0)
		if options["snapshots"] != "" and not pending_times.is_empty() and sim.time() >= pending_times[0]:
			_snapshot(sim, "%s_%05d" % [style, pending_times.pop_front()])
		if int(sim.time()) % 5 == 0:
			# Dead zone: nothing worth doing is payable soon, and nothing is being filled.
			var alive := sim.queue.entries.size() > 0 or not bot.plan.legal_orders(5.0).is_empty()
			if alive:
				if idle_since >= 0.0 and sim.time() - idle_since >= 20.0:
					report["dead"].append([idle_since, sim.time() - idle_since])
				idle_since = -1.0
			elif idle_since < 0.0:
				idle_since = sim.time()
			_count_limits(sim, report["limits"])
		if sim.time() >= next_sample:
			next_sample += SAMPLE
			report["samples"].append(_sample(sim, bot))
		if sim.dyson.is_complete():
			break
	report["finished"] = sim.dyson.is_complete()
	report["time"] = sim.time()
	report["actions"] = bot.actions
	report["stats"] = sim.stats.duplicate()
	report["doctrines"] = sim.doctrines.duplicate()
	report["wall_ms"] = Time.get_ticks_msec() - started
	report["state"] = describe(sim)
	bot.plan.sim = null
	sim.dispose()
	return report


func _snapshot(sim: Sim, name: String) -> void:
	var file := FileAccess.open("%s/%s.json" % [options["snapshots"], name], FileAccess.WRITE)
	file.store_string(JSON.stringify(SaveCodec.encode(sim), "", true, true))


func _count_limits(sim: Sim, limits: Dictionary) -> void:
	var reasons: PackedInt32Array = sim.economy.native.get_limits()
	var cells: PackedInt32Array = sim.economy.native.get_limit_cells()
	for m in reasons.size():
		var key := "running"
		match reasons[m]:
			1:
				key = "wants:" + sim.db.items[cells[m] % sim.economy.item_count].id
			2:
				key = "full:" + (sim.db.items[cells[m] % sim.economy.item_count].id if cells[m] < sim.economy.research_cell else "research")
			3:
				key = "power"
			4:
				key = "off"
		limits[key] = limits.get(key, 0) + 1


func _sample(sim: Sim, bot: Bot) -> Dictionary:
	var packs := 0.0
	var total := 0.0
	for item in sim.db.items:
		total += sim.economy.flow[item.index]
		if item.tier == 4:
			packs += sim.economy.flow[item.index]
	return {"t": snappedf(sim.time(), 1.0), "items_per_min": snappedf(total * 60.0, 0.1), "packs_per_min": snappedf(packs * 60.0, 0.1),
		"colonies": sim.colony_count(), "ships": sim.fleet.ships.size(), "techs": sim.research.completed.size(),
		"panels": sim.dyson.panels, "actions": bot.actions}


func describe(sim: Sim) -> Array:
	var lines := []
	for world in sim.worlds:
		if world.colonized:
			var parts := []
			for slot in world.slots:
				parts.append("--" if slot.is_empty() else "%s%s%d" % [slot.building.left(4), (":" + slot.recipe) if slot.recipe != "" else "", slot.level])
			lines.append("%s power %.0f/%.0f  %s" % [world.def.id, sim.economy.power_demand[world.index], sim.economy.power_supply[world.index], " ".join(parts)])
	return lines


func _print_report(report: Dictionary) -> void:
	print("\n== %s seed %d: %s at %s, %d actions, %d ms" % [report["style"], report["seed"], "FINISHED" if report["finished"] else "stopped", clock(report["time"]), report["actions"], report["wall_ms"]])
	if options["quiet"] != "":
		return
	var line := ""
	for milestone in report["milestones"]:
		line += "%s %s | " % [clock(milestone[0]), milestone[1]]
	print(line)
	var throughput := ""
	for i in range(0, report["samples"].size(), maxi(20, report["samples"].size() / 30)):
		var sample: Dictionary = report["samples"][i]
		throughput += "%s: %d/min packs %.1f col %d ships %d | " % [clock(sample["t"]), sample["items_per_min"], sample["packs_per_min"], sample["colonies"], sample["ships"]]
	print("flow  ", throughput)
	print("milestone gaps>4min ", _milestone_gaps(report["milestones"]))
	print("gaps>45s ", report["gaps"].size(), " longest ", _longest(report["gaps"]), "   dead>20s ", report["dead"].size(), " longest ", _longest(report["dead"]))
	var limits: Dictionary = report["limits"]
	var keys := limits.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return limits[a] > limits[b])
	var total := 0
	for key in keys:
		total += limits[key]
	var text := ""
	for key in keys.slice(0, 12):
		text += "%s %.0f%%  " % [key, 100.0 * limits[key] / total]
	print("limits ", text)
	for state in report["state"]:
		print("  ", state)


func _milestone_gaps(milestones: Array) -> String:
	var text := ""
	var last := 0.0
	for milestone: Array in milestones:
		if milestone[0] - last > 240.0:
			text += "%s +%dm (%s) | " % [clock(last), roundi((milestone[0] - last) / 60.0), milestone[1]]
		last = milestone[0]
	return text


func _longest(spans: Array) -> String:
	var best := [0.0, 0.0]
	for span in spans:
		if span[1] > best[1]:
			best = span
	return "%ds at %s" % [best[1], clock(best[0])]


func clock(seconds: float) -> String:
	return "%d:%02d:%02d" % [int(seconds) / 3600, int(seconds) / 60 % 60, int(seconds) % 60]
