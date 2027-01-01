extends Node3D
class_name Settlement

const CARAVAN_SCENE: PackedScene = preload("res://scenes/units/Caravan.tscn")
const MILITIA_SCENE: PackedScene = preload("res://scenes/units/Militia.tscn")
const CARAVAN_TRADERS_REQUIRED := 1
const CARAVAN_GUARDS_REQUIRED := 0

signal state_changed

@export var display_name: String = "Settlement"
@export_enum("Village", "Town", "City") var settlement_type: String = "Village"
@export_range(1, 500) var population: int = 40
@export var location_features: Array[StringName] = []
@export_range(1, 10) var construction_workers_required := 2
@export_range(1.0, 120.0) var construction_duration_seconds := 8.0


class ConstructionJob:
	extends RefCounted

	var building_type: StringName
	var scene: PackedScene
	var workers: int
	var time_left: float

var inventory: Dictionary = {
	&"iron_ore": 0,
	&"iron_ingot": 0,
	&"iron_kit": 0,
}
var militia: int = 0
var soldiers: int = 0
var buildings: Array[Building] = []
var building_slots: Array[Dictionary] = []
var available_caravans: Array[Caravan] = []
var militia_units: Array[Militia] = []
var soldier_units: Array[Soldier] = []
var reserved_construction_workers := 0
var traders_away := 0
var guards_away := 0

var building_limit: int:
	get:
		match settlement_type:
			"Village":
				return 2
			"Town":
				return 3
			"City":
				return 4
		return 0


func _ready() -> void:
	for _slot_index in range(building_limit):
		building_slots.append({"building": null, "project": null})


func _process(delta: float) -> void:
	for slot_index in range(building_slots.size()):
		var slot: Dictionary = building_slots[slot_index]
		var project: ConstructionJob = slot["project"]
		if project == null:
			continue
		project.time_left = maxf(0.0, project.time_left - delta)
		if project.time_left > 0.0:
			continue
		var building := project.scene.instantiate() as Building
		if building == null:
			push_error("Construction scene for %s is not a Building." % project.building_type)
			_release_construction_workers(slot, project)
			continue
		slot["project"] = null
		_release_construction_workers(slot, project)
		if not add_building(building, slot_index):
			push_error("Could not place completed %s in slot %d." % [project.building_type, slot_index + 1])
			building.free()


func add_building(building: Building, slot_index: int) -> bool:
	if building == null or slot_index < 0 or slot_index >= building_slots.size():
		return false
	var slot: Dictionary = building_slots[slot_index]
	if slot["building"] != null or slot["project"] != null:
		return false
	buildings.append(building)
	slot["building"] = building
	building.settlement = self
	building.position = _building_slot_position(slot_index)
	add_child(building)
	state_changed.emit()
	return true


func can_build(building_type: StringName) -> bool:
	match building_type:
		&"iron_mine":
			return location_features.has(&"iron_veins")
		&"smelter", &"blacksmithy", &"barracks":
			return true
		_:
			return false


func begin_building_construction(
	slot_index: int,
	building_type: StringName,
	scene: PackedScene,
	worker_count: int = -1,
	duration_seconds: float = -1.0
) -> bool:
	if slot_index < 0 or slot_index >= building_slots.size() or scene == null:
		return false
	if not can_build(building_type):
		return false
	var slot: Dictionary = building_slots[slot_index]
	if slot["building"] != null or slot["project"] != null:
		return false
	var workers := construction_workers_required if worker_count < 0 else worker_count
	var duration := construction_duration_seconds if duration_seconds < 0.0 else duration_seconds
	if workers <= 0 or duration <= 0.0 or available_population() < workers:
		return false
	var project := ConstructionJob.new()
	project.building_type = building_type
	project.scene = scene
	project.workers = workers
	project.time_left = duration
	slot["project"] = project
	reserved_construction_workers += workers
	state_changed.emit()
	return true


