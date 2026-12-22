extends GdUnitTestSuite
## Orbits, freight, research, events, goals and the sphere.


func test_orbits_repeat_and_follow_kepler() -> void:
	var sim := Sim.new()
	var home := sim.db.worlds[Sim.HOME]
	var year := sim.db.balance.home_period
	assert_vector(sim.orrery.position(Sim.HOME, 12.0)).is_equal_approx(sim.orrery.position(Sim.HOME, 12.0 + year), Vector2(0.5, 0.5))
	assert_float(sim.orrery.position(Sim.HOME, 77.0).length()).is_equal_approx(home.orbit_radius, 0.5)
	var rust := sim.db.world("rust")
	var expected := year * pow(rust.orbit_radius / home.orbit_radius, 1.5)
	assert_vector(sim.orrery.position(rust.index, 5.0)).is_equal_approx(sim.orrery.position(rust.index, 5.0 + expected), Vector2(1, 1))
	sim.dispose()


func test_ships_carry_what_the_other_side_needs() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	var pebble := sim.db.world("pebble").index
	sim.worlds[pebble].colonized = true
	sim.fleet.add_ship(Sim.HOME)
	sim.fleet.add_ship(pebble)
	sim.build(pebble, 0, "miner")
	sim.build(Sim.HOME, 1, "smelter", "glass")
	var silica := sim.db.item("silica").index
	sim.economy.take(Sim.HOME, silica, 1000.0)
	var link := sim.connect_worlds(Sim.HOME, pebble)
	assert_int(sim.fleet.ships_on(link)).is_equal(1)
	assert_int(sim.connect_worlds(pebble, Sim.HOME)).is_equal(-1)
	sim.advance(120.0)
	assert_float(sim.economy.made[sim.economy.cell(Sim.HOME, sim.db.item("glass").index)]).is_greater(0.05)
	assert_int(sim.fleet.ships.size()).is_equal(2)
	sim.disconnect_worlds(link)
	assert_int(sim.fleet.idle_ships()).is_equal(2)
	sim.dispose()


func test_research_needs_labs_and_packs() -> void:
	var sim := Play.rich(100.0)
	var red := sim.db.item("red_pack").index
	assert_bool(sim.research.enqueue("rocketry")).is_false()
	assert_bool(sim.research.enqueue("solar")).is_true()
	assert_bool(sim.research.enqueue("rocketry")).is_true()
	sim.advance(20.0)
	assert_int(sim.research.completed.size()).is_equal(0)
	sim.build(Sim.HOME, 1, "lab")
	var before := sim.economy.home_stock(red)
	sim.advance(60.0)
	assert_bool(sim.research.is_done("solar")).is_true()
	assert_bool(sim.is_building_unlocked("solar")).is_true()
	assert_float(sim.economy.home_stock(red)).is_less(before)
	sim.dispose()


func test_switching_research_keeps_progress() -> void:
	var sim := Play.rich(100.0)
	sim.build(Sim.HOME, 1, "lab")
	sim.research.enqueue("solar")
	sim.advance(12.0)
	var progress := sim.research.progress_of("solar")
	assert_float(progress).is_greater(0.0)
	sim.research.remove("solar")
	assert_float(sim.research.progress_of("solar")).is_equal_approx(progress, 0.02)
	sim.dispose()


func test_surge_multiplies_output_for_a_while() -> void:
	var sim := Play.rich(100.0)
	sim.build(Sim.HOME, 0, "miner")
	sim.rebuild()
	var slot := sim.slot_at(Sim.HOME, 0)
	var normal := sim.economy.nominal_rate(Sim.HOME, slot)
	assert_bool(sim.use_surge(Sim.HOME)).is_false()
	sim.surge.charges = 1
	assert_bool(sim.use_surge(Sim.HOME)).is_true()
	assert_float(sim.economy.nominal_rate(Sim.HOME, slot)).is_equal_approx(normal * sim.db.balance.surge_power, 0.001)
	sim.advance(sim.db.balance.surge_duration + 1.0)
	assert_float(sim.economy.nominal_rate(Sim.HOME, slot)).is_equal_approx(normal, 0.001)
	sim.dispose()


func test_comet_can_be_caught_once() -> void:
	var sim := Play.after(1500.0)
	sim.events.comet = {}
	sim.events._next_comet = sim.tick
	sim.advance(1.0)
	assert_dict(sim.events.comet).is_not_empty()
	assert_bool(sim.catch_comet()).is_true()
	assert_bool(sim.catch_comet()).is_false()
	var caught := [{}]
	sim.comet_gone.connect(func(loot: Dictionary) -> void: caught[0] = loot)
	sim.advance(20.0)
	assert_dict(caught[0]).is_not_empty()
	sim.dispose()


func test_missed_meteors_only_stun() -> void:
	var sim := Play.after(1800.0)
	var before := []
	for world in sim.worlds:
		for slot in world.slots:
			before.append(slot.building)
	sim.events._spawn_meteors()
	assert_bool(sim.pop_meteor(0)).is_true()
	sim.advance(40.0)
	assert_dict(sim.events.meteors).is_empty()
	var after := []
	for world in sim.worlds:
		for slot in world.slots:
			after.append(slot.building)
	assert_int(after.count("")).is_less_equal(before.count(""))
	sim.dispose()


func test_alignments_happen_and_can_be_predicted() -> void:
	var sim := Play.after(2400.0)
	var seen := [0]
	sim.alignment_changed.connect(func(worlds: PackedInt32Array) -> void: seen[0] += 1 if not worlds.is_empty() else 0)
	sim.advance(3600.0)
	assert_int(seen[0]).is_greater(2)
	sim.dispose()


func test_goals_advance_and_pay() -> void:
	var sim := Play.rich(20.0)
	var paid := []
	sim.goal_completed.connect(func(goal: GoalDef, reward: Dictionary) -> void: paid.append(goal.id))
	sim.build(Sim.HOME, 0, "miner")
	sim.advance(1.0)
	sim.build(Sim.HOME, 2, "miner")
	sim.advance(1.0)
	assert_array(paid).contains(["first_miner", "second_miner"])
	sim.dispose()


func test_the_last_panel_ends_the_story_but_not_the_game() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	var closed := [0]
	var finished := [0]
	sim.dyson_panel_closed.connect(func(_p: int) -> void: closed[0] += 1)
	sim.sphere_completed.connect(func() -> void: finished[0] += 1)
	for i in sim.dyson.total_panels() + 3:
		sim.economy.native.add_stock(sim.economy.dyson_cell, 1e6)
		sim.advance(1.0)
	assert_int(closed[0]).is_equal(sim.dyson.total_panels())
	assert_int(finished[0]).is_equal(1)
	assert_int(sim.won_tick).is_greater(0)
	assert_bool(sim.research.can_queue("endless_industry")).is_true()
	sim.advance(60.0)
	sim.dispose()


func test_a_careless_player_still_leaves_home() -> void:
	var sim := Play.after(3600.0, 3, "novice")
	assert_int(sim.colony_count()).is_greater(1)
	sim.dispose()
