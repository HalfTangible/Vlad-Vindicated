extends RefCounted
class_name CampaignState

signal inventory_changed(settlement_id: StringName)
signal population_changed(settlement_id: StringName)
signal construction_started(settlement_id: StringName, slot_index: int)
signal construction_canceled(settlement_id: StringName, slot_index: int)
signal construction_completed(settlement_id: StringName, slot_index: int, building_id: StringName)
signal building_demolished(settlement_id: StringName, slot_index: int)
signal building_staffed(settlement_id: StringName, slot_index: int, assigned_workers: int)
signal training_changed(settlement_id: StringName, slot_index: int)
signal caravan_departed(caravan_id: StringName)
signal caravan_arrived(caravan_id: StringName)
signal clock_changed
signal selection_changed(settlement_id: StringName)
signal campaign_reloaded
signal tick_completed

var catalog: GameCatalog
var clock: SimulationClock
var roads: RoadGraph
var factions: Dictionary = {}
var provinces: Dictionary = {}
var settlements: Dictionary = {}
var caravans: Dictionary = {}
var settlement_ids: Array[StringName] = []
var selected_settlement_id: StringName = &""
var next_caravan_index := 1
var _batching := false
var _dirty_inventory: Dictionary = {}
var _dirty_population: Dictionary = {}
var _pending_events: Array[Dictionary] = []


static func create_prototype() -> CampaignState:
	var campaign := CampaignState.new()
	campaign.catalog = GameCatalog.create_prototype()
	campaign.clock = SimulationClock.new()
	campaign.roads = RoadGraph.create_prototype(campaign.catalog)
	campaign._create_hierarchy()
	campaign.selected_settlement_id = campaign.settlement_ids[0]
	return campaign


func settlement(settlement_id: StringName) -> SettlementState:
	return settlements.get(settlement_id) as SettlementState


func selected_settlement() -> SettlementState:
	return settlement(selected_settlement_id)


func select_settlement(settlement_id: StringName) -> void:
	if not settlements.has(settlement_id) or selected_settlement_id == settlement_id:
		return
	selected_settlement_id = settlement_id
	selection_changed.emit(settlement_id)


func set_paused(paused: bool) -> void:
	clock.set_paused(paused)
	clock_changed.emit()


func set_speed(speed: float) -> void:
	clock.set_speed(speed)
	clock_changed.emit()


func advance(delta: float) -> void:
	var step := clock.advance(delta)
	if step <= 0.0:
		return
	clock_changed.emit()
	_batching = true
	_tick_construction(step)
	_tick_buildings(step)
	_tick_caravans(step)
	_batching = false
	_flush_tick_signals()
	tick_completed.emit()


