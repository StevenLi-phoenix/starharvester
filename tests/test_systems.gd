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


func test_a_long_storm_lasts_twice_as_long() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	sim.dyson.panels = 12
	assert_bool(sim.choose_doctrine("long_storm")).is_true()
	sim.surge.charges = 1
	sim.use_surge(Sim.HOME)
	assert_float((sim.worlds[Sim.HOME].surge_until - sim.tick) * Sim.STEP).is_equal_approx(sim.db.balance.surge_duration * 2.0, 0.01)
	sim.dispose()


func test_the_sphere_opens_two_more_choices() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	assert_array(sim.open_doctrine_tiers()).is_equal([0, 1, 2, 3])
	assert_bool(sim.choose_doctrine("masterwork")).is_false()
	sim.build(Sim.HOME, 1, "smelter", "plate")
	sim.advance(1.0)
	var before := sim.upgrade_cost(Sim.HOME, 1)
	sim.dyson.panels = 4
	assert_bool(sim.choose_doctrine("masterwork")).is_true()
	assert_bool(sim.choose_doctrine("overdrive")).is_false()
	assert_int(sim.level_cap()).is_equal(15)
	var after := sim.upgrade_cost(Sim.HOME, 1)
	for item: int in before:
		assert_float(after[item]).is_less(before[item])
	sim.dispose()


func test_the_next_alignment_is_announced_to_the_second() -> void:
	var sim := Play.after(3000.0)
	var announced := 0
	for i in 600:
		var left := sim.events.next_alignment()
		if left > 0.0:
			announced += 1
			sim.advance(left - 0.75)
			assert_bool(sim.events.aligned_worlds.is_empty()).is_true()
			sim.advance(1.5)
			assert_bool(sim.events.aligned_worlds.is_empty()).is_false()
			break
		sim.advance(5.0)
	assert_int(announced).is_equal(1)
	sim.dispose()


func test_endless_research_does_not_wait_for_the_sphere() -> void:
	var sim := Play.rich(100.0)
	assert_bool(sim.research.can_queue("endless_industry")).is_false()
	Play.unlock_all(sim)
	assert_bool(sim.research.is_exhausted()).is_true()
	assert_bool(sim.research.enqueue("endless_industry")).is_true()
	assert_bool(sim.research.is_exhausted()).is_false()
	sim.dispose()


func test_nobody_stocks_up_for_labs_that_are_done() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	var pebble := sim.db.world("pebble").index
	sim.worlds[pebble].colonized = true
	sim.build(pebble, 1, "assembler", "gold_pack")
	sim.connect_worlds(Sim.HOME, pebble)
	sim.advance(1.0)
	var sail := sim.db.item("sail").index
	assert_float(sim.fleet.target(pebble, sail)).is_equal(0.0)
	sim.research.enqueue("endless_industry")
	sim.advance(1.0)
	assert_float(sim.fleet.target(pebble, sail)).is_greater(0.0)
	sim.dispose()


## Rewards and refunds land at home; the way from the makers may lead past it.
func test_home_sends_what_it_hoards_to_those_who_cannot_make_it() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	for id: String in ["cinder", "rust"]:
		var world := sim.db.world(id).index
		sim.worlds[world].colonized = true
	var cinder := sim.db.world("cinder").index
	var rust := sim.db.world("rust").index
	sim.worlds[rust].slots[1].building = "assembler"
	sim.worlds[rust].slots[1].recipe = "frame"
	sim.worlds[rust].slots[1].level = 1
	sim.worlds[cinder].slots[1].building = "launcher"
	sim.worlds[cinder].slots[1].recipe = "launch"
	sim.worlds[cinder].slots[1].level = 1
	sim.mark_dirty()
	sim.connect_worlds(rust, cinder)
	sim.connect_worlds(Sim.HOME, cinder)
	sim.advance(1.0)
	var frame := sim.db.item("frame").index
	assert_array(Array(sim.fleet.items_between(Sim.HOME, cinder))).contains([frame])
	assert_array(Array(sim.fleet.items_between(rust, cinder))).contains([frame])
	sim.dispose()