func cancel_building_construction(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= building_slots.size():
		return false
	var slot: Dictionary = building_slots[slot_index]
	var project: ConstructionJob = slot["project"]
	if project == null:
		return false
	_release_construction_workers(slot, project)
	return true


func demolish_building(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= building_slots.size():
		return false
	var slot: Dictionary = building_slots[slot_index]
	var building := slot["building"] as Building
	if building == null:
		return false
	building.abort_work()
	building.assigned_workers = 0
	buildings.erase(building)
	slot["building"] = null
	building.queue_free()
	state_changed.emit()
	return true


func assign_worker_to_slot(slot_index: int) -> bool:
	var building := slot_building(slot_index)
	if building == null:
		return false
	if building.assigned_workers >= building.max_workers:
		return false
	if available_population() <= 0:
		return false
	building.assigned_workers += 1
	state_changed.emit()
	return true


func remove_worker_from_slot(slot_index: int) -> bool:
	var building := slot_building(slot_index)
	if building == null or building.assigned_workers <= 0:
		return false
	building.assigned_workers -= 1
	state_changed.emit()
	return true


func slot_building(slot_index: int) -> Building:
	if slot_index < 0 or slot_index >= building_slots.size():
		return null
	return building_slots[slot_index]["building"] as Building


func construction_status(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= building_slots.size():
		return "Invalid slot"
	var slot: Dictionary = building_slots[slot_index]
	var building := slot["building"] as Building
	if building != null:
		return building.work_status()
	var project: ConstructionJob = slot["project"]
	if project != null:
		return "Building %s • %d workers • %.1fs" % [
			_building_type_name(project.building_type),
			project.workers,
			project.time_left,
		]
	return "Empty"


func deploy_caravan(
	destination: Settlement,
	item_id: StringName,
	quantity: int,
	world_parent: Node,
	travel_seconds: float = 6.0
) -> Caravan:
	if destination == null or destination == self or quantity <= 0 or world_parent == null:
		return null
	if not has_items({item_id: quantity}):
		return null
	var crew_needed := CARAVAN_TRADERS_REQUIRED + CARAVAN_GUARDS_REQUIRED
	if available_population() < crew_needed:
		return null

	var caravan: Caravan
	var is_new := available_caravans.is_empty()
	if is_new:
		caravan = CARAVAN_SCENE.instantiate() as Caravan
		if caravan == null:
			return null
		caravan.name = "Caravan %02d" % (get_tree().get_nodes_in_group("caravan_units").size() + 1)
	else:
		caravan = available_caravans.pop_back()

	if not consume_items({item_id: quantity}):
		if is_new:
			caravan.free()
		else:
			available_caravans.append(caravan)
		return null

	traders_away += CARAVAN_TRADERS_REQUIRED
	guards_away += CARAVAN_GUARDS_REQUIRED

	if caravan.get_parent() == null:
		world_parent.add_child(caravan)
	elif caravan.get_parent() != world_parent:
		caravan.reparent(world_parent, true)
	if not caravan.begin_trip(
		self,
		destination,
		item_id,
		quantity,
		travel_seconds,
		CARAVAN_TRADERS_REQUIRED,
		CARAVAN_GUARDS_REQUIRED
	):
		add_item(item_id, quantity)
		traders_away = maxi(0, traders_away - CARAVAN_TRADERS_REQUIRED)
		guards_away = maxi(0, guards_away - CARAVAN_GUARDS_REQUIRED)
		if is_new:
			caravan.queue_free()
		else:
			receive_caravan(caravan)
		return null
	state_changed.emit()
	return caravan


func complete_outbound_crew(trader_count: int, guard_count: int = 0) -> void:
	traders_away = maxi(0, traders_away - trader_count)
	guards_away = maxi(0, guards_away - guard_count)
	population = maxi(0, population - trader_count - guard_count)
	state_changed.emit()


func receive_immigrant_crew(trader_count: int, guard_count: int = 0) -> void:
	population += trader_count + guard_count
	state_changed.emit()


func receive_caravan(caravan: Caravan) -> void:
	if (
		caravan == null
		or caravan.is_in_transit
		or caravan.current_settlement != self
		or available_caravans.has(caravan)
	):
		return
	available_caravans.append(caravan)
	caravan.reparent(self, true)
	var index := available_caravans.size() - 1
	caravan.position = Vector3(
		2.5 + float(index % 3) * 1.1,
		0.8,
		2.5 + float(int(index / 3)) * 1.0
	)
	state_changed.emit()


func assigned_building_workers() -> int:
	var total := 0
	for building in buildings:
		total += building.assigned_workers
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


func add_item(item_id: StringName, quantity: int) -> void:
	if quantity <= 0:
		return
	inventory[item_id] = int(inventory.get(item_id, 0)) + quantity
	state_changed.emit()


func has_items(items: Dictionary) -> bool:
	for item_id in items:
		if int(inventory.get(item_id, 0)) < int(items[item_id]):
			return false
	return true


func consume_items(items: Dictionary) -> bool:
	if not has_items(items):
		return false
	for item_id in items:
		inventory[item_id] = int(inventory.get(item_id, 0)) - int(items[item_id])
	state_changed.emit()
	return true


func raise_militia() -> bool:
	const POPULATION_PER_MILITIA := 5
	if available_population() < POPULATION_PER_MILITIA:
		return false
	population -= POPULATION_PER_MILITIA
	militia += 1
	var unit := MILITIA_SCENE.instantiate() as Militia
	unit.name = "Militia %02d" % militia_units.size()
	militia_units.append(unit)
	add_child(unit)
	unit.position = Vector3(float((militia_units.size() - 1) % 4) * 0.7 - 1.0, 0.85, 2.5 + float((militia_units.size() - 1) / 4) * 0.8)
	state_changed.emit()
	return true


func return_militia(count: int = 1) -> bool:
	if count <= 0 or militia < count:
		return false
	militia -= count
	population += count * 5
	for _index in range(count):
		var unit: Militia = militia_units.pop_back()
		if unit != null:
			unit.queue_free()
	state_changed.emit()
	return true


func _release_construction_workers(slot: Dictionary, project: ConstructionJob) -> void:
	reserved_construction_workers = maxi(0, reserved_construction_workers - project.workers)
	slot["project"] = null
	state_changed.emit()


func _building_slot_position(slot_index: int) -> Vector3:
	var column := slot_index % 2
	var row := int(slot_index / 2)
	return Vector3(-3.2 + float(column) * 6.4, 0.0, -2.5 + float(row) * 5.0)


func _building_type_name(building_type: StringName) -> String:
	match building_type:
		&"iron_mine":
			return "Iron Mine"
		&"smelter":
			return "Smelter"
		&"blacksmithy":
			return "Blacksmithy"
		&"barracks":
			return "Barracks"
		_:
			return String(building_type)
