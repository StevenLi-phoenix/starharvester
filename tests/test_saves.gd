extends GdUnitTestSuite

const FOLDER := "user://test_saves"

var store: SaveStore


func before_test() -> void:
	_wipe()
	store = SaveStore.new(FOLDER)


func after_test() -> void:
	_wipe()


func _wipe() -> void:
	for folder: String in [FOLDER + "/archive", FOLDER]:
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder + "/" + file)
			DirAccess.remove_absolute(folder)


func test_round_trip_is_exact(seconds: float, test_parameters := [[0.0], [240.0], [1500.0], [4500.0]]) -> void:
	var sim := Play.after(seconds)
	assert_int(store.save(sim, 1000.0)).is_equal(OK)
	var loaded := store.load_latest()
	assert_float(loaded["saved_at"]).is_equal(1000.0)
	var copy: Sim = loaded["sim"]
	assert_str(Play.difference(sim, copy)).is_empty()
	sim.advance(120.0)
	copy.advance(120.0)
	assert_str(Play.difference(sim, copy)).is_empty()
	sim.dispose()
	copy.dispose()


func test_loading_during_an_alignment_is_not_another_one() -> void:
	var sim := Play.after(1500.0)
	while sim.events.aligned_worlds.is_empty() and sim.time() < 6000.0:
		sim.advance(1.0)
	assert_array(sim.events.aligned_worlds).is_not_empty()
	sim.surge.charges = 0
	var copy := Play.copy_of(sim)
	sim.advance(2.0)
	copy.advance(2.0)
	assert_int(copy.surge.charges).is_equal(sim.surge.charges)
	assert_int(copy.stats["alignments"]).is_equal(sim.stats["alignments"])
	assert_str(Play.difference(sim, copy)).is_empty()
	sim.dispose()
	copy.dispose()


func test_loading_as_a_surge_runs_out_keeps_its_last_moments() -> void:
	var sim := Play.after(1500.0)
	sim.advance_ticks(1)
	sim.surge.charges = 1
	assert_bool(sim.use_surge(Sim.HOME)).is_true()
	# Past its end, but the settlement that takes it off is still to come.
	sim.advance_ticks(sim.worlds[Sim.HOME].surge_until + 1 - sim.tick)
	assert_int(sim.tick % Sim.SETTLE).is_not_equal(0)
	var copy := Play.copy_of(sim)
	sim.advance_ticks(1)
	copy.advance_ticks(1)
	assert_array(copy.economy.native.get_stocks()).is_equal(sim.economy.native.get_stocks())
	sim.dispose()
	copy.dispose()


func test_loading_between_settlements_keeps_the_power() -> void:
	var sim := Play.rich(100.0)
	Play.unlock_all(sim)
	var slot := sim.slot_at(Sim.HOME, 1)
	slot.building = "reactor"
	slot.recipe = "burn"
	slot.level = 1
	sim.mark_dirty()
	# The reactor is still running up, so every tick changes what it gives.
	sim.advance_ticks(Sim.SETTLE + 2)
	var copy := Play.copy_of(sim)
	assert_array(copy.economy.power_supply).is_equal(sim.economy.power_supply)
	sim.dispose()
	copy.dispose()


## Written by 0.2.0-alpha.3, which did not tell that an alignment was running.
func test_old_save_during_an_alignment_gives_no_other_surge() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/alpha3_during_alignment.json"))
	var sim := SaveCodec.decode(data)
	assert_array(sim.events.aligned_worlds).is_not_empty()
	sim.surge.charges = 0
	sim.advance(2.0)
	assert_array(sim.events.aligned_worlds).is_not_empty()
	assert_int(sim.surge.charges).is_equal(0)
	assert_int(sim.stats["alignments"]).is_equal(int(data["stats"]["alignments"]))
	sim.dispose()


