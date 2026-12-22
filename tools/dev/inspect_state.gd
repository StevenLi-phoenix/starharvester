extends SceneTree
## gd -s tools/dev/inspect_state.gd -- file.json [seconds]: what every machine and lane is doing.


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var sim := SaveCodec.decode(JSON.parse_string(FileAccess.get_file_as_string(arguments[0])))
	sim.advance(float(arguments[1]) if arguments.size() > 1 else 60.0)
	var usage: PackedFloat64Array = sim.economy.native.get_utilization()
	var limits: PackedInt32Array = sim.economy.native.get_limits()
	var cells: PackedInt32Array = sim.economy.native.get_limit_cells()
	var names := func(cell: int) -> String:
		return sim.db.items[cell % sim.economy.item_count].id if cell >= 0 and cell < sim.economy.research_cell else str(cell)
	for world in sim.worlds:
		if not world.colonized:
			continue
		print("== ", world.def.id, "  power %.0f/%.0f cap %.0f" % [sim.economy.power_demand[world.index], sim.economy.power_supply[world.index], sim.economy.capacity(world.index)])
		var line := ""
		for slot in world.slots:
			if slot.machine < 0:
				line += "%s%d | " % [slot.building if slot.building != "" else "--", slot.level]
				continue
			var product := sim.economy.product_of(slot)
			line += "%s%d %.0f%% of %.2f/s %s | " % [names.call(product) if product >= 0 else slot.building, slot.level, usage[slot.machine] * 100.0, sim.economy.nominal_rate(world.index, slot),
				["", "wants ", "full ", "power", "off"][limits[slot.machine]] + (names.call(cells[slot.machine]) if limits[slot.machine] in [1, 2] else "")]
		print(line)
		var stock := ""
		for item in sim.db.items:
			var amount := sim.economy.stock(world.index, item.index)
			if amount >= 1.0:
				stock += "%s %.0f/%.0f  " % [item.id, amount, sim.fleet.target(world.index, item.index)]
		print("   ", stock)
	for i in sim.fleet.links.size():
		var link := sim.fleet.links[i]
		var flying := 0
		for ship in sim.fleet.ships:
			if ship.link == i and ship.state == Ship.State.FLYING:
				flying += 1
		print("lane %s-%s ships %d (%d flying) fill %.2f backlog %.1f  -> %s  <- %s" % [sim.db.worlds[link.a].id, sim.db.worlds[link.b].id, sim.fleet.ships_on(i), flying, link.fill, link.backlog,
			Array(sim.fleet.items_between(link.a, link.b)).map(names), Array(sim.fleet.items_between(link.b, link.a)).map(names)])
	for entry in sim.queue.entries:
		var missing := {}
		for item in entry.cost:
			missing[sim.db.items[item].id] = [roundi(entry.missing(item)), entry.cost[item]]
		print("blueprint ", entry.kind, " ", entry.building, " missing ", missing)
	print("hold ", sim.fleet.capacity(), " speed ", sim.fleet.speed())
	sim.dispose()
	quit()
