extends GdUnitTestSuite
## Building, upgrading, moving and taking down, as the player does it.

const VEIN := 0
const PAD := 1

var sim: Sim


func before_test() -> void:
	sim = Play.rich()


func after_test() -> void:
	sim.dispose()


func test_tapping_yields_ore_only_from_bare_veins() -> void:
	var iron := sim.db.item("iron_ore").index
	var before := sim.economy.home_stock(iron)
	assert_int(sim.tap(Sim.HOME, VEIN)).is_equal(iron)
	assert_float(sim.economy.home_stock(iron)).is_equal(before + sim.db.balance.tap_yield)
	assert_int(sim.tap(Sim.HOME, PAD)).is_equal(-1)
	sim.build(Sim.HOME, VEIN, "miner")
	assert_int(sim.tap(Sim.HOME, VEIN)).is_equal(-1)


func test_affordable_building_stands_at_once() -> void:
	sim.build(Sim.HOME, VEIN, "miner")
	assert_str(sim.slot_at(Sim.HOME, VEIN).building).is_equal("miner")
	assert_int(sim.queue.entries.size()).is_equal(0)


func test_miners_need_veins_and_others_need_free_ground() -> void:
	assert_object(sim.build(Sim.HOME, PAD, "miner")).is_null()
	assert_object(sim.build(Sim.HOME, VEIN, "smelter")).is_null()
	assert_object(sim.build(Sim.HOME, PAD, "reactor")).is_null()


func test_blueprint_waits_for_material_and_refunds_on_cancel() -> void:
	var poor := Sim.new()
	var iron := poor.db.item("iron_ore").index
	poor.economy.add(Sim.HOME, iron, 6.0)
	var entry := poor.build(Sim.HOME, VEIN, "miner")
	assert_float(entry.progress()).is_equal_approx(0.6, 0.001)
	assert_float(poor.economy.home_stock(iron)).is_equal(0.0)
	assert_bool(poor.cancel_blueprint(entry.id)).is_true()
	assert_float(poor.economy.home_stock(iron)).is_equal(6.0)
	poor.build(Sim.HOME, VEIN, "miner")
	for i in 4:
		poor.tap(Sim.HOME, 2)
	assert_str(poor.slot_at(Sim.HOME, VEIN).building).is_equal("miner")
	poor.dispose()


func test_demolishing_returns_everything() -> void:
	var before: PackedFloat64Array = sim.economy.native.get_stocks()
	sim.build(Sim.HOME, PAD, "smelter", "plate")
	sim.upgrade(Sim.HOME, PAD)
	sim.upgrade(Sim.HOME, PAD)
	assert_int(sim.slot_at(Sim.HOME, PAD).level).is_equal(3)
	sim.demolish(Sim.HOME, PAD)
	var after: PackedFloat64Array = sim.economy.native.get_stocks()
	for c in sim.economy.item_count:
		assert_float(after[c]).is_equal_approx(before[c], 0.001)


func test_a_full_store_does_not_swallow_a_refund() -> void:
	sim.build(Sim.HOME, PAD, "smelter", "plate")
	var paid: Dictionary = sim.slot_at(Sim.HOME, PAD).invested.duplicate()
	var brim := sim.economy.capacity(Sim.HOME)
	for item: int in paid:
		sim.economy.add(Sim.HOME, item, brim)
	sim.demolish(Sim.HOME, PAD)
	for item: int in paid:
		assert_float(sim.economy.home_stock(item)).is_equal_approx(brim + paid[item], 0.001)
	sim.advance(5.0)
	for item: int in paid:
		assert_float(sim.economy.home_stock(item)).is_greater(brim)


func test_level_cap_holds_until_refit() -> void:
	sim.build(Sim.HOME, PAD, "smelter", "plate")
	for i in 5:
		sim.upgrade(Sim.HOME, PAD)
	assert_int(sim.slot_at(Sim.HOME, PAD).level).is_equal(sim.db.balance.base_level_cap)
	assert_dict(sim.upgrade_cost(Sim.HOME, PAD)).is_empty()


func test_neighbours_in_a_chain_connect_and_speed_up() -> void:
	sim.build(Sim.HOME, 0, "miner")
	sim.build(Sim.HOME, 4, "smelter", "plate")
	sim.rebuild()
	assert_float(sim.slot_at(Sim.HOME, 4).boost).is_equal(1.0)
	assert_bool(sim.move(Sim.HOME, 4, 1)).is_true()
	sim.rebuild()
	assert_float(sim.slot_at(Sim.HOME, 1).boost).is_equal_approx(1.0 + sim.db.balance.adjacency_bonus, 0.001)
	assert_array(Array(sim.slot_at(Sim.HOME, 0).pipes)).contains([1])


func test_moving_swaps_but_never_leaves_the_vein() -> void:
	sim.build(Sim.HOME, 0, "miner")
	assert_bool(sim.move(Sim.HOME, 0, 1)).is_false()
	assert_bool(sim.move(Sim.HOME, 0, 2)).is_true()
	assert_str(sim.slot_at(Sim.HOME, 2).building).is_equal("miner")
	assert_bool(sim.slot_at(Sim.HOME, 0).is_empty()).is_true()
	assert_int(sim.slot_at(Sim.HOME, 0).deposit).is_equal(sim.db.item("iron_ore").index)


func test_queue_is_limited_when_nothing_is_affordable() -> void:
	var poor := Sim.new()
	for slot in [0, 2, 6]:
		assert_object(poor.build(Sim.HOME, slot, "miner")).is_not_null()
	assert_object(poor.build(Sim.HOME, 8, "miner")).is_null()
	poor.dispose()


func test_doctrine_is_chosen_once() -> void:
	assert_bool(sim.choose_doctrine("deep_bore")).is_false()
	sim.research.completed["electronics"] = 1
	assert_array(sim.open_doctrine_tiers()).is_equal([0])
	assert_bool(sim.choose_doctrine("deep_bore")).is_true()
	assert_bool(sim.choose_doctrine("tight_weld")).is_false()
	assert_float(sim.mods.mul("rate.miner")).is_equal_approx(1.6, 0.001)
