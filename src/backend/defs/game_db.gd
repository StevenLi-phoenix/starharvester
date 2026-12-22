class_name GameDB
extends RefCounted
## Loads every definition from res://data and resolves ids to indices.

const DATA_DIR := "res://data/"

static var _shared: GameDB

var balance: BalanceDef
var items: Array[ItemDef] = []
var recipes: Array[RecipeDef] = []
var buildings: Array[BuildingDef] = []
var worlds: Array[WorldDef] = []
var techs: Array[TechDef] = []
var doctrines: Array[DoctrineDef] = []
var goals: Array[GoalDef] = []

var _items: Dictionary = {}
var _recipes: Dictionary = {}
var _buildings: Dictionary = {}
var _worlds: Dictionary = {}
var _techs: Dictionary = {}
var _doctrines: Dictionary = {}
var _recipes_by_building: Dictionary = {}


static func shared() -> GameDB:
	if _shared == null:
		_shared = GameDB.new()
		_shared.load_all()
	return _shared


func load_all() -> void:
	balance = load(DATA_DIR + "balance.tres")
	items.assign(_entries("items"))
	recipes.assign(_entries("recipes"))
	buildings.assign(_entries("buildings"))
	worlds.assign(_entries("worlds"))
	techs.assign(_entries("techs"))
	doctrines.assign(_entries("doctrines"))
	goals.assign(_entries("goals"))
	link()


func _entries(file: String) -> Array:
	return (load(DATA_DIR + file + ".tres") as Catalog).entries


func link() -> void:
	for i in items.size():
		items[i].index = i
		_items[items[i].id] = items[i]
	for i in worlds.size():
		worlds[i].index = i
		_worlds[worlds[i].id] = worlds[i]
	for building in buildings:
		_buildings[building.id] = building
		_recipes_by_building[building.id] = []
	for recipe in recipes:
		_recipes[recipe.id] = recipe
		recipe.input_items = cost(recipe.inputs)
		recipe.output_items = cost(recipe.outputs)
		_recipes_by_building[recipe.building].append(recipe)
	for tech in techs:
		_techs[tech.id] = tech
		tech.pack_items = PackedInt32Array()
		for pack in tech.packs:
			tech.pack_items.append(item(pack).index)
	for tech in techs:
		tech.needs = tech.prerequisites.duplicate()
		for other in techs:
			for effect: Dictionary in other.effects:
				if effect["op"] == "unlock" and effect["kind"] == "recipe" and tech.packs.has(effect["id"]) and not tech.needs.has(other.id):
					tech.needs.append(other.id)
	for doctrine in doctrines:
		_doctrines[doctrine.id] = doctrine


func item(id: String) -> ItemDef:
	return _items.get(id)


func recipe(id: String) -> RecipeDef:
	return _recipes.get(id)


func building(id: String) -> BuildingDef:
	return _buildings.get(id)


func world(id: String) -> WorldDef:
	return _worlds.get(id)


func tech(id: String) -> TechDef:
	return _techs.get(id)


func doctrine(id: String) -> DoctrineDef:
	return _doctrines.get(id)


func recipes_of(building_id: String) -> Array:
	return _recipes_by_building.get(building_id, [])


## {item id: amount} -> {item index: float}
func cost(by_id: Dictionary) -> Dictionary:
	var result := {}
	for id in by_id:
		assert(_items.has(id), "unknown item %s" % id)
		result[(_items[id] as ItemDef).index] = float(by_id[id])
	return result
