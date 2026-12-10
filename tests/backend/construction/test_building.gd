class_name TestBuilding
extends GdUnitTestSuite


var _building: ConstructionComponents.BuildingData


func before_test() -> void:
	_building = ConstructionComponents.BuildingData.new()
	_building.hull_integrity = 100.0
	_building.max_hull = 100.0
	_building.state = ConstructionComponents.BuildingState.ACTIVE
	_building.efficiency = 1.0


func test_apply_damage() -> void:
	_building.apply_damage(30.0)
	assert_float(_building.hull_integrity).is_equal(70.0)
	assert_int(_building.state).is_equal(ConstructionComponents.BuildingState.ACTIVE)


func test_damage_below_half_sets_damaged() -> void:
	_building.apply_damage(60.0)
	assert_float(_building.hull_integrity).is_equal(40.0)
	assert_int(_building.state).is_equal(ConstructionComponents.BuildingState.DAMAGED)
	assert_float(_building.efficiency).is_equal_approx(0.4, 0.01)


func test_damage_to_zero_destroys() -> void:
	_building.apply_damage(200.0)
	assert_float(_building.hull_integrity).is_equal(0.0)
	assert_int(_building.state).is_equal(ConstructionComponents.BuildingState.DESTROYED)
	assert_float(_building.efficiency).is_equal(0.0)


func test_repair_restores() -> void:
	_building.apply_damage(60.0)
	assert_int(_building.state).is_equal(ConstructionComponents.BuildingState.DAMAGED)

	_building.repair(30.0)
	assert_float(_building.hull_integrity).is_equal(70.0)
	assert_int(_building.state).is_equal(ConstructionComponents.BuildingState.ACTIVE)


func test_repair_capped_at_max() -> void:
	_building.apply_damage(10.0)
	_building.repair(200.0)
	assert_float(_building.hull_integrity).is_equal(100.0)


func test_is_operational() -> void:
	assert_bool(_building.is_operational()).is_true()

	_building.apply_damage(60.0)
	assert_bool(_building.is_operational()).is_true()

	_building.apply_damage(100.0)
	assert_bool(_building.is_operational()).is_false()


func test_constructing_not_operational() -> void:
	_building.state = ConstructionComponents.BuildingState.CONSTRUCTING
	assert_bool(_building.is_operational()).is_false()
