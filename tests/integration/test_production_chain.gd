class_name TestProductionChain
extends GdUnitTestSuite


func test_iron_ore_to_plate_chain() -> void:
	var rm := ResourceManager.new()
	rm.init_resource(&"iron_ore", 1000.0, 500.0)
	rm.init_resource(&"iron_plate", 1000.0, 0.0)

	var recipe := Recipe.new()
	recipe.inputs = {&"iron_ore": 2.0}
	recipe.outputs = {&"iron_plate": 1.0}
	recipe.cycle_time = 3.0

	# Simulate 10 cycles
	for cycle in 10:
		if rm.can_afford(recipe.inputs):
			rm.deduct(recipe.inputs)
			for res_id in recipe.outputs:
				rm.add(res_id, recipe.outputs[res_id])

	assert_float(rm.get_stockpile(&"iron_ore")).is_equal(480.0)
	assert_float(rm.get_stockpile(&"iron_plate")).is_equal(10.0)


func test_full_chain_mining_to_circuit() -> void:
	var rm := ResourceManager.new()
	rm.init_resource(&"iron_ore", 1000.0, 1000.0)
	rm.init_resource(&"copper_ore", 1000.0, 1000.0)
	rm.init_resource(&"silicon", 1000.0, 1000.0)
	rm.init_resource(&"iron_plate", 1000.0, 0.0)
	rm.init_resource(&"copper_wire", 1000.0, 0.0)
	rm.init_resource(&"silicon_wafer", 1000.0, 0.0)
	rm.init_resource(&"circuit_board", 1000.0, 0.0)

	# Stage 1: Smelt 50 cycles each
	for i in 50:
		if rm.can_afford({&"iron_ore": 2.0}):
			rm.deduct({&"iron_ore": 2.0})
			rm.add(&"iron_plate", 1.0)
		if rm.can_afford({&"copper_ore": 2.0}):
			rm.deduct({&"copper_ore": 2.0})
			rm.add(&"copper_wire", 1.0)
		if rm.can_afford({&"silicon": 3.0}):
			rm.deduct({&"silicon": 3.0})
			rm.add(&"silicon_wafer", 1.0)

	# Stage 2: Assemble circuits
	var circuits_made := 0
	for i in 100:
		if rm.can_afford({&"copper_wire": 2.0, &"silicon_wafer": 1.0}):
			rm.deduct({&"copper_wire": 2.0, &"silicon_wafer": 1.0})
			rm.add(&"circuit_board", 1.0)
			circuits_made += 1

	assert_int(circuits_made).is_greater(0)
	assert_float(rm.get_stockpile(&"circuit_board")).is_equal(float(circuits_made))


func test_resource_conservation() -> void:
	var rm := ResourceManager.new()
	rm.init_resource(&"a", 10000.0, 1000.0)
	rm.init_resource(&"b", 10000.0, 0.0)

	var total_before := rm.get_stockpile(&"a") + rm.get_stockpile(&"b")

	# Recipe: 2 a -> 1 b (lossy, but total tracked)
	for i in 100:
		if rm.can_afford({&"a": 2.0}):
			rm.deduct({&"a": 2.0})
			rm.add(&"b", 1.0)

	# Verify inputs consumed = outputs produced * ratio
	var a_consumed := 1000.0 - rm.get_stockpile(&"a")
	var b_produced := rm.get_stockpile(&"b")
	assert_float(a_consumed).is_equal(b_produced * 2.0)
