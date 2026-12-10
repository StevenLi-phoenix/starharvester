class_name TestEventSystem
extends GdUnitTestSuite


var _system: EventSystem


func _make_event(id: StringName, cooldown: float = 60.0, duration: float = 10.0, warning: float = 0.0) -> EventDefinition:
	var ev := EventDefinition.new()
	ev.id = id
	ev.display_name = str(id)
	ev.trigger_type = EventDefinition.TriggerType.RANDOM
	ev.trigger_params = {"min_interval": 10.0, "max_interval": 20.0}
	ev.cooldown = cooldown
	ev.duration = duration
	ev.warning_time = warning
	return ev


func before_test() -> void:
	_system = EventSystem.new()
	_system.set_seed(42)


func test_no_events_registered() -> void:
	var triggered := _system.tick(30.0, 30.0)
	assert_array(triggered).has_size(0)


func test_event_respects_cooldown() -> void:
	var ev := _make_event(&"test", 1000.0)
	_system.register_event(ev)

	var any_triggered := false
	for i in 100:
		var result := _system.tick(30.0, float(i) * 30.0)
		if not result.is_empty():
			any_triggered = true
			break

	if any_triggered:
		var triggered_again := false
		for i in 5:
			var result := _system.tick(30.0, 100.0 + float(i) * 30.0)
			if not result.is_empty():
				triggered_again = true
		assert_bool(triggered_again).is_false()


func test_event_with_warning() -> void:
	var ev := _make_event(&"warn_test", 60.0, 10.0, 5.0)
	ev.trigger_type = EventDefinition.TriggerType.PERIODIC
	ev.trigger_params = {"interval": 30.0, "offset": 0.0}
	_system.register_event(ev)

	# First tick: event should be in warning state (not active yet)
	var triggered := _system.tick(30.0, 30.0)
	assert_bool(_system.is_event_active(&"warn_test")).is_false()

	# After warning_time (5s), event should activate
	var triggered2 := _system.tick(6.0, 36.0)
	assert_bool(triggered2.has(&"warn_test")).is_true()
	assert_bool(_system.is_event_active(&"warn_test")).is_true()


func test_active_event_ends_after_duration() -> void:
	var ev := _make_event(&"short", 600.0, 5.0)
	ev.trigger_type = EventDefinition.TriggerType.PERIODIC
	ev.trigger_params = {"interval": 30.0, "offset": 0.0}
	_system.register_event(ev)

	_system.tick(30.0, 30.0)
	assert_bool(_system.is_event_active(&"short")).is_true()

	# Duration is 5s, tick with 10s should end it. Cooldown is 600s so no re-trigger.
	_system.tick(10.0, 40.0)
	assert_bool(_system.is_event_active(&"short")).is_false()


func test_get_active_events() -> void:
	var ev := _make_event(&"active_test", 60.0, 100.0)
	ev.trigger_type = EventDefinition.TriggerType.PERIODIC
	ev.trigger_params = {"interval": 30.0, "offset": 0.0}
	_system.register_event(ev)

	_system.tick(30.0, 30.0)
	var active := _system.get_active_events()
	assert_int(active.size()).is_equal(1)
	assert_str(str(active[0])).is_equal("active_test")
