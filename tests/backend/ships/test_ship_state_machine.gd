class_name TestShipStateMachine
extends GdUnitTestSuite


var _sm: ShipStateMachine


func before_test() -> void:
	_sm = ShipStateMachine.new()


func test_initial_state_is_idle() -> void:
	assert_int(_sm.current_state).is_equal(ShipStateMachine.State.IDLE)


func test_valid_transition_idle_to_en_route() -> void:
	var ok := _sm.transition(ShipStateMachine.State.EN_ROUTE, 10.0)
	assert_bool(ok).is_true()
	assert_int(_sm.current_state).is_equal(ShipStateMachine.State.EN_ROUTE)
	assert_float(_sm.state_entered_at).is_equal(10.0)


func test_invalid_transition_idle_to_drifting() -> void:
	var ok := _sm.transition(ShipStateMachine.State.DRIFTING, 10.0)
	assert_bool(ok).is_false()
	assert_int(_sm.current_state).is_equal(ShipStateMachine.State.IDLE)


func test_en_route_to_loading() -> void:
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	var ok := _sm.transition(ShipStateMachine.State.LOADING)
	assert_bool(ok).is_true()


func test_en_route_to_drifting() -> void:
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	var ok := _sm.transition(ShipStateMachine.State.DRIFTING)
	assert_bool(ok).is_true()


func test_drifting_to_rescued() -> void:
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	_sm.transition(ShipStateMachine.State.DRIFTING)
	var ok := _sm.transition(ShipStateMachine.State.RESCUED)
	assert_bool(ok).is_true()


func test_rescued_to_docking_repair() -> void:
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	_sm.transition(ShipStateMachine.State.DRIFTING)
	_sm.transition(ShipStateMachine.State.RESCUED)
	var ok := _sm.transition(ShipStateMachine.State.DOCKING_REPAIR)
	assert_bool(ok).is_true()


func test_docking_repair_to_idle() -> void:
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	_sm.transition(ShipStateMachine.State.DOCKING_REPAIR)
	var ok := _sm.transition(ShipStateMachine.State.IDLE)
	assert_bool(ok).is_true()


func test_full_rescue_chain() -> void:
	assert_bool(_sm.transition(ShipStateMachine.State.EN_ROUTE)).is_true()
	assert_bool(_sm.transition(ShipStateMachine.State.DRIFTING)).is_true()
	assert_bool(_sm.transition(ShipStateMachine.State.RESCUED)).is_true()
	assert_bool(_sm.transition(ShipStateMachine.State.DOCKING_REPAIR)).is_true()
	assert_bool(_sm.transition(ShipStateMachine.State.IDLE)).is_true()


func test_get_state_name() -> void:
	assert_str(_sm.get_state_name()).is_equal("IDLE")
	_sm.transition(ShipStateMachine.State.EN_ROUTE)
	assert_str(_sm.get_state_name()).is_equal("EN_ROUTE")


func test_state_from_name() -> void:
	var state := ShipStateMachine.state_from_name("DRIFTING")
	assert_int(state).is_equal(ShipStateMachine.State.DRIFTING)


func test_invalid_name_defaults_to_idle() -> void:
	var state := ShipStateMachine.state_from_name("INVALID")
	assert_int(state).is_equal(ShipStateMachine.State.IDLE)