func test_spare_beamed_power_drives_machines_harder() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	sim.build(Sim.HOME, 1, "smelter", "plate")
	sim.advance(1.0)
	var plain := sim.economy.static_rate(sim.slot_at(Sim.HOME, 1))
	assert_float(sim.economy.beam_bonus(Sim.HOME)).is_equal(0.0)
	sim.dyson.panels = 10
	sim.mark_dirty()
	sim.advance(1.0)
	var bonus := sim.economy.beam_bonus(Sim.HOME)
	assert_float(bonus).is_equal_approx(sim.db.balance.beam_rate * sim.dyson.power_per_world() / 100.0, 0.001)
	assert_float(sim.economy.static_rate(sim.slot_at(Sim.HOME, 1))).is_equal_approx(plain * (1.0 + bonus), 0.001)
	# A hungry world keeps less of it.
	sim.slot_at(Sim.HOME, 1).level = 80
	sim.mark_dirty()
	sim.advance(1.0)
	assert_float(sim.economy.beam_bonus(Sim.HOME)).is_less(bonus)
	sim.dispose()


func test_seed_ships_follow_the_sphere() -> void:
	var sim := Play.after(2400.0)
	sim.goals.current = sim.db.goals.size()
	sim.dyson.panels = 1
	sim.advance(300.0)
	assert_object(sim.goals.active()).is_null()
	sim.dyson.panels = sim.dyson.total_panels()
	sim.advance(1.0)
	assert_str(sim.goals.active().condition["type"]).is_equal("voyage")
	assert_int(sim.voyages.cargo.size()).is_equal(Voyages.KINDS)
	sim.advance(10.0)
	assert_float(sim.voyages.progress()).is_greater(0.0)
	var copy := Play.copy_of(sim)
	assert_dict(copy.voyages.cargo).is_equal(sim.voyages.cargo)
	for game: Sim in [sim, copy]:
		game.advance(200.0)
	assert_str(Play.fingerprint(copy)).is_equal(Play.fingerprint(sim))
	copy.dispose()
	sim.dispose()


## A home world that makes circuits, all the way from the ore.
func _circuit_town() -> Sim:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	var home := sim.worlds[Sim.HOME]
	for plan: Array in [[1, "smelter", "wire"], [3, "smelter", "glass"], [4, "assembler", "circuit"], [5, "assembler", "motor"], [7, "smelter", "plate"]]:
		home.slots[plan[0]].building = plan[1]
		home.slots[plan[0]].recipe = plan[2]
		home.slots[plan[0]].level = 1
	for i in home.slots.size():
		if home.slots[i].deposit >= 0:
			home.slots[i].building = "miner"
			home.slots[i].level = 1
	# Silica comes from the moon.
	var pebble := sim.db.world("pebble").index
	sim.worlds[pebble].colonized = true
	for slot in sim.worlds[pebble].slots:
		if slot.deposit == sim.db.item("silica").index:
			slot.building = "miner"
			slot.level = 1
	sim.mark_dirty()
	sim.advance(1.0)
	sim.goals.current = sim.db.goals.size()
	sim.dyson.panels = sim.dyson.total_panels()
	return sim


## Full stores are what a seed ship is for.
func test_a_seed_ship_loads_from_full_stores_and_leaves() -> void:
	var sim := _circuit_town()
	var circuit := sim.db.item("circuit").index
	var motor := sim.db.item("motor").index
	var sent := []
	sim.seed_launched.connect(func(number: int) -> void: sent.append(number))
	sim.surge.charges = 0
	for i in 200:
		sim.economy.refund(circuit, 20.0)
		sim.economy.refund(motor, 20.0)
		sim.advance(1.0)
		if i < 100:
			assert_int(sim.voyages.launched).is_equal(0)
		else:
			sim.launch_seed()
	assert_array(sim.voyages.cargo.keys()).is_equal([circuit, motor])
	assert_array(sent).contains([1])
	assert_int(sim.voyages.launched).is_equal(sent.size())
	assert_int(sim.surge.charges).is_greater(0)
	# At the pace of the crane, not all at once.
	assert_int(sent.size()).is_less(4)
	sim.dispose()


