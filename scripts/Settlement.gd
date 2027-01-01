extends Node3D
class_name Settlement

const MILITIA_SCENE: PackedScene = preload("res://scenes/units/Militia.tscn")
const SOLDIER_SCENE: PackedScene = preload("res://scenes/units/Soldier.tscn")

var campaign: CampaignState
var settlement_id: StringName
var building_views: Dictionary = {}
var militia_views: Array[Militia] = []
var soldier_views: Array[Soldier] = []
var caravan_views: Dictionary = {}


func bind(p_campaign: CampaignState, p_settlement_id: StringName) -> void:
	campaign = p_campaign
	settlement_id = p_settlement_id
	var state := campaign.settlement(settlement_id)
	if state == null:
		return
	name = String(settlement_id)
	position = state.position
	_ensure_click_body()
	sync_from_state()


func sync_from_state() -> void:
	if campaign == null:
		return
	var state := campaign.settlement(settlement_id)
	if state == null:
		return
	position = state.position
	_sync_buildings(state)
	_sync_units(state)
	_sync_parked_caravans(state)


func _sync_buildings(state: SettlementState) -> void:
	var live_slots: Dictionary = {}
	for slot_index in range(state.slots.size()):
		var building := state.slots[slot_index].building
		if building == null:
			continue
		live_slots[slot_index] = true
		var view: Building = building_views.get(slot_index)
		if view == null or view.definition_id != building.definition_id:
			if view != null:
				view.queue_free()
			view = Building.new()
			add_child(view)
			view.bind(settlement_id, slot_index, campaign.catalog.building_definition(building.definition_id))
			view.position = _building_slot_position(slot_index)
			building_views[slot_index] = view
	var stale: Array = []
	for slot_index in building_views:
		if not live_slots.has(slot_index):
			stale.append(slot_index)
	for slot_index in stale:
		var view: Building = building_views[slot_index]
		building_views.erase(slot_index)
		if view != null:
			view.queue_free()


func _sync_units(state: SettlementState) -> void:
	_sync_unit_count(militia_views, state.militia, MILITIA_SCENE, 2.5)
	_sync_unit_count(soldier_views, state.soldiers, SOLDIER_SCENE, 3.5)


func _sync_unit_count(views: Array, desired: int, scene: PackedScene, z_offset: float) -> void:
	while views.size() > desired:
		var unit: Node3D = views.pop_back()
		if unit != null:
			unit.queue_free()
	while views.size() < desired:
		var unit := scene.instantiate() as Node3D
		if unit == null:
			return
		add_child(unit)
		views.append(unit)
	for index in range(views.size()):
		var unit: Node3D = views[index]
		unit.position = Vector3(float(index % 4) * 0.7 - 1.0, 0.85, z_offset + float(index / 4) * 0.8)


func _sync_parked_caravans(state: SettlementState) -> void:
	var live: Dictionary = {}
	for index in range(state.available_caravan_ids.size()):
		var caravan_id: StringName = state.available_caravan_ids[index]
		live[caravan_id] = true
		var view: Caravan = caravan_views.get(caravan_id)
		if view == null:
			view = load("res://scenes/units/Caravan.tscn").instantiate() as Caravan
			add_child(view)
			caravan_views[caravan_id] = view
		view.position = Vector3(
			2.5 + float(index % 3) * 1.1,
			0.8,
			2.5 + float(int(index / 3)) * 1.0
		)
		view.sync_parked()
	var stale: Array = []
	for caravan_id in caravan_views:
		if not live.has(caravan_id):
			stale.append(caravan_id)
	for caravan_id in stale:
		var view: Caravan = caravan_views[caravan_id]
		caravan_views.erase(caravan_id)
		if view != null:
			view.queue_free()


func _ensure_click_body() -> void:
	if get_node_or_null("ClickBody") != null:
		return
	var body := StaticBody3D.new()
	body.name = "ClickBody"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 4.0, 10.0)
	shape.shape = box
	shape.position = Vector3(0.0, 2.0, 0.0)
	body.add_child(shape)
	add_child(body)


func _building_slot_position(slot_index: int) -> Vector3:
	var column := slot_index % 2
	var row := int(slot_index / 2)
	return Vector3(-3.2 + float(column) * 6.4, 0.0, -2.5 + float(row) * 5.0)
