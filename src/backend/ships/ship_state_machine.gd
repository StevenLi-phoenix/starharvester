class_name ShipStateMachine
extends RefCounted

enum State {
	IDLE,
	EN_ROUTE,
	LOADING,
	UNLOADING,
	DOCKING_REPAIR,
	DRIFTING,
	RESCUED,
}

const VALID_TRANSITIONS := {
	State.IDLE: [State.EN_ROUTE],
	State.EN_ROUTE: [State.LOADING, State.UNLOADING, State.DOCKING_REPAIR, State.DRIFTING],
	State.LOADING: [State.EN_ROUTE, State.IDLE],
	State.UNLOADING: [State.IDLE, State.EN_ROUTE],
	State.DOCKING_REPAIR: [State.IDLE],
	State.DRIFTING: [State.RESCUED],
	State.RESCUED: [State.DOCKING_REPAIR],
}

var current_state: State = State.IDLE
var state_entered_at: float = 0.0

signal state_changed(old_state: State, new_state: State)


func transition(new_state: State, game_time: float = 0.0) -> bool:
	var allowed: Array = VALID_TRANSITIONS.get(current_state, [])
	if new_state not in allowed:
		return false
	var old := current_state
	current_state = new_state
	state_entered_at = game_time
	state_changed.emit(old, new_state)
	return true


func get_state_name() -> String:
	return State.keys()[current_state]


static func state_from_name(name: String) -> State:
	var idx := State.keys().find(name)
	if idx < 0:
		return State.IDLE
	return idx as State
