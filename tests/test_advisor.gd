extends GdUnitTestSuite
## The advice is always an order that can be given right now.


func test_advice_is_sound_all_the_way_through() -> void:
	for seed_value in 3:
		var sim := Sim.new(null, seed_value)
		var bot := Bot.new(sim, "normal", seed_value)
		var advisor := Advisor.new(sim)
		var silent := 0
		for minute in 100:
			for i in 60:
				bot.think()
				sim.advance(1.0)
			var advice := advisor.advise()
			# While something is being built, watching it is the right thing to do.
			silent += 1 if advice.is_empty() and sim.queue.entries.is_empty() else 0
			assert_str(_objection(sim, advice)).is_empty()
		assert_int(silent).override_failure_message("seed %d: nothing on order and no advice in %d of 100 minutes" % [seed_value, silent]).is_less(15)
		bot.release()
		sim.dispose()


func test_following_advice_alone_plays_the_opening() -> void:
	var sim := Sim.new()
	var advisor := Advisor.new(sim)
	while sim.time() < 3600.0 and sim.goals.active().id != "doctrine1":
		_obey(sim, advisor.advise())
		sim.advance(2.0)
	assert_str(sim.goals.active().id).is_equal("doctrine1")
	assert_float(sim.time()).is_less(1500.0)
	sim.dispose()


## Whoever only ever does what the hand shows must not get stuck for good.
func test_following_advice_alone_finishes_the_game() -> void:
	var sim := Sim.new(null, 3)
	var advisor := Advisor.new(sim)
	var bot := Bot.new(sim, "normal", 3)
	while sim.time() < 6.0 * 3600.0 and not sim.dyson.is_complete():
		var advice := advisor.advise()
		if advice.get("do", "") == "doctrine":
			bot._pick_doctrine()
		_obey(sim, advice)
		sim.advance(5.0)
	assert_bool(sim.dyson.is_complete()).is_true()
	bot.release()
	sim.dispose()


## Counts how often the hand asks for power within one question.
class PowerAsker extends Advisor:
	var asked := 0

	func _power(world: int) -> Dictionary:
		asked += 1
		# Far beyond any honest answer; stop before the stack does.
		return super(world) if asked < 50 else {}


## The only lab lacks power, and the power would come from what it researches.
func test_labs_without_power_for_solar_power_are_no_endless_question() -> void:
	var sim := Sim.new(null, 3)
	var bot := Bot.new(sim, "expert", 3 * 7919)
	var advisor := PowerAsker.new(sim)
	var most := 0
	while sim.time() < 180.0:
		bot.think()
		sim.advance(1.0)
		advisor.asked = 0
		assert_str(_objection(sim, advisor.advise())).is_empty()
		most = maxi(most, advisor.asked)
	# Once for the lab, once more to find that this leads back to it.
	assert_int(most).is_equal(2)
	bot.release()
	sim.dispose()


func _obey(sim: Sim, advice: Dictionary) -> void:
	match advice.get("do", ""):
		"tap":
			sim.tap(advice["world"], advice["slot"])
		"build":
			sim.build(advice["world"], advice["slot"], advice["building"], advice["recipe"])
		"upgrade":
			sim.upgrade(advice["world"], advice["slot"])
		"recipe":
			sim.set_recipe(advice["world"], advice["slot"], advice["recipe"])
		"clear":
			sim.demolish(advice["world"], advice["slot"])
		"cancel":
			sim.cancel_blueprint(advice["id"])
		"move":
			sim.move(advice["world"], advice["from"], advice["to"])
		"research":
			sim.research.enqueue(advice["tech"])
		"colonize":
			sim.colonize(advice["world"])
		"lane":
			sim.connect_worlds(advice["from"], advice["to"])
		"ship":
			sim.add_ship(advice["link"])
		"recall":
			sim.remove_ship(advice["link"])


