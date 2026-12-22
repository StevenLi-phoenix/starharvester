extends GdUnitTestSuite
## The balance tables are consistent and every name and picture exists.

var db := GameDB.shared()


func test_recipes_use_known_buildings_and_items() -> void:
	for recipe in db.recipes:
		assert_object(db.building(recipe.building)).is_not_null()
		assert_float(recipe.seconds).is_greater(0.0)


func test_every_product_can_be_made_from_deposits() -> void:
	var known := {}
	for world in db.worlds:
		for id in world.slots:
			if id != "":
				known[db.item(id).index] = true
	for step in db.recipes.size():
		for recipe in db.recipes:
			if recipe.main_output() >= 0 and recipe.input_items.keys().all(func(i: int) -> bool: return known.has(i)):
				known[recipe.main_output()] = true
	assert_int(known.size()).is_equal(db.items.size())


func test_technologies_form_a_reachable_tree() -> void:
	var done := {}
	for step in db.techs.size():
		for tech in db.techs:
			if Array(tech.prerequisites).all(func(id: String) -> bool: return done.has(id)):
				done[tech.id] = true
	assert_int(done.size()).is_equal(db.techs.size())


## Lines run along the child's row, so nothing may stand between it and its parent.
func test_star_chart_lines_stay_clear() -> void:
	var cells := {}
	for tech in db.techs:
		assert_bool(cells.has(tech.chart)).override_failure_message("%s sits on %s" % [tech.id, cells.get(tech.chart, "")]).is_false()
		cells[tech.chart] = tech.id
	for tech in db.techs:
		for id in tech.prerequisites:
			var from := db.tech(id).chart
			assert_float(tech.chart.y).is_greater(from.y)
			for column in range(int(from.y) + 1, int(tech.chart.y)):
				assert_bool(cells.has(Vector2(tech.chart.x, column))).override_failure_message("%s to %s passes %s" % [id, tech.id, cells.get(Vector2(tech.chart.x, column), "")]).is_false()


func test_packs_must_be_makeable_before_they_are_spent() -> void:
	var sim := Sim.new()
	assert_array(Array(db.tech("engines1").needs)).contains(["cargo1", "electronics"])
	for id: String in ["solar", "rocketry", "cargo1"]:
		sim.research.completed[id] = 1
	assert_bool(sim.research.is_available("engines1")).is_false()
	sim.research.completed["electronics"] = 1
	assert_bool(sim.research.is_available("engines1")).is_true()


func test_doctrines_come_in_threes() -> void:
	for tier in 6:
		var count := 0
		for def in db.doctrines:
			if def.tier == tier:
				count += 1
		assert_int(count).is_equal(3)


func test_strings_exist_in_both_languages() -> void:
	var table: Dictionary = (load("res://data/strings.json") as JSON).data
	var keys := []
	for item in db.items:
		keys.append("ITEM_" + item.id)
	for def in db.buildings:
		keys.append("BUILDING_" + def.id)
	for world in db.worlds:
		keys.append("WORLD_" + world.id)
	for tech in db.techs:
		keys.append("TECH_" + tech.id)
	for def in db.doctrines:
		keys.append_array(["DOCTRINE_" + def.id, "DOCTRINE_HINT_" + def.id])
	for key: String in keys:
		assert_bool(table.has(key)).override_failure_message("missing string " + key).is_true()
	for key: String in table:
		for language: String in ["zh", "en"]:
			assert_str(table[key].get(language, "")).override_failure_message("%s lacks %s" % [key, language]).is_not_empty()


func test_fonts_cover_every_string() -> void:
	var table: Dictionary = (load("res://data/strings.json") as JSON).data
	UiTheme.shared()
	for key: String in table:
		for text: String in table[key].values():
			for i in text.length():
				var code := text.unicode_at(i)
				assert_bool(UiTheme.display.has_char(code)).override_failure_message("display font lacks %s in %s" % [text[i], key]).is_true()
				assert_bool(UiTheme.numbers.has_char(code)).override_failure_message("text font lacks %s in %s" % [text[i], key]).is_true()


func test_every_picture_exists() -> void:
	var names := []
	for item in db.items:
		names.append("items/" + item.id)
	for def in db.buildings:
		for tier in 3:
			names.append_array(["buildings/%s_%d" % [def.id, tier], "buildings/%s_%d_lit" % [def.id, tier]])
	for tech in db.techs:
		assert_bool(Art.TECH_ICONS.has(tech.id)).override_failure_message("no icon for " + tech.id).is_true()
		for icon: String in Art.TECH_ICONS.get(tech.id, []):
			if not icon.begins_with("world:") and not icon.begins_with("#"):
				names.append(icon)
	for def in db.doctrines:
		names.append(Art.DOCTRINE_ICONS[def.id])
		assert_bool(DoctrineCard.SCENES.has(def.id)).is_true()
		for stands: String in DoctrineCard.SCENES[def.id].get("stands", []):
			names.append("buildings/" + stands)
	for name: String in names:
		assert_bool(ResourceLoader.exists("res://assets/%s.svg" % name)).override_failure_message("missing picture " + name).is_true()
