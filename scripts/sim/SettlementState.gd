extends RefCounted
class_name SettlementState

const CARAVAN_TRADERS_REQUIRED := 1
const CARAVAN_GUARDS_REQUIRED := 0
const POPULATION_PER_MILITIA := 5

var id: StringName
var display_name: String
var settlement_type: StringName
var faction_id: StringName
var province_id: StringName
var population: int = 0
var location_features: Array[StringName] = []
var position: Vector3 = Vector3.ZERO
var inventory: Dictionary = {}
var militia: int = 0
var soldiers: int = 0
var slots: Array[SlotState] = []
var available_caravan_ids: Array[StringName] = []
var reserved_construction_workers := 0
var traders_away := 0
var guards_away := 0


func setup_from_definition(definition: SettlementDefinition, catalog: GameCatalog) -> void:
	id = definition.id
	display_name = definition.display_name
	settlement_type = definition.settlement_type
	faction_id = definition.faction_id
	province_id = definition.province_id
	population = definition.starting_population
	location_features = definition.location_features.duplicate()
	position = definition.position
	inventory.clear()
	for resource_id in catalog.resources:
		inventory[resource_id] = 0
	slots.clear()
	for _slot_index in range(definition.building_slots):
		slots.append(SlotState.new())


func building_limit() -> int:
	return slots.size()


func slot_building(slot_index: int) -> BuildingState:
	if slot_index < 0 or slot_index >= slots.size():
		return null
	return slots[slot_index].building


func assigned_building_workers() -> int:
	var total := 0
	for slot in slots:
		if slot.building != null:
			total += slot.building.assigned_workers
	return total


func available_population() -> int:
	return maxi(
		0,
		population
			- reserved_construction_workers
			- assigned_building_workers()
			- traders_away
			- guards_away
	)


func item_count(item_id: StringName) -> int:
	return int(inventory.get(item_id, 0))


func has_items(items: Dictionary) -> bool:
	for item_id in items:
		if item_count(StringName(item_id)) < int(items[item_id]):
			return false
	return true


func add_item(item_id: StringName, quantity: int) -> void:
	if quantity <= 0:
		return
	inventory[item_id] = item_count(item_id) + quantity


func consume_items(items: Dictionary) -> bool:
	if not has_items(items):
		return false
	for item_id in items:
		inventory[StringName(item_id)] = item_count(StringName(item_id)) - int(items[item_id])
	return true


func can_build(building_def: BuildingDefinition) -> bool:
	if building_def == null:
		return false
	for feature in building_def.required_features:
		if not location_features.has(feature):
			return false
	return true


func construction_status(slot_index: int, catalog: GameCatalog) -> String:
	if slot_index < 0 or slot_index >= slots.size():
		return "Invalid slot"
	var slot := slots[slot_index]
	if slot.building != null:
		return slot.building.work_status(catalog)
	if slot.project != null:
		return "Building %s • %d workers • %.1fs" % [
			catalog.building_name(slot.project.building_id),
			slot.project.workers,
			slot.project.time_left,
		]
	return "Empty"


func to_dict() -> Dictionary:
	var feature_ids: Array[String] = []
	for feature in location_features:
		feature_ids.append(String(feature))
	var inventory_data := {}
	for item_id in inventory:
		inventory_data[String(item_id)] = int(inventory[item_id])
	var slot_data: Array = []
	for slot in slots:
		slot_data.append(slot.to_dict())
	var caravan_ids: Array[String] = []
	for caravan_id in available_caravan_ids:
		caravan_ids.append(String(caravan_id))
	return {
		"id": String(id),
		"display_name": display_name,
		"settlement_type": String(settlement_type),
		"faction_id": String(faction_id),
		"province_id": String(province_id),
		"population": population,
		"location_features": feature_ids,
		"position": [position.x, position.y, position.z],
		"inventory": inventory_data,
		"militia": militia,
		"soldiers": soldiers,
		"slots": slot_data,
		"available_caravan_ids": caravan_ids,
		"reserved_construction_workers": reserved_construction_workers,
		"traders_away": traders_away,
		"guards_away": guards_away,
	}


static func from_dict(data: Dictionary) -> SettlementState:
	var settlement := SettlementState.new()
	settlement.id = StringName(str(data.get("id", "")))
	settlement.display_name = str(data.get("display_name", ""))
	settlement.settlement_type = StringName(str(data.get("settlement_type", "village")))
	settlement.faction_id = StringName(str(data.get("faction_id", "")))
	settlement.province_id = StringName(str(data.get("province_id", "")))
	settlement.population = int(data.get("population", 0))
	for feature in data.get("location_features", []):
		settlement.location_features.append(StringName(str(feature)))
	var position_data: Array = data.get("position", [0, 0, 0])
	if position_data.size() >= 3:
		settlement.position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	var inventory_data: Dictionary = data.get("inventory", {})
	for item_id in inventory_data:
		settlement.inventory[StringName(str(item_id))] = int(inventory_data[item_id])
	settlement.militia = int(data.get("militia", 0))
	settlement.soldiers = int(data.get("soldiers", 0))
	for slot_data in data.get("slots", []):
		settlement.slots.append(SlotState.from_dict(slot_data))
	for caravan_id in data.get("available_caravan_ids", []):
		settlement.available_caravan_ids.append(StringName(str(caravan_id)))
	settlement.reserved_construction_workers = int(data.get("reserved_construction_workers", 0))
	settlement.traders_away = int(data.get("traders_away", 0))
	settlement.guards_away = int(data.get("guards_away", 0))
	return settlement