## Why the order could not be carried out, or "".
func _objection(sim: Sim, advice: Dictionary) -> String:
	match advice.get("do", ""):
		"":
			return ""
		"tap":
			return "" if sim.slot_at(advice["world"], advice["slot"]).is_empty() else "vein is taken"
		"build":
			var slot := sim.slot_at(advice["world"], advice["slot"])
			if not slot.is_empty():
				return "slot is taken"
			return "" if sim.is_building_unlocked(advice["building"]) and (advice["recipe"] == "" or sim.is_recipe_unlocked(advice["recipe"])) else "not unlocked: %s" % advice
		"upgrade":
			return "" if not sim.upgrade_cost(advice["world"], advice["slot"]).is_empty() else "cannot upgrade"
		"recipe":
			return "" if sim.is_recipe_unlocked(advice["recipe"]) else "recipe is locked"
		"clear":
			return "" if not sim.slot_at(advice["world"], advice["slot"]).is_empty() else "nothing to clear"
		"cancel":
			return "" if sim.queue.entries.any(func(entry: Blueprint) -> bool: return entry.id == advice["id"]) else "no such blueprint"
		"move":
			return "" if sim.can_move(advice["world"], advice["from"], advice["to"]) else "cannot move"
		"research":
			return "" if sim.research.can_queue(advice["tech"]) else "cannot research %s" % advice["tech"]
		"colonize":
			return "" if sim.can_colonize(advice["world"]) else "cannot settle"
		"lane":
			return "" if sim.fleet.find_link(advice["from"], advice["to"]) < 0 else "lane exists"
		"ship", "recall":
			return "" if advice["link"] < sim.fleet.links.size() else "no such lane"
		"doctrine":
			return "" if not sim.open_doctrine_tiers().is_empty() else "no choice open"
	return "unknown advice %s" % advice


func test_the_only_wire_maker_is_not_cleared_for_room() -> void:
	var sim := Play.rich()
	Play.unlock_all(sim)
	sim.build(Sim.HOME, 1, "smelter", "wire")
	sim.build(Sim.HOME, 3, "smelter", "wire")
	sim.advance(5.0)
	var strong := sim.slot_at(Sim.HOME, 1)
	strong.level = 8
	sim.mark_dirty()
	sim.advance(1.0)
	var advisor := Advisor.new(sim)
	advisor.advise()
	assert_bool(advisor._others_suffice(strong)).is_false()
	assert_bool(advisor._others_suffice(sim.slot_at(Sim.HOME, 3))).is_true()
	sim.dispose()


func test_a_blueprint_that_would_take_ages_is_given_up() -> void:
	var sim := Play.after(2400.0)
	sim.queue.entries.clear()
	for world in sim.worlds:
		for i in world.slots.size():
			if world.colonized and not sim.queue.is_full() and not sim.upgrade_cost(world.index, i).is_empty():
				sim.upgrade(world.index, i)
	assert_bool(sim.queue.is_full()).is_true()
	assert_str(Advisor.new(sim).advise().get("do", "")).is_not_equal("cancel")
	for item: int in sim.queue.entries[1].cost:
		sim.queue.entries[1].cost[item] = 1e7
	var advice := Advisor.new(sim).advise()
	assert_str(advice.get("do", "")).is_equal("cancel")
	assert_int(advice["id"]).is_equal(sim.queue.entries[1].id)
	sim.dispose()


func test_a_level_above_the_cap_leads_to_research() -> void:
	var sim := Play.after(900.0)
	sim.queue.entries.clear()
	sim.research.queue.clear()
	for tech in sim.db.techs:
		if tech.id.begins_with("refit"):
			sim.research.completed.erase(tech.id)
	sim.refresh_unlocks()
	for world in sim.worlds:
		for slot in world.slots:
			slot.level = sim.level_cap() if not slot.is_empty() else slot.level
	var advice := Advisor.new(sim)._for_level(sim.level_cap() + 1)
	assert_str(advice["do"]).is_equal("research")
	assert_str(advice["tech"]).is_equal("refit1")
	sim.dispose()


func test_a_full_research_queue_is_left_alone() -> void:
	var sim := Play.after(900.0)
	sim.queue.entries.clear()
	sim.research.queue.clear()
	for tech in sim.db.techs:
		if tech.id != "deep_space" and sim.research.queue.size() < sim.db.balance.research_queue:
			sim.research.enqueue(tech.id)
	assert_int(sim.research.queue.size()).is_equal(sim.db.balance.research_queue)
	sim.advance(5.0)
	assert_str(Advisor.new(sim)._for_tech("deep_space").get("do", "")).is_not_equal("research")
	sim.dispose()


