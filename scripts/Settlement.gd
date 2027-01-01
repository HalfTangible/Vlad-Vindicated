extends Node3D
class_name Settlement

const CARAVAN_SCENE: PackedScene = preload("res://scenes/units/Caravan.tscn")
const MILITIA_SCENE: PackedScene = preload("res://scenes/units/Militia.tscn")

signal state_changed

@export var display_name: String = "Settlement"
@export_enum("Village", "Town") var settlement_type: String = "Village"
@export_range(1, 20) var building_limit: int = 1
@export_range(1, 500) var population: int = 40

var inventory: Dictionary = {
	&"iron_ore": 0,
	&"iron_ingot": 0,
	&"iron_kit": 0,
}
var miners: int = 0
var militia: int = 0
var soldiers: int = 0
var buildings: Array[Building] = []
var available_caravans: Array[Caravan] = []
var militia_units: Array[Militia] = []
var soldier_units: Array[Soldier] = []


func add_building(building: Building) -> bool:
	if buildings.size() >= building_limit:
		return false
	buildings.append(building)
	building.settlement = self
	building.position = Vector3(0.0, 0.0, 0.0)
	add_child(building)
	return true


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

	if caravan.get_parent() == null:
		world_parent.add_child(caravan)
	elif caravan.get_parent() != world_parent:
		caravan.reparent(world_parent, true)
	if not caravan.begin_trip(self, destination, item_id, quantity, travel_seconds):
		add_item(item_id, quantity)
		if is_new:
			caravan.queue_free()
		else:
			receive_caravan(caravan)
		return null
	state_changed.emit()
	return caravan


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


func available_population() -> int:
	return population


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
	if population < POPULATION_PER_MILITIA:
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


func return_miner() -> bool:
	if miners <= 0:
		return false
	miners -= 1
	population += 1
	state_changed.emit()
	return true


func recruit_miner() -> bool:
	if population <= 0:
		return false
	population -= 1
	miners += 1
	state_changed.emit()
	return true