func test_old_save_before_an_alignment_still_gets_its_surge() -> void:
	var sim := Play.after(1500.0)
	while not sim.events.aligned_worlds.is_empty() or sim.events.next_alignment() < 0.0 or sim.events.next_alignment() > 2.0:
		sim.advance(0.5)
	var data := SaveCodec.encode(sim)
	for id: String in data["worlds"]:
		data["worlds"][id].erase("aligned")
	var copy := SaveCodec.decode(JSON.parse_string(JSON.stringify(data, "", true, true)))
	assert_array(copy.events.aligned_worlds).is_empty()
	copy.surge.charges = 0
	copy.advance(4.0)
	assert_int(copy.surge.charges).is_equal(1)
	assert_int(copy.stats["alignments"]).is_equal(sim.stats.get("alignments", 0) + 1)
	sim.dispose()
	copy.dispose()


func test_damaged_file_falls_back_to_the_one_before() -> void:
	var sim := Play.after(60.0)
	store.save(sim, 1.0)
	sim.advance(10.0)
	store.save(sim, 2.0)
	var file := FileAccess.open(store.path(0), FileAccess.WRITE)
	file.store_string("{\"saved_at\": 2, \"checks")
	file.close()
	assert_float(store.load_latest()["saved_at"]).is_equal(1.0)
	sim.dispose()


func test_tampered_body_is_rejected() -> void:
	var sim := Play.after(30.0)
	store.save(sim, 1.0)
	var text := FileAccess.get_file_as_string(store.path(0)).replace("miner", "mimer")
	var file := FileAccess.open(store.path(0), FileAccess.WRITE)
	file.store_string(text)
	file.close()
	assert_dict(store.load_latest()).is_empty()
	sim.dispose()


func test_unknown_ids_from_other_versions_are_ignored() -> void:
	var sim := Play.after(600.0)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode(sim)))
	data["worlds"]["haven"]["stock"]["unobtainium"] = 5.0
	data["research"]["completed"]["time_travel"] = 1
	data["worlds"]["nowhere"] = {"colonized": true, "slots": [], "stock": {}}
	var copy := SaveCodec.decode(data)
	assert_object(copy).is_not_null()
	copy.advance(30.0)
	copy.dispose()
	sim.dispose()


func test_newer_version_is_refused() -> void:
	var sim := Sim.new()
	var data := SaveCodec.encode(sim)
	data["version"] = SaveCodec.VERSION + 1
	assert_object(SaveCodec.decode(data)).is_null()
	sim.dispose()


func test_archive_moves_the_old_game_aside() -> void:
	var sim := Sim.new()
	store.save(sim, 1.0)
	store.archive("before")
	assert_bool(store.exists()).is_false()
	assert_int(DirAccess.get_files_at(FOLDER + "/archive").size()).is_equal(1)
	sim.dispose()


func test_a_shelved_system_can_be_taken_back() -> void:
	var first := Play.after(400.0)
	var second := Sim.new()
	second.advance(100.0)
	store.save(first, 1.0)
	store.archive("2026-01-01")
	store.save(second, 2.0)
	store.archive("2026-01-01")
	var shelf := store.shelf()
	assert_int(shelf.size()).is_equal(2)
	assert_float(shelf[1]["seconds"]).is_equal_approx(first.time(), 0.01)
	assert_int(shelf[1]["worlds"]).is_equal(first.colony_count())
	store.take_back(shelf[1]["stamp"], "2026-01-02")
	var back: Sim = store.load_latest()["sim"]
	assert_str(Play.fingerprint(back)).is_equal(Play.fingerprint(first))
	assert_int(store.shelf().size()).is_equal(1)
	for sim: Sim in [first, second, back]:
		sim.dispose()


func test_title_demo_loads() -> void:
	var sim := SaveCodec.decode(JSON.parse_string(FileAccess.get_file_as_string("res://data/title_demo.json")))
	assert_object(sim).is_not_null()
	assert_int(sim.dyson.panels).is_greater(5)
	sim.dispose()