func compatible_buildings(settlement_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var target := settlement(settlement_id)
	if target == null:
		return result
	for building_id in catalog.building_ids:
		if target.can_build(catalog.building_definition(building_id)):
			result.append(building_id)
	return result


func begin_construction(settlement_id: StringName, slot_index: int, building_id: StringName) -> bool:
	var target := settlement(settlement_id)
	var building_def := catalog.building_definition(building_id)
	if target == null or building_def == null:
		return false
	if slot_index < 0 or slot_index >= target.slots.size():
		return false
	if not target.can_build(building_def):
		return false
	var slot := target.slots[slot_index]
	if not slot.is_empty():
		return false
	if building_def.construction_workers <= 0 or building_def.construction_seconds <= 0.0:
		return false
	if target.available_population() < building_def.construction_workers:
		return false
	if not building_def.construction_cost.is_empty() and not target.consume_items(building_def.construction_cost):
		return false
	var project := ConstructionJob.new()
	project.building_id = building_id
	project.workers = building_def.construction_workers
	project.time_left = building_def.construction_seconds
	slot.project = project
	target.reserved_construction_workers += project.workers
	_emit_population(settlement_id)
	if not building_def.construction_cost.is_empty():
		_emit_inventory(settlement_id)
	construction_started.emit(settlement_id, slot_index)
	return true


func cancel_construction(settlement_id: StringName, slot_index: int) -> bool:
	var target := settlement(settlement_id)
	if target == null or slot_index < 0 or slot_index >= target.slots.size():
		return false
	var slot := target.slots[slot_index]
	if slot.project == null:
		return false
	target.reserved_construction_workers = maxi(0, target.reserved_construction_workers - slot.project.workers)
	slot.project = null
	_emit_population(settlement_id)
	construction_canceled.emit(settlement_id, slot_index)
	return true


func demolish_building(settlement_id: StringName, slot_index: int) -> bool:
	var target := settlement(settlement_id)
	if target == null or slot_index < 0 or slot_index >= target.slots.size():
		return false
	var slot := target.slots[slot_index]
	if slot.building == null:
		return false
	_abort_building_work(target, slot.building)
	slot.building = null
	_emit_population(settlement_id)
	_emit_inventory(settlement_id)
	building_demolished.emit(settlement_id, slot_index)
	return true


func assign_worker(settlement_id: StringName, slot_index: int) -> bool:
	var target := settlement(settlement_id)
	var building := target.slot_building(slot_index) if target != null else null
	var building_def := catalog.building_definition(building.definition_id) if building != null else null
	if target == null or building == null or building_def == null:
		return false
	if building.assigned_workers >= building_def.max_workers:
		return false
	if target.available_population() <= 0:
		return false
	building.assigned_workers += 1
	_emit_population(settlement_id)
	building_staffed.emit(settlement_id, slot_index, building.assigned_workers)
	return true


func remove_worker(settlement_id: StringName, slot_index: int) -> bool:
	var target := settlement(settlement_id)
	var building := target.slot_building(slot_index) if target != null else null
	if target == null or building == null or building.assigned_workers <= 0:
		return false
	building.assigned_workers -= 1
	if building.worker_progress.size() > building.assigned_workers:
		building.worker_progress.resize(building.assigned_workers)
	_emit_population(settlement_id)
	building_staffed.emit(settlement_id, slot_index, building.assigned_workers)
	return true


func raise_militia(settlement_id: StringName) -> bool:
	var target := settlement(settlement_id)
	if target == null or target.available_population() < SettlementState.POPULATION_PER_MILITIA:
		return false
	target.population -= SettlementState.POPULATION_PER_MILITIA
	target.militia += 1
	_emit_population(settlement_id)
	return true


func start_soldier_training(settlement_id: StringName, slot_index: int) -> bool:
	var target := settlement(settlement_id)
	var building := target.slot_building(slot_index) if target != null else null
	var building_def := catalog.building_definition(building.definition_id) if building != null else null
	if target == null or building == null or building_def == null:
		return false
	if building_def.kind != BuildingDefinition.Kind.BARRACKS:
		return false
	if building.training_time_left > 0.0 or target.militia < 1 or not building.can_operate(catalog):
		return false
	if not target.consume_items({&"iron_kit": 1}):
		return false
	target.militia -= 1
	building.training_militia = 1
	building.training_time_left = building_def.training_seconds
	_emit_inventory(settlement_id)
	_emit_population(settlement_id)
	training_changed.emit(settlement_id, slot_index)
	return true


func deploy_caravan(
	source_id: StringName,
	destination_id: StringName,
	item_id: StringName,
	quantity: int
) -> CaravanState:
	var source := settlement(source_id)
	var destination := settlement(destination_id)
	if source == null or destination == null or source == destination or quantity <= 0:
		return null
	if not source.has_items({item_id: quantity}):
		return null
	var crew_needed := SettlementState.CARAVAN_TRADERS_REQUIRED + SettlementState.CARAVAN_GUARDS_REQUIRED
	if source.available_population() < crew_needed:
		return null

	var caravan: CaravanState
	if source.available_caravan_ids.is_empty():
		caravan = CaravanState.new()
		caravan.id = StringName("caravan_%02d" % next_caravan_index)
		caravan.display_name = "Caravan %02d" % next_caravan_index
		next_caravan_index += 1
		caravans[caravan.id] = caravan
	else:
		var caravan_id: StringName = source.available_caravan_ids.pop_back()
		caravan = caravans.get(caravan_id) as CaravanState
		if caravan == null:
			return null

	if not source.consume_items({item_id: quantity}):
		if not source.available_caravan_ids.has(caravan.id) and caravan.current_settlement_id == source_id:
			source.available_caravan_ids.append(caravan.id)
		return null

	source.traders_away += SettlementState.CARAVAN_TRADERS_REQUIRED
	source.guards_away += SettlementState.CARAVAN_GUARDS_REQUIRED
	caravan.source_id = source_id
	caravan.destination_id = destination_id
	caravan.current_settlement_id = &""
	caravan.item_id = item_id
	caravan.cargo_quantity = quantity
	caravan.travel_seconds = roads.travel_seconds(source_id, destination_id)
	caravan.travel_time_left = caravan.travel_seconds
	caravan.is_in_transit = true
	caravan.trader_count = SettlementState.CARAVAN_TRADERS_REQUIRED
	caravan.guard_count = SettlementState.CARAVAN_GUARDS_REQUIRED
	_emit_inventory(source_id)
	_emit_population(source_id)
	caravan_departed.emit(caravan.id)
	return caravan


func caravan_status(caravan: CaravanState) -> String:
	if caravan == null:
		return ""
	if caravan.is_in_transit:
		var source := settlement(caravan.source_id)
		var destination := settlement(caravan.destination_id)
		var crew := "%d trader" % caravan.trader_count
		if caravan.trader_count != 1:
			crew = "%d traders" % caravan.trader_count
		if caravan.guard_count > 0:
			crew += ", %d guards" % caravan.guard_count
		return "%s → %s • %d %s • %s • %.1fs" % [
			source.display_name if source != null else String(caravan.source_id),
			destination.display_name if destination != null else String(caravan.destination_id),
			caravan.cargo_quantity,
			catalog.cargo_label(caravan.item_id).to_lower(),
			crew,
			caravan.travel_time_left,
		]
	var current := settlement(caravan.current_settlement_id)
	if current != null:
		return "Empty at %s" % current.display_name
	return "Not deployed"


func to_dict() -> Dictionary:
	var faction_data: Array = []
	for faction_id in factions:
		faction_data.append((factions[faction_id] as FactionState).to_dict())
	var province_data: Array = []
	for province_id in provinces:
		province_data.append((provinces[province_id] as ProvinceState).to_dict())
	var settlement_data: Array = []
	for settlement_id in settlement_ids:
		settlement_data.append(settlement(settlement_id).to_dict())
	var caravan_data: Array = []
	var caravan_ids := caravans.keys()
	caravan_ids.sort()
	for caravan_id in caravan_ids:
		caravan_data.append((caravans[caravan_id] as CaravanState).to_dict())
	return {
		"version": 1,
		"clock": clock.to_dict(),
		"selected_settlement_id": String(selected_settlement_id),
		"next_caravan_index": next_caravan_index,
		"roads": roads.to_dict(),
		"factions": faction_data,
		"provinces": province_data,
		"settlements": settlement_data,
		"caravans": caravan_data,
	}


func load_from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != 1:
		return false
	clock.from_dict(data.get("clock", {}))
	roads.from_dict(data.get("roads", {}))
	factions.clear()
	provinces.clear()
	settlements.clear()
	caravans.clear()
	settlement_ids.clear()
	for faction_data in data.get("factions", []):
		var faction := FactionState.from_dict(faction_data)
		factions[faction.id] = faction
	for province_data in data.get("provinces", []):
		var province := ProvinceState.from_dict(province_data)
		provinces[province.id] = province
	for settlement_data in data.get("settlements", []):
		var loaded := SettlementState.from_dict(settlement_data)
		settlements[loaded.id] = loaded
		settlement_ids.append(loaded.id)
	for caravan_data in data.get("caravans", []):
		var caravan := CaravanState.from_dict(caravan_data)
		caravans[caravan.id] = caravan
	selected_settlement_id = StringName(str(data.get("selected_settlement_id", "")))
	if not settlements.has(selected_settlement_id) and not settlement_ids.is_empty():
		selected_settlement_id = settlement_ids[0]
	next_caravan_index = int(data.get("next_caravan_index", 1))
	campaign_reloaded.emit()
	selection_changed.emit(selected_settlement_id)
	clock_changed.emit()
	return true


func _create_hierarchy() -> void:
	var faction := FactionState.new()
	faction.id = &"christians"
	faction.display_name = "Christians"
	faction.province_ids = [&"borderlands"]
	factions[faction.id] = faction

	var province := ProvinceState.new()
	province.id = &"borderlands"
	province.display_name = "Borderlands"
	province.faction_id = faction.id
	provinces[province.id] = province

	for settlement_id in catalog.settlement_ids:
		var definition := catalog.settlement_definition(settlement_id)
		var state := SettlementState.new()
		state.setup_from_definition(definition, catalog)
		settlements[settlement_id] = state
		settlement_ids.append(settlement_id)
		province.settlement_ids.append(settlement_id)


func _tick_construction(delta: float) -> void:
	for settlement_id in settlement_ids:
		var target := settlement(settlement_id)
		for slot_index in range(target.slots.size()):
			var slot := target.slots[slot_index]
			if slot.project == null:
				continue
			slot.project.time_left = maxf(0.0, slot.project.time_left - delta)
			if slot.project.time_left > 0.0:
				continue
			_complete_construction(target, slot_index)


func _complete_construction(target: SettlementState, slot_index: int) -> void:
	var slot := target.slots[slot_index]
	var project := slot.project
	if project == null:
		return
	var building_id := project.building_id
	target.reserved_construction_workers = maxi(0, target.reserved_construction_workers - project.workers)
	slot.project = null
	var building := BuildingState.new()
	building.definition_id = building_id
	slot.building = building
	_emit_population(target.id)
	_emit_event("construction_completed", [target.id, slot_index, building_id])


func _tick_buildings(delta: float) -> void:
	for settlement_id in settlement_ids:
		var target := settlement(settlement_id)
		for slot_index in range(target.slots.size()):
			var building := target.slots[slot_index].building
			if building == null:
				continue
			_tick_building(target, slot_index, building, delta)


func _tick_building(target: SettlementState, slot_index: int, building: BuildingState, delta: float) -> void:
	var building_def := catalog.building_definition(building.definition_id)
	if building_def == null:
		return
	match building_def.kind:
		BuildingDefinition.Kind.MINE:
			_tick_mine(target, building, building_def, delta)
		BuildingDefinition.Kind.BARRACKS:
			_tick_workshop(target, building, delta)
			_tick_barracks(target, slot_index, building, delta)
		_:
			_tick_workshop(target, building, delta)


func _tick_mine(target: SettlementState, building: BuildingState, building_def: BuildingDefinition, delta: float) -> void:
	while building.worker_progress.size() < building.assigned_workers:
		building.worker_progress.append(0.0)
	while building.worker_progress.size() > building.assigned_workers:
		building.worker_progress.pop_back()
	if not building.can_operate(catalog):
		return
	var produced := 0
	for worker_index in range(building.worker_progress.size()):
		building.worker_progress[worker_index] += delta
		while building.worker_progress[worker_index] >= building_def.mine_seconds_per_unit:
			building.worker_progress[worker_index] -= building_def.mine_seconds_per_unit
			produced += 1
	if produced > 0:
		target.add_item(building_def.mine_output_id, produced)
		_emit_inventory(target.id)


func _tick_workshop(target: SettlementState, building: BuildingState, delta: float) -> void:
	if not building.can_operate(catalog):
		return
	if building.active_recipe_id == &"":
		_start_next_job(target, building)
		return
	building.production_time_left = maxf(0.0, building.production_time_left - delta * building.work_speed(catalog))
	if building.production_time_left > 0.0:
		return
	var recipe := building.active_recipe(catalog)
	if recipe != null:
		for item_id in recipe.outputs:
			target.add_item(StringName(item_id), int(recipe.outputs[item_id]))
		_emit_inventory(target.id)
	building.active_recipe_id = &""
	building.production_time_left = 0.0


func _start_next_job(target: SettlementState, building: BuildingState) -> void:
	var building_def := catalog.building_definition(building.definition_id)
	if building_def == null or not building.can_operate(catalog):
		return
	for recipe in building_def.recipes:
		if building.assigned_workers < maxi(building_def.workers_required, recipe.workers_required):
			continue
		if target.consume_items(recipe.inputs):
			building.active_recipe_id = recipe.id
			building.production_time_left = recipe.duration_seconds
			_emit_inventory(target.id)
			return


func _tick_barracks(target: SettlementState, slot_index: int, building: BuildingState, delta: float) -> void:
	if building.training_time_left <= 0.0:
		return
	if not building.can_operate(catalog):
		return
	building.training_time_left = maxf(0.0, building.training_time_left - delta * building.work_speed(catalog))
	if building.training_time_left > 0.0:
		return
	target.soldiers += 1
	building.training_militia = 0
	_emit_population(target.id)
	_emit_event("training_changed", [target.id, slot_index])


func _tick_caravans(delta: float) -> void:
	var caravan_ids := caravans.keys()
	caravan_ids.sort()
	for caravan_id in caravan_ids:
		var caravan := caravans[caravan_id] as CaravanState
		if caravan == null or not caravan.is_in_transit:
			continue
		caravan.travel_time_left = maxf(0.0, caravan.travel_time_left - delta)
		if caravan.travel_time_left > 0.0:
			continue
		_arrive_caravan(caravan)


func _arrive_caravan(caravan: CaravanState) -> void:
	var source := settlement(caravan.source_id)
	var destination := settlement(caravan.destination_id)
	if destination == null:
		return
	destination.add_item(caravan.item_id, caravan.cargo_quantity)
	caravan.cargo_quantity = 0
	caravan.is_in_transit = false
	caravan.current_settlement_id = destination.id
	if source != null:
		source.traders_away = maxi(0, source.traders_away - caravan.trader_count)
		source.guards_away = maxi(0, source.guards_away - caravan.guard_count)
		source.population = maxi(0, source.population - caravan.trader_count - caravan.guard_count)
		_emit_population(source.id)
	destination.population += caravan.trader_count + caravan.guard_count
	caravan.trader_count = 0
	caravan.guard_count = 0
	if not destination.available_caravan_ids.has(caravan.id):
		destination.available_caravan_ids.append(caravan.id)
	_emit_inventory(destination.id)
	_emit_population(destination.id)
	_emit_event("caravan_arrived", [caravan.id])


func _abort_building_work(target: SettlementState, building: BuildingState) -> void:
	var recipe := building.active_recipe(catalog)
	if recipe != null:
		for item_id in recipe.inputs:
			target.add_item(StringName(item_id), int(recipe.inputs[item_id]))
	building.active_recipe_id = &""
	building.production_time_left = 0.0
	building.worker_progress.clear()
	if building.training_time_left > 0.0:
		target.add_item(&"iron_kit", 1)
		target.militia += building.training_militia
		building.training_militia = 0
		building.training_time_left = 0.0
	building.assigned_workers = 0


func _emit_inventory(settlement_id: StringName) -> void:
	if _batching:
		_dirty_inventory[settlement_id] = true
		return
	inventory_changed.emit(settlement_id)


func _emit_population(settlement_id: StringName) -> void:
	if _batching:
		_dirty_population[settlement_id] = true
		return
	population_changed.emit(settlement_id)


func _emit_event(event_name: String, args: Array) -> void:
	if _batching:
		_pending_events.append({"name": event_name, "args": args})
		return
	_dispatch_event(event_name, args)


func _dispatch_event(event_name: String, args: Array) -> void:
	match event_name:
		"construction_completed":
			construction_completed.emit(args[0], args[1], args[2])
		"training_changed":
			training_changed.emit(args[0], args[1])
		"caravan_arrived":
			caravan_arrived.emit(args[0])


func _flush_tick_signals() -> void:
	for settlement_id in _dirty_inventory:
		inventory_changed.emit(settlement_id)
	for settlement_id in _dirty_population:
		population_changed.emit(settlement_id)
	for event in _pending_events:
		_dispatch_event(str(event["name"]), event["args"])
	_dirty_inventory.clear()
	_dirty_population.clear()
	_pending_events.clear()