## A busy lane elsewhere is no reason to point away from the one that is short.
func test_ships_go_to_the_thin_lane_on_the_way_of_the_goods() -> void:
	var sim := Play.after(1500.0)
	Play.unlock_all(sim)
	var ids := ["haven", "pebble", "goliath", "frost"]
	var worlds := ids.map(func(id: String) -> int: return sim.db.world(id).index)
	for world: int in worlds:
		sim.worlds[world].colonized = true
	for pair: Array in [[0, 1], [0, 2], [2, 3]]:
		if sim.fleet.find_link(worlds[pair[0]], worlds[pair[1]]) < 0:
			sim.fleet.add_link(worlds[pair[0]], worlds[pair[1]])
	var near := sim.fleet.find_link(worlds[0], worlds[1])
	var middle := sim.fleet.find_link(worlds[0], worlds[2])
	var far := sim.fleet.find_link(worlds[2], worlds[3])
	assert_array(sim.fleet.route(worlds[3], worlds[0])).is_equal(PackedInt32Array([far, middle]))
	for i in 3:
		sim.fleet.add_ship(Sim.HOME, middle)
	for i in 1:
		sim.fleet.add_ship(Sim.HOME, far)
	# Nobody can be spared elsewhere.
	for link in sim.fleet.links:
		link.fill = 0.9
	sim.fleet.links[near].backlog = 20.0
	sim.fleet.links[middle].backlog = 6.0
	sim.fleet.links[far].backlog = 4.0
	for item in sim.db.items:
		sim.economy.refund(item.index, 5000.0)
	var advice := Advisor.new(sim)._more_ships(worlds[3], worlds[0])
	assert_int(advice.get("link", -1)).is_equal(far)
	sim.dispose()


## Three orders that all wait for what nobody makes used to close the tray for good.
func test_a_tray_full_of_hopeless_ships_is_cleared() -> void:
	var sim := Play.after(1500.0)
	sim.queue.entries.clear()
	var motor := sim.db.item("motor").index
	for world in sim.worlds:
		for i in world.slots.size():
			if world.slots[i].recipe == "motor":
				sim.demolish(world.index, i)
		sim.economy.take(world.index, motor, 1e9)
	sim.advance(5.0)
	while not sim.queue.is_full():
		assert_bool(sim.add_ship(0)).is_true()
	# What was made a minute ago still shows in the average.
	sim.economy.flow[motor] = 0.0
	var advice := Advisor.new(sim).advise()
	assert_str(advice.get("do", "")).is_equal("cancel")
	_obey(sim, advice)
	assert_bool(sim.queue.is_full()).is_false()
	# Nor does it send the player round in circles.
	var asked := {}
	for i in 120:
		advice = Advisor.new(sim).advise()
		asked[advice.get("do", "")] = asked.get(advice.get("do", ""), 0) + 1
		_obey(sim, advice)
		sim.advance(5.0)
	assert_int(asked.get("cancel", 0)).override_failure_message(str(asked)).is_less(6)
	assert_float(sim.economy.flow[motor]).override_failure_message(str(asked)).is_greater(0.0)
	sim.dispose()


## A ship costs motors, motors need plates, and the plates wait for a ship.
func test_a_lane_without_ships_gets_one_from_another() -> void:
	var sim := Play.after(1500.0)
	sim.queue.entries.clear()
	var motor := sim.db.item("motor").index
	for world in sim.worlds:
		for i in world.slots.size():
			if world.slots[i].recipe == "motor":
				sim.demolish(world.index, i)
		sim.economy.take(world.index, motor, 1e9)
	sim.advance(5.0)
	var empty := 1
	for ship in sim.fleet.ships:
		ship.link = 0
	assert_int(sim.fleet.ships_on(0)).is_greater(1)
	sim.economy.flow[motor] = 0.0
	assert_dict(Advisor.new(sim)._order_ship(empty)).is_equal({"do": "recall", "link": 0})
	sim.dispose()
