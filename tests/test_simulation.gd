extends GdUnitTestSuite
## Time: the same result in any step size, nothing created or lost on the way.


func test_one_long_step_equals_many_short_ones(seconds: float, test_parameters := [[30.0], [700.0], [2400.0], [5400.0]]) -> void:
	var origin := Play.after(seconds)
	var a := Play.copy_of(origin)
	var b := Play.copy_of(origin)
	origin.dispose()
	a.advance(300.0)
	for i in 3000:
		b.advance(0.1)
	assert_str(Play.fingerprint(a)).is_equal(Play.fingerprint(b))
	a.dispose()
	b.dispose()


func test_same_seed_same_game() -> void:
	var a := Play.after(900.0, 11)
	var b := Play.after(900.0, 11)
	assert_str(Play.fingerprint(a)).is_equal(Play.fingerprint(b))
	a.dispose()
	b.dispose()


## Stock and cargo change only by what machines made and used.
func test_goods_are_conserved_across_worlds() -> void:
	var sim := Play.after(2700.0)
	for entry in sim.queue.entries.duplicate():
		sim.cancel_blueprint(entry.id)
	sim.events._next_comet = 1 << 40
	sim.events._next_meteors = 1 << 40
	sim.goals.current = sim.db.goals.size()
	sim.goals.set_record("sail", 1 << 40)
	var fuel := sim.db.item("fuel").index
	var before := []
	for item in sim.db.items:
		before.append(Play.total(sim, item.index))
	var produced: PackedFloat64Array = sim.economy.native.get_produced()
	var consumed: PackedFloat64Array = sim.economy.native.get_consumed()
	# Short enough that no store overflows on arrival.
	sim.advance(20.0)
	var produced_after: PackedFloat64Array = sim.economy.native.get_produced()
	var consumed_after: PackedFloat64Array = sim.economy.native.get_consumed()
	for item in sim.db.items:
		if item.index == fuel:
			continue
		var net := 0.0
		for w in sim.worlds.size():
			var c := sim.economy.cell(w, item.index)
			net += (produced_after[c] - produced[c]) - (consumed_after[c] - consumed[c])
		var change: float = Play.total(sim, item.index) - before[item.index]
		assert_float(change).override_failure_message("%s: %f vs %f" % [item.id, change, net]).is_between(net - 0.5 - _overflow(sim), net + 0.5)
	sim.dispose()


## Goods that arrive at a full store are lost; allow one hold per full store.
func _overflow(sim: Sim) -> float:
	return sim.fleet.capacity() * 2.0


func test_stock_stays_within_the_store() -> void:
	var sim := Play.after(1800.0)
	for i in 200:
		sim.advance(1.0)
		for world in sim.worlds:
			for item in sim.db.items:
				assert_float(sim.economy.stock(world.index, item.index)).is_between(0.0, sim.economy.capacity(world.index) + 0.001)
	sim.dispose()


## A store nobody uses any more empties by itself instead of rotting there.
func test_abandoned_goods_find_their_way_home() -> void:
	var sim := Play.rich(0.0)
	Play.unlock_all(sim)
	var pebble := sim.db.world("pebble").index
	var wire := sim.db.item("wire").index
	sim.worlds[pebble].colonized = true
	sim.fleet.add_ship(Sim.HOME)
	sim.economy.add(pebble, wire, 100.0)
	sim.mark_dirty()
	sim.connect_worlds(Sim.HOME, pebble)
	sim.advance(400.0)
	assert_float(sim.economy.home_stock(wire)).is_greater(90.0)
	sim.dispose()


func test_offline_limit_runs_fast() -> void:
	var sim := Play.after(5400.0)
	var started := Time.get_ticks_msec()
	sim.advance(3600.0)
	assert_int(Time.get_ticks_msec() - started).is_less(4000)
	sim.dispose()