func test_every_star_adds_to_all_output() -> void:
	var sim := _circuit_town()
	var smelter := sim.slot_at(Sim.HOME, 1)
	sim.advance(1.0)
	var before := sim.economy.static_rate(smelter)
	sim.voyages.loaded = sim.voyages.cargo.duplicate()
	assert_bool(sim.launch_seed()).is_true()
	assert_bool(sim.launch_seed()).override_failure_message("the next hold is empty").is_false()
	sim.advance(1.0)
	assert_float(sim.economy.static_rate(smelter)).is_equal_approx(before * (1.0 + sim.db.balance.star_rate), 0.001)
	assert_float(sim.economy.sphere_bonus(Sim.HOME)).is_greater_equal(sim.db.balance.star_rate - 0.0001)
	sim.dispose()


func test_a_broken_line_does_not_hold_the_seed_ship() -> void:
	var sim := _circuit_town()
	sim.advance(1.0)
	var circuit := sim.db.item("circuit").index
	var motor := sim.db.item("motor").index
	assert_array(sim.voyages.cargo.keys()).is_equal([circuit, motor])
	# Nobody makes glass any more: the circuits will never come.
	sim.demolish(Sim.HOME, 3)
	sim.economy.take(Sim.HOME, circuit, 1e9)
	sim.advance(40.0)
	assert_array(sim.voyages.cargo.keys()).is_equal([motor])
	sim.dispose()


func test_goods_taken_off_the_seed_ship_go_back_home() -> void:
	var sim := _circuit_town()
	sim.advance(1.0)
	var circuit := sim.db.item("circuit").index
	sim.demolish(Sim.HOME, 4)
	sim.economy.take(Sim.HOME, circuit, 1e9)
	sim.voyages.loaded[circuit] = 20.0
	sim.advance(40.0)
	assert_bool(sim.voyages.cargo.has(circuit)).is_false()
	assert_float(sim.economy.home_stock(circuit)).is_equal_approx(20.0, 0.001)
	sim.dispose()


func test_constellations_close_after_five_six_and_seven_stars() -> void:
	var closing := range(1, 32).filter(func(number: int) -> bool: return Voyages.closes_constellation(number))
	assert_array(closing).is_equal([5, 11, 18, 26, 31])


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
	assert_int(sim.dyson.rings).is_equal(3)
	sim.advance(60.0)
	sim.dispose()


## With the sphere done the factory still has something to work for.
func test_launchers_lay_rings_round_the_closed_sphere() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	sim.economy.refund(sim.db.item("alloy").index, 100.0)
	sim.build(Sim.HOME, 1, "launcher")
	sim.build(Sim.HOME, 3, "smelter", "plate")
	sim.dyson.panels = sim.dyson.total_panels()
	sim.economy.refund(sim.db.item("sail").index, 50.0)
	sim.economy.refund(sim.db.item("frame").index, 50.0)
	sim.advance(10.0)
	var before := sim.economy.static_rate(sim.slot_at(Sim.HOME, 3))
	assert_float(sim.dyson.parts_done()).is_greater(0.0)
	sim.economy.native.add_stock(sim.economy.dyson_cell, sim.dyson.parts_needed())
	sim.advance(1.0)
	assert_int(sim.dyson.rings).is_equal(1)
	assert_float(sim.economy.static_rate(sim.slot_at(Sim.HOME, 3))).is_equal_approx(before * (1.0 + sim.db.balance.ring_rate), 0.001)
	var copy := Play.copy_of(sim)
	assert_int(copy.dyson.rings).is_equal(1)
	copy.dispose()
	sim.dispose()


func test_a_careless_player_still_leaves_home() -> void:
	var sim := Play.after(3600.0, 3, "novice")
	assert_int(sim.colony_count()).is_greater(1)
	sim.dispose()
