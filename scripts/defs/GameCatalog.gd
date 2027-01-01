extends RefCounted
class_name GameCatalog

const VILLAGE_SCENE: PackedScene = preload("res://scenes/settlements/Village.tscn")
const TOWN_SCENE: PackedScene = preload("res://scenes/settlements/Town.tscn")
const CITY_SCENE: PackedScene = preload("res://scenes/settlements/City.tscn")
const IRON_MINE_SCENE: PackedScene = preload("res://scenes/buildings/IronMine.tscn")
const SMELTER_SCENE: PackedScene = preload("res://scenes/buildings/Smelter.tscn")
const BLACKSMITHY_SCENE: PackedScene = preload("res://scenes/buildings/Blacksmithy.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/Barracks.tscn")

var resources: Dictionary = {}
var buildings: Dictionary = {}
var settlements: Dictionary = {}
var factions: Dictionary = {}
var provinces: Dictionary = {}
var cargo_item_ids: Array[StringName] = []
var building_ids: Array[StringName] = []
var settlement_ids: Array[StringName] = []


static func create_prototype() -> GameCatalog:
	var catalog := GameCatalog.new()
	catalog._add_resource(&"iron_ore", "Iron ore", "Iron ore")
	catalog._add_resource(&"iron_ingot", "Iron ingot", "Iron ingots")
	catalog._add_resource(&"iron_kit", "Iron kit", "Iron kits")
	catalog.cargo_item_ids = [&"iron_ore", &"iron_ingot", &"iron_kit"]

	var smelt := ProductionRecipe.new()
	smelt.id = &"smelt_iron"
	smelt.inputs = {&"iron_ore": 5}
	smelt.outputs = {&"iron_ingot": 1}
	smelt.duration_seconds = 5.0
	smelt.workers_required = 1

	var forge := ProductionRecipe.new()
	forge.id = &"forge_iron_kit"
	forge.inputs = {&"iron_ingot": 1}
	forge.outputs = {&"iron_kit": 1}
	forge.duration_seconds = 6.0
	forge.workers_required = 1

	catalog._add_building(
		&"iron_mine",
		"Iron Mine",
		BuildingDefinition.Kind.MINE,
		IRON_MINE_SCENE,
		1,
		8,
		[],
		[&"iron_veins"]
	)
	catalog.buildings[&"iron_mine"].mine_seconds_per_unit = 4.0
	catalog.buildings[&"iron_mine"].mine_output_id = &"iron_ore"

	catalog._add_building(
		&"smelter",
		"Smelter",
		BuildingDefinition.Kind.WORKSHOP,
		SMELTER_SCENE,
		1,
		4,
		[smelt]
	)
	catalog._add_building(
		&"blacksmithy",
		"Blacksmithy",
		BuildingDefinition.Kind.WORKSHOP,
		BLACKSMITHY_SCENE,
		1,
		3,
		[forge]
	)
	var barracks := catalog._add_building(
		&"barracks",
		"Barracks",
		BuildingDefinition.Kind.BARRACKS,
		BARRACKS_SCENE,
		1,
		4
	)
	barracks.training_seconds = 6.0

	catalog.factions[&"christians"] = {
		"id": &"christians",
		"display_name": "Christians",
	}
	catalog.provinces[&"borderlands"] = {
		"id": &"borderlands",
		"display_name": "Borderlands",
		"faction_id": &"christians",
	}

	catalog._add_settlement(
		&"mountain_village",
		"Mountain Village",
		&"village",
		35,
		Vector3(-15.0, 0.0, -7.0),
		VILLAGE_SCENE,
		2,
		[&"iron_veins"]
	)
	catalog._add_settlement(
		&"ironworks_town",
		"Ironworks Town",
		&"town",
		55,
		Vector3(16.0, 0.0, -1.0),
		TOWN_SCENE,
		3
	)
	catalog._add_settlement(
		&"river_village",
		"River Village",
		&"village",
		35,
		Vector3(-14.0, 0.0, 10.0),
		VILLAGE_SCENE,
		2
	)
	catalog._add_settlement(
		&"unused_city",
		"City",
		&"city",
		90,
		Vector3.ZERO,
		CITY_SCENE,
		4
	)
	catalog.settlement_ids = [&"mountain_village", &"ironworks_town", &"river_village"]
	return catalog


func resource_name(resource_id: StringName) -> String:
	var definition: ResourceDefinition = resources.get(resource_id)
	if definition == null:
		return String(resource_id)
	return definition.display_name


func cargo_label(resource_id: StringName) -> String:
	var definition: ResourceDefinition = resources.get(resource_id)
	if definition == null:
		return String(resource_id)
	return definition.cargo_label if definition.cargo_label != "" else definition.display_name


func building_name(building_id: StringName) -> String:
	var definition: BuildingDefinition = buildings.get(building_id)
	if definition == null:
		return String(building_id)
	return definition.display_name


func settlement_definition(settlement_id: StringName) -> SettlementDefinition:
	return settlements.get(settlement_id) as SettlementDefinition


func building_definition(building_id: StringName) -> BuildingDefinition:
	return buildings.get(building_id) as BuildingDefinition


func _add_resource(resource_id: StringName, display_name: String, cargo_label: String) -> void:
	var definition := ResourceDefinition.new()
	definition.id = resource_id
	definition.display_name = display_name
	definition.cargo_label = cargo_label
	resources[resource_id] = definition


func _add_building(
	building_id: StringName,
	display_name: String,
	kind: BuildingDefinition.Kind,
	visual_scene: PackedScene,
	workers_required: int,
	max_workers: int,
	recipes: Array[ProductionRecipe] = [],
	required_features: Array[StringName] = []
) -> BuildingDefinition:
	if recipes.is_empty():
		recipes = []
	if required_features.is_empty():
		required_features = []
	var definition := BuildingDefinition.new()
	definition.id = building_id
	definition.display_name = display_name
	definition.kind = kind
	definition.visual_scene = visual_scene
	definition.construction_workers = 2
	definition.construction_seconds = 8.0
	definition.workers_required = workers_required
	definition.max_workers = max_workers
	definition.recipes = recipes
	definition.required_features = required_features
	buildings[building_id] = definition
	building_ids.append(building_id)
	return definition


func _add_settlement(
	settlement_id: StringName,
	display_name: String,
	settlement_type: StringName,
	starting_population: int,
	position: Vector3,
	visual_scene: PackedScene,
	building_slots: int,
	location_features: Array[StringName] = []
) -> void:
	var definition := SettlementDefinition.new()
	definition.id = settlement_id
	definition.display_name = display_name
	definition.settlement_type = settlement_type
	definition.starting_population = starting_population
	definition.position = position
	definition.visual_scene = visual_scene
	definition.building_slots = building_slots
	definition.location_features = location_features
	settlements[settlement_id] = definition
